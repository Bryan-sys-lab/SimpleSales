/**
 * System administration routes.
 *
 * Mounted at /api/admin. System-admin middleware protects the admin views;
 * authenticated shop diagnostics ingestion is registered before that boundary.
 * The super admin sees all tenants; department keys receive granted capabilities.
 */
import { Request, Response, Router } from 'express';
import crypto from 'node:crypto';
import { z } from 'zod';
import { Prisma } from '../generated/prisma/client';
import { asyncHandler, HttpError } from '../lib/http';
import { adminAuditSchema, adminListQuerySchema, billingProviderSchema, billingProviderSelectionSchema, commercialLedgerQuerySchema, platformAnnouncementSchema, taxRuleSchema, parseBody, subscriptionUpdateSchema, voucherCreateSchema } from '../lib/validation';
import { getD1DatabaseBinding, prisma } from '../lib/prisma';
import { prepareAdminAudit } from '../lib/admin_audit_d1';
import { requiredD1String } from '../lib/d1_results';
import { runRetention } from '../lib/retention';
import { log, safeErrorType } from '../lib/observability';
import { authMiddleware, requireRole, systemAdminMiddleware } from '../middleware/auth';
import { broadcastAdmin } from '../services/admin_live_broker';
import { COMMERCIAL_POLICY } from '../lib/commercial_policy';
import { commercialContributionSelect, projectCommercialContribution } from '../lib/commercial_ledger';
import { collectCursorPages } from '../lib/commercial_pagination';
import { aggregateCommercialScopeMetrics } from '../lib/commercial_scope_aggregation';
import { aggregateCommercialRows, COMMERCIAL_DISCLOSURE_THRESHOLDS, commercialRetentionCutoff, isEligibleForCommercialOutput, prepareCommercialAggregateOutput } from '../lib/commercial_controls';
import { buildCommercialQualityReport, dedupeCommercialRows } from '../lib/commercial_quality';
import { generateVoucher } from '../lib/entitlements';
import { registerPaymentChannel } from '../services/payhero';
import { createCloudflareEmailTransport } from '../lib/email_sender';
import { recordAuthAuditEvent } from '../lib/auth_audit';
import { redactPiiText } from '../lib/pii_redaction';
import {
  OWNER_SYNC_DOMAINS,
  OWNER_SYNC_FAILURE_EVENT,
  OWNER_SYNC_SUCCESS_EVENT,
  ownerSyncRoute,
} from '../lib/owner_sync_health';

const router = Router();
const userDirectoryPageSize = 25;
const tenantDirectoryPageSize = 50;

function buildMailer() {
  return createCloudflareEmailTransport({
    accountId: process.env.CLOUDFLARE_ACCOUNT_ID ?? '',
    apiToken: process.env.CLOUDFLARE_API_TOKEN ?? '',
    from: process.env.CLOUDFLARE_EMAIL_FROM ?? 'security@nerva.co.ke',
    appName: process.env.APP_NAME ?? 'SimpleSales',
  });
}

// New tenant IDs are readable owner-shop-number identifiers; older tenants
// may still be UUIDs. Support and diagnostics filters treat IDs as opaque and
// must accept both forms.
const tenantIdentifier = z.string().trim().min(1).max(120).regex(
  /^[A-Za-z0-9_-]+$/,
);

const paymentMethodSettingPrefix = 'billing_payment_method:';
const selectedPaymentMethodKey = 'billing_selected_payment_method_id';
const legacyPaymentMethodKeys = [
  'billing_channel_type',
  'billing_channel_id',
  'billing_short_code',
  'billing_account_number',
] as const;
const platformPaymentMethodSchema = z.object({
  id: z.string().trim().min(1).max(64),
  label: z.string().trim().min(1).max(120),
  channelType: z.enum(['till', 'paybill', 'bank']),
  channelId: z.number().int().positive(),
  shortCode: z.string().regex(/^\d{5,12}$/),
  accountNumber: z.string().nullable(),
}).strict();
type PlatformPaymentMethod = z.infer<typeof platformPaymentMethodSchema>;
type PlatformPaymentMethodConfiguration = {
  paymentMethods: PlatformPaymentMethod[];
  selectedPaymentMethodId: string | null;
  provider: PlatformPaymentMethod | null;
};

function activePaymentMethodSettings(method: PlatformPaymentMethod): Record<string, string> {
  return {
    [selectedPaymentMethodKey]: method.id,
    billing_channel_type: method.channelType,
    billing_channel_id: String(method.channelId),
    billing_short_code: method.shortCode,
    billing_account_number: method.accountNumber ?? '',
  };
}

function parseStoredPaymentMethod(value: string): PlatformPaymentMethod {
  let decoded: unknown;
  try {
    decoded = JSON.parse(value);
  } catch (error) {
    throw new Error('Stored platform payment method is not valid JSON', { cause: error });
  }
  return platformPaymentMethodSchema.parse(decoded);
}

async function getPlatformPaymentMethodConfiguration(): Promise<PlatformPaymentMethodConfiguration> {
  const rows = await getD1DatabaseBinding().prepare(`
    SELECT key, value
    FROM system_settings
    WHERE key LIKE ? OR key IN (?, ?, ?, ?, ?)
  `).bind(
    `${paymentMethodSettingPrefix}%`,
    selectedPaymentMethodKey,
    ...legacyPaymentMethodKeys,
  ).all<{ key: string; value: string }>();
  const settings = new Map((rows.results ?? []).map((row) => [row.key, row.value]));
  const paymentMethods = [...settings.entries()]
    .filter(([key]) => key.startsWith(paymentMethodSettingPrefix))
    .map(([, value]) => parseStoredPaymentMethod(value));

  if (paymentMethods.length === 0 && settings.has('billing_channel_id')) {
    const channelId = Number(settings.get('billing_channel_id'));
    if (!Number.isSafeInteger(channelId) || channelId <= 0) {
      throw new Error('Stored platform payment channel ID is invalid');
    }
    const channelType = settings.get('billing_channel_type');
    const typeLabel = channelType === 'bank'
      ? 'Bank'
      : channelType === 'till'
        ? 'M-Pesa till'
        : 'M-Pesa paybill';
    paymentMethods.push(platformPaymentMethodSchema.parse({
      id: `legacy-${channelId}`,
      label: `${typeLabel} ${settings.get('billing_short_code') ?? ''}`.trim(),
      channelType,
      channelId,
      shortCode: settings.get('billing_short_code'),
      accountNumber: settings.get('billing_account_number') || null,
    }));
  }

  paymentMethods.sort((left, right) =>
    left.label.localeCompare(right.label) || left.id.localeCompare(right.id),
  );
  const storedSelection = settings.get(selectedPaymentMethodKey);
  if (storedSelection && !paymentMethods.some((method) => method.id === storedSelection)) {
    throw new Error('Selected platform payment method does not exist');
  }
  const selectedPaymentMethodId = storedSelection ?? paymentMethods[0]?.id ?? null;
  return {
    paymentMethods,
    selectedPaymentMethodId,
    provider: paymentMethods.find((method) => method.id === selectedPaymentMethodId) ?? null,
  };
}

async function savePlatformPaymentMethods(
  methods: PlatformPaymentMethod[],
  activeMethod: PlatformPaymentMethod,
): Promise<void> {
  const settings = Object.fromEntries([
    ...methods.map((method) => [
      `${paymentMethodSettingPrefix}${method.id}`,
      JSON.stringify(method),
    ]),
    ...Object.entries(activePaymentMethodSettings(activeMethod)),
  ]);
  const updatedAt = new Date().toISOString();
  const db = getD1DatabaseBinding();
  await db.batch(Object.entries(settings).map(([key, value]) =>
    db.prepare(`
      INSERT INTO system_settings (id, key, value, updated_at) VALUES (?, ?, ?, ?)
      ON CONFLICT (key) DO UPDATE SET value = excluded.value, updated_at = excluded.updated_at
    `).bind(crypto.randomUUID(), key, value, updatedAt),
  ));
}

async function selectPlatformPaymentMethod(id: string): Promise<PlatformPaymentMethodConfiguration | null> {
  const current = await getPlatformPaymentMethodConfiguration();
  const method = current.paymentMethods.find((item) => item.id === id);
  if (!method) return null;
  await savePlatformPaymentMethods(current.paymentMethods, method);
  return getPlatformPaymentMethodConfiguration();
}

let platformAnnouncementNotifier: ((announcement: {
  id: string;
  title: string;
  body: string;
}) => void) | null = null;

export function setPlatformAnnouncementNotifier(
  notifier: typeof platformAnnouncementNotifier,
): void {
  platformAnnouncementNotifier = notifier;
}

// Device uploads use the authenticated shop profile. Scope device identity to
// that tenant and strip common secrets before storing crash replay context.
const deviceReportSchema = z.object({
  deviceId: z.string().trim().min(1).max(128), platform: z.string().trim().min(1).max(32),
  osVersion: z.string().trim().min(1).max(128), appVersion: z.string().trim().min(1).max(64),
  buildNumber: z.string().trim().min(1).max(64), locale: z.string().trim().min(1).max(32),
  manufacturer: z.string().max(128).optional().nullable(), model: z.string().max(128).optional().nullable(),
  tenantId: z.string().max(120).optional().nullable(),
  crashes: z.array(z.object({
    clientEventId: z.string().trim().min(1).max(80).optional().nullable(),
    kind: z.enum(['crash', 'error', 'warning']), message: z.string().trim().min(1).max(4096),
    stack: z.string().max(16000).optional().nullable(), route: z.string().max(512).optional().nullable(),
    actorName: z.string().max(128).optional().nullable(), action: z.string().max(256).optional().nullable(),
    breadcrumbs: z.array(z.string().max(512)).max(30).optional().nullable(), createdAt: z.string().datetime().optional(),
  }).strict()).max(200).default([]),
}).strict();
function scrubDiagnostic(value: string | null | undefined): string | null {
  if (!value) return null;
  const scrubbed = value.replace(/(authorization\s*[:=]\s*bearer\s+)[^\s,;]+/gi, '$1[redacted]')
    .replace(/((?:password|pin|token|secret|api[_-]?key)\s*[:=]\s*)(?:"[^"]*"|'[^']*'|[^\s,;}]+)/gi, '$1[redacted]')
    .slice(0, 16000);
  return redactPiiText(scrubbed);
}
function publicDeviceIdentifier(value: string | null | undefined, tenantId: string | null): string | null {
  if (!value) return null;
  const digest = /^[a-f\d]{64}$/i.test(value)
    ? value
    : crypto.createHash('sha256').update(`${tenantId ?? ''}\0${value}`).digest('hex');
  return digest.slice(0, 12);
}

function adminPage<T extends { id: string }>(rows: T[], limit: number) {
  const hasMore = rows.length > limit;
  const records = hasMore ? rows.slice(0, limit) : rows;
  return {
    records,
    nextCursor: hasMore ? records[records.length - 1]?.id ?? null : null,
  };
}
const adminCursorListQuerySchema = adminListQuerySchema.extend({
  cursor: z.string().trim().min(1).max(120).optional(),
}).strict();

const adminOperationalCollections = [
  'shifts',
  'returns',
  'purchases',
  'supplier-payables',
  'supplier-payments',
  'till-movements',
  'stock-movements',
  'drawer-events',
  'reorder',
  'shot-cups',
  'financial_evidence',
  'credit-ledger',
] as const;
type AdminOperationalCollection = typeof adminOperationalCollections[number];
type AdminOperationalField = {
  label: string;
  value: string | number | boolean;
  format?: 'kes' | 'kes_minor' | 'milliunits' | 'datetime';
};

function projectOperationalFields(
  collection: AdminOperationalCollection,
  payload: Record<string, unknown>,
): AdminOperationalField[] {
  const nestedPayload = payload.payload;
  const source = collection === 'reorder' &&
      nestedPayload && typeof nestedPayload === 'object' && !Array.isArray(nestedPayload)
    ? { ...nestedPayload as Record<string, unknown>, entityKind: payload.entityKind }
    : payload;
  const fields: AdminOperationalField[] = [];
  const addString = (key: string, label: string, format?: AdminOperationalField['format']) => {
    const value = source[key];
    if (typeof value === 'string' && value.trim()) {
      const safe = redactPiiText(value.trim());
      if (safe) fields.push({ label, value: safe, format });
    }
  };
  const addToken = (key: string, label: string) => {
    const value = source[key];
    if (typeof value === 'string' && /^[a-zA-Z0-9_-]{1,80}$/.test(value)) {
      fields.push({ label, value });
    }
  };
  const addNumber = (key: string, label: string, format?: AdminOperationalField['format']) => {
    const value = source[key];
    if (typeof value === 'number' && Number.isFinite(value)) {
      fields.push({ label, value, format });
    }
  };
  const addBoolean = (key: string, label: string) => {
    const value = source[key];
    if (typeof value === 'boolean') fields.push({ label, value });
  };
  const addArrayCount = (key: string, label: string) => {
    const value = source[key];
    if (Array.isArray(value)) fields.push({ label, value: value.length });
  };
  const addPresent = (key: string, label: string) => {
    const value = source[key];
    if (typeof value === 'string') fields.push({ label, value: value.length > 0 });
  };

  if (collection === 'shifts') {
    addString('startTime', 'Started', 'datetime');
    addString('endTime', 'Ended', 'datetime');
    addNumber('startFloat', 'Opening float', 'kes');
    addNumber('endFloat', 'Closing float', 'kes');
    addNumber('expectedCash', 'Expected cash', 'kes');
    addNumber('countedCash', 'Counted cash', 'kes');
  } else if (collection === 'returns') {
    addToken('kind', 'Return type');
    addToken('refundMethod', 'Refund method');
    addNumber('total', 'Refund total', 'kes_minor');
    addNumber('vatTotal', 'VAT refunded', 'kes_minor');
    addNumber('profit', 'Profit reversal', 'kes_minor');
    addArrayCount('items', 'Items');
    addArrayCount('refundAllocations', 'Refund allocations');
  } else if (collection === 'purchases') {
    addToken('taxEvidenceStatus', 'Tax evidence');
    addToken('paidFrom', 'Paid from');
    addNumber('total', 'Purchase total', 'kes_minor');
    addNumber('inputVatMinor', 'Input VAT', 'kes_minor');
    addArrayCount('items', 'Items');
    addPresent('purchaseOrderUuid', 'Linked purchase order');
  } else if (collection === 'supplier-payables') {
    addNumber('amountMinor', 'Invoice amount', 'kes_minor');
    addNumber('paidMinor', 'Paid', 'kes_minor');
    addNumber('outstandingMinor', 'Outstanding', 'kes_minor');
    addString('dueDate', 'Due date', 'datetime');
  } else if (collection === 'supplier-payments') {
    addNumber('amountMinor', 'Payment amount', 'kes_minor');
    addToken('paymentMethod', 'Payment method');
    addToken('payableUuid', 'Payable ID');
  } else if (collection === 'till-movements') {
    addToken('movementType', 'Movement');
    addNumber('amountMinor', 'Amount', 'kes_minor');
    addNumber('shiftId', 'Shift ID');
  } else if (collection === 'stock-movements') {
    addToken('movementType', 'Movement');
    addNumber('qtyDelta', 'Quantity change');
    addNumber('unitCostMinor', 'Unit cost', 'kes_minor');
    addNumber('balanceAfter', 'Balance after');
    addToken('referenceType', 'Reference type');
  } else if (collection === 'drawer-events') {
    addToken('eventType', 'Event');
    addNumber('shiftId', 'Shift ID');
  } else if (collection === 'reorder') {
    addToken('entityKind', 'Record type');
    const lines = source.lines;
    if (Array.isArray(lines)) fields.push({ label: 'Order lines', value: lines.length });
  } else if (collection === 'shot-cups') {
    addString('productName', 'Product');
    addString('label', 'Serving label');
    addToken('unit', 'Unit');
    addNumber('capacity', 'Capacity');
    addNumber('price', 'Price', 'kes_minor');
    addBoolean('active', 'Active');
  } else if (collection === 'credit-ledger') {
    addToken('entryType', 'Entry type');
    addNumber('amountMinor', 'Amount', 'kes_minor');
    addToken('paymentMethod', 'Payment method');
  } else {
    addToken('eventType', 'Event');
    addToken('sourceType', 'Source type');
    addString('occurredAtUtc', 'Occurred', 'datetime');
    addNumber('revenueMinor', 'Revenue', 'kes_minor');
    addNumber('cashInMinor', 'Cash in', 'kes_minor');
    addNumber('cashOutMinor', 'Cash out', 'kes_minor');
    addNumber('cogsMinor', 'Cost of goods', 'kes_minor');
    addNumber('operatingExpenseMinor', 'Operating expense', 'kes_minor');
    addNumber('taxCollectedMinor', 'Tax collected', 'kes_minor');
    addNumber('receivableDeltaMinor', 'Receivables change', 'kes_minor');
    addNumber('payableDeltaMinor', 'Payables change', 'kes_minor');
    addNumber('customerDepositDeltaMinor', 'Customer deposits change', 'kes_minor');
    addNumber('inventoryDeltaMilliunits', 'Inventory change', 'milliunits');
    fields.push({
      label: 'Server integrity hash',
      value: typeof payload.serverIntegrityHash === 'string' && payload.serverIntegrityHash.length === 64
        ? 'Present'
        : 'Missing',
    });
  }
  return fields;
}

router.get('/operational-ledger', asyncHandler(async (req: Request, res: Response) => {
  const query = z.object({
    collection: z.enum(adminOperationalCollections),
    tenantId: tenantIdentifier.optional(),
    cursor: z.string().trim().min(1).max(120).optional(),
    limit: z.coerce.number().int().positive().max(100).default(50),
  }).strict().parse(req.query);
  if (query.collection === 'credit-ledger') {
    const records = await prisma.creditLedger.findMany({
      where: query.tenantId ? { tenantId: query.tenantId } : {},
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      ...(query.cursor ? { cursor: { id: query.cursor }, skip: 1 } : {}),
      take: query.limit + 1,
      select: {
        id: true,
        tenantId: true,
        entryType: true,
        amountMinor: true,
        paymentMethod: true,
        createdAt: true,
        tenant: { select: { shopName: true } },
      },
    });
    const page = adminPage(records, query.limit);
    return res.json({
      records: page.records.map((record) => ({
        id: record.id,
        tenantId: record.tenantId,
        shopName: redactPiiText(record.tenant?.shopName) ?? 'Shop',
        createdAt: record.createdAt.toISOString(),
        status: null,
        fields: projectOperationalFields('credit-ledger', {
          entryType: record.entryType,
          amountMinor: record.amountMinor,
          paymentMethod: record.paymentMethod,
        }),
      })),
      nextCursor: page.nextCursor,
    });
  }
  if (query.collection === 'financial_evidence') {
    const db = getD1DatabaseBinding();
    const cursorRecord = query.cursor
      ? await db.prepare(`
          SELECT occurred_at_utc
          FROM financial_evidence_events
          WHERE id = ?${query.tenantId ? ' AND tenant_id = ?' : ''}
        `).bind(
        query.cursor,
        ...(query.tenantId ? [query.tenantId] : []),
      ).first<{ occurred_at_utc: string }>()
      : null;
    if (query.cursor && !cursorRecord) {
      throw new HttpError(400, 'Invalid financial evidence cursor');
    }

    const conditions: string[] = [];
    const values: unknown[] = [];
    if (query.tenantId) {
      conditions.push('e.tenant_id = ?');
      values.push(query.tenantId);
    }
    if (cursorRecord) {
      conditions.push('(e.occurred_at_utc < ? OR (e.occurred_at_utc = ? AND e.id < ?))');
      values.push(cursorRecord.occurred_at_utc, cursorRecord.occurred_at_utc, query.cursor);
    }
    const rows = await db.prepare(`
      SELECT e.id, e.tenant_id, e.event_type, e.source_type, e.occurred_at_utc,
             e.revenue_minor, e.cash_in_minor, e.cash_out_minor, e.cogs_minor,
             e.operating_expense_minor, e.tax_collected_minor,
             e.receivable_delta_minor, e.payable_delta_minor,
             e.customer_deposit_delta_minor, e.inventory_delta_milliunits,
             e.server_integrity_hash, e.chain_status, t.shop_name
      FROM financial_evidence_events e
      LEFT JOIN tenants t ON t.id = e.tenant_id
      ${conditions.length ? `WHERE ${conditions.join(' AND ')}` : ''}
      ORDER BY e.occurred_at_utc DESC, e.id DESC
      LIMIT ?
    `).bind(...values, query.limit + 1).all<{
      id: string;
      tenant_id: string;
      event_type: string;
      source_type: string;
      occurred_at_utc: string;
      revenue_minor: number;
      cash_in_minor: number;
      cash_out_minor: number;
      cogs_minor: number;
      operating_expense_minor: number;
      tax_collected_minor: number;
      receivable_delta_minor: number;
      payable_delta_minor: number;
      customer_deposit_delta_minor: number;
      inventory_delta_milliunits: number;
      server_integrity_hash: string | null;
      chain_status: string;
      shop_name: string | null;
    }>();
    const page = adminPage(rows.results ?? [], query.limit);
    return res.json({
      records: page.records.map((record) => ({
        id: record.id,
        tenantId: record.tenant_id,
        shopName: redactPiiText(record.shop_name) ?? 'Shop',
        createdAt: record.occurred_at_utc,
        status: /^[a-zA-Z0-9_-]{1,80}$/.test(record.chain_status)
          ? record.chain_status
          : null,
        fields: projectOperationalFields('financial_evidence', {
          eventType: record.event_type,
          sourceType: record.source_type,
          occurredAtUtc: record.occurred_at_utc,
          revenueMinor: record.revenue_minor,
          cashInMinor: record.cash_in_minor,
          cashOutMinor: record.cash_out_minor,
          cogsMinor: record.cogs_minor,
          operatingExpenseMinor: record.operating_expense_minor,
          taxCollectedMinor: record.tax_collected_minor,
          receivableDeltaMinor: record.receivable_delta_minor,
          payableDeltaMinor: record.payable_delta_minor,
          customerDepositDeltaMinor: record.customer_deposit_delta_minor,
          inventoryDeltaMilliunits: record.inventory_delta_milliunits,
          serverIntegrityHash: record.server_integrity_hash,
        }),
      })),
      nextCursor: page.nextCursor,
    });
  }
  if (query.collection === 'supplier-payables') {
    const db = getD1DatabaseBinding();
    const cursorRecord = query.cursor
      ? await db.prepare(`
          SELECT created_at
          FROM supplier_payables
          WHERE id = ?${query.tenantId ? ' AND tenant_id = ?' : ''}
        `).bind(
        query.cursor,
        ...(query.tenantId ? [query.tenantId] : []),
      ).first<{ created_at: string }>()
      : null;
    if (query.cursor && !cursorRecord) {
      throw new HttpError(400, 'Invalid supplier payable cursor');
    }

    const conditions: string[] = [];
    const values: unknown[] = [];
    if (query.tenantId) {
      conditions.push('p.tenant_id = ?');
      values.push(query.tenantId);
    }
    if (cursorRecord) {
      conditions.push('(p.created_at < ? OR (p.created_at = ? AND p.id < ?))');
      values.push(cursorRecord.created_at, cursorRecord.created_at, query.cursor);
    }
    const rows = await db.prepare(`
      SELECT p.id, p.tenant_id, p.amount_minor, p.due_date, p.created_at,
             COALESCE((
               SELECT SUM(payment.amount_minor)
               FROM supplier_payments payment
               WHERE payment.tenant_id = p.tenant_id AND payment.payable_id = p.id
             ), 0) AS paid_minor,
             t.shop_name
      FROM supplier_payables p
      LEFT JOIN tenants t ON t.id = p.tenant_id
      ${conditions.length ? `WHERE ${conditions.join(' AND ')}` : ''}
      ORDER BY p.created_at DESC, p.id DESC
      LIMIT ?
    `).bind(...values, query.limit + 1).all<{
      id: string;
      tenant_id: string;
      amount_minor: number;
      paid_minor: number;
      due_date: string | null;
      created_at: string;
      shop_name: string | null;
    }>();
    const page = adminPage(rows.results ?? [], query.limit);
    return res.json({
      records: page.records.map((record) => {
        const outstandingMinor = record.amount_minor - record.paid_minor;
        const isOverdue = Boolean(
          record.due_date &&
          record.due_date < new Date().toISOString().slice(0, 10),
        );
        const status = outstandingMinor < 0
          ? 'overpaid'
          : outstandingMinor === 0
          ? 'settled'
          : isOverdue
            ? 'overdue'
            : record.paid_minor > 0
              ? 'partially_paid'
              : 'unpaid';
        return {
          id: record.id,
          tenantId: record.tenant_id,
          shopName: redactPiiText(record.shop_name) ?? 'Shop',
          createdAt: record.created_at,
          status,
          fields: projectOperationalFields('supplier-payables', {
            amountMinor: record.amount_minor,
            paidMinor: record.paid_minor,
            outstandingMinor,
            dueDate: record.due_date,
          }),
        };
      }),
      nextCursor: page.nextCursor,
    });
  }
  if (query.collection === 'supplier-payments') {
    const db = getD1DatabaseBinding();
    const cursorRecord = query.cursor
      ? await db.prepare(`
          SELECT created_at
          FROM supplier_payments
          WHERE id = ?${query.tenantId ? ' AND tenant_id = ?' : ''}
        `).bind(
        query.cursor,
        ...(query.tenantId ? [query.tenantId] : []),
      ).first<{ created_at: string }>()
      : null;
    if (query.cursor && !cursorRecord) {
      throw new HttpError(400, 'Invalid supplier payment cursor');
    }

    const conditions: string[] = [];
    const values: unknown[] = [];
    if (query.tenantId) {
      conditions.push('p.tenant_id = ?');
      values.push(query.tenantId);
    }
    if (cursorRecord) {
      conditions.push('(p.created_at < ? OR (p.created_at = ? AND p.id < ?))');
      values.push(cursorRecord.created_at, cursorRecord.created_at, query.cursor);
    }
    const rows = await db.prepare(`
      SELECT p.id, p.tenant_id, p.amount_minor, p.payment_method, p.created_at,
             payable.uuid AS payable_uuid, t.shop_name
      FROM supplier_payments p
      INNER JOIN supplier_payables payable ON payable.id = p.payable_id
      LEFT JOIN tenants t ON t.id = p.tenant_id
      ${conditions.length ? `WHERE ${conditions.join(' AND ')}` : ''}
      ORDER BY p.created_at DESC, p.id DESC
      LIMIT ?
    `).bind(...values, query.limit + 1).all<{
      id: string;
      tenant_id: string;
      amount_minor: number;
      payment_method: string;
      created_at: string;
      payable_uuid: string;
      shop_name: string | null;
    }>();
    const page = adminPage(rows.results ?? [], query.limit);
    return res.json({
      records: page.records.map((record) => ({
        id: record.id,
        tenantId: record.tenant_id,
        shopName: redactPiiText(record.shop_name) ?? 'Shop',
        createdAt: record.created_at,
        status: null,
        fields: projectOperationalFields('supplier-payments', {
          amountMinor: record.amount_minor,
          paymentMethod: record.payment_method,
          payableUuid: record.payable_uuid,
        }),
      })),
      nextCursor: page.nextCursor,
    });
  }
  const rows = await prisma.syncRecord.findMany({
    where: {
      kind: query.collection,
      ...(query.tenantId ? { tenantId: query.tenantId } : {}),
    },
    orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
    ...(query.cursor ? { cursor: { id: query.cursor }, skip: 1 } : {}),
    take: query.limit + 1,
    select: {
      id: true,
      tenantId: true,
      payload: true,
      createdAt: true,
      tenant: { select: { shopName: true } },
    },
  });
  const page = adminPage(rows, query.limit);
  return res.json({
    records: page.records.map((record) => {
      const payload = record.payload && typeof record.payload === 'object' && !Array.isArray(record.payload)
        ? record.payload as Record<string, unknown>
        : {};
      const nested = payload.payload && typeof payload.payload === 'object' && !Array.isArray(payload.payload)
        ? payload.payload as Record<string, unknown>
        : {};
      const status = query.collection === 'reorder' ? nested.status : payload.status;
      return {
        id: record.id,
        tenantId: record.tenantId,
        shopName: redactPiiText(record.tenant?.shopName) ?? 'Shop',
        createdAt: record.createdAt.toISOString(),
        status: typeof status === 'string' && /^[a-zA-Z0-9_-]{1,40}$/.test(status)
          ? status
          : null,
        fields: projectOperationalFields(query.collection, payload),
      };
    }),
    nextCursor: page.nextCursor,
  });
}));

router.post('/diagnostics', authMiddleware, requireRole('admin', 'manager', 'cashier'), asyncHandler(async (req, res) => {
  const input = parseBody(deviceReportSchema, req.body);
  const tenantId = req.user!.tenantId;
  const deviceId = crypto.createHash('sha256').update(`${tenantId}\0${input.deviceId}`).digest('hex');
  const now = new Date();
  const db = getD1DatabaseBinding();
  const statements = [db.prepare(`
    INSERT INTO device_diagnostics (
      id, tenant_id, device_id, platform, os_version, app_version, build_number,
      locale, manufacturer, model, crash_count, error_count, warning_count,
      first_seen, last_seen
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, 0, 0, ?, ?)
    ON CONFLICT (device_id) DO UPDATE SET
      tenant_id = excluded.tenant_id,
      platform = excluded.platform,
      os_version = excluded.os_version,
      app_version = excluded.app_version,
      build_number = excluded.build_number,
      locale = excluded.locale,
      manufacturer = excluded.manufacturer,
      model = excluded.model,
      last_seen = excluded.last_seen
    RETURNING id
  `).bind(
    crypto.randomUUID(),
    tenantId,
    deviceId,
    input.platform,
    input.osVersion,
    input.appVersion,
    input.buildNumber,
    input.locale,
    input.manufacturer ?? null,
    input.model ?? null,
    now.toISOString(),
    now.toISOString(),
  )];
  const entryResultIndexes: number[] = [];
  for (const entry of input.crashes) {
    entryResultIndexes.push(statements.length);
    statements.push(db.prepare(`
      INSERT INTO device_crash_entries (
        id, diagnostic_id, kind, message, stack, route, actor_name, action,
        breadcrumbs, created_at, session_jti, client_event_id
      )
      SELECT ?, device_diagnostics.id, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?
      FROM device_diagnostics
      WHERE device_diagnostics.device_id = ?
      ON CONFLICT (diagnostic_id, client_event_id) DO NOTHING
    `).bind(
      crypto.randomUUID(),
      entry.kind,
      scrubDiagnostic(entry.message) ?? 'Diagnostic event',
      scrubDiagnostic(entry.stack),
      scrubDiagnostic(entry.route),
      scrubDiagnostic(entry.actorName),
      scrubDiagnostic(entry.action),
      scrubDiagnostic((entry.breadcrumbs ?? []).join('\n')),
      entry.createdAt ? new Date(entry.createdAt).toISOString() : now.toISOString(),
      req.auth?.jti ?? null,
      entry.clientEventId
        ? crypto.createHash('sha256').update(`${deviceId}\0${entry.clientEventId}`).digest('hex')
        : null,
      deviceId,
    ));
  }
  statements.push(db.prepare(`
    UPDATE device_diagnostics
    SET crash_count = (
          SELECT COUNT(*) FROM device_crash_entries
          WHERE diagnostic_id = device_diagnostics.id AND kind = 'crash'
        ),
        error_count = (
          SELECT COUNT(*) FROM device_crash_entries
          WHERE diagnostic_id = device_diagnostics.id AND kind = 'error'
        ),
        warning_count = (
          SELECT COUNT(*) FROM device_crash_entries
          WHERE diagnostic_id = device_diagnostics.id AND kind = 'warning'
        )
    WHERE device_id = ?
  `).bind(deviceId));
  const results = await db.batch(statements);
  const diagnosticId = requiredD1String(results[0], 'id', 'device diagnostic');
  const insertedCount = entryResultIndexes.reduce(
    (count, index) => count + (results[index]?.meta.changes ?? 0),
    0,
  );
  const entriesByKind = { crash: 0, error: 0, warning: 0 };
  const insertedEntries: Array<{ kind: 'crash' | 'error' | 'warning'; createdAt: string }> = [];
  entryResultIndexes.forEach((resultIndex, entryIndex) => {
    if ((results[resultIndex]?.meta.changes ?? 0) > 0) {
      const entry = input.crashes[entryIndex];
      entriesByKind[entry.kind] += 1;
      insertedEntries.push({
        kind: entry.kind,
        createdAt: entry.createdAt ? new Date(entry.createdAt).toISOString() : now.toISOString(),
      });
    }
  });
  const diagnostic = { id: diagnosticId, insertedCount };
  await broadcastAdmin({
    type: 'device_diagnostic_reported',
    requiredPermission: 'diagnostics:read',
    tenantId,
    diagnosticId: diagnostic.id,
    deviceId: publicDeviceIdentifier(deviceId, tenantId),
    platform: input.platform,
    osVersion: input.osVersion,
    appVersion: input.appVersion,
    buildNumber: input.buildNumber,
    locale: input.locale,
    manufacturer: input.manufacturer ?? null,
    model: input.model ?? null,
    lastSeen: now.toISOString(),
    insertedCount: diagnostic.insertedCount,
    entriesByKind,
    entries: insertedEntries,
    at: now.toISOString(),
  });
  return res.status(201).json({ id: diagnostic.id, crashesReceived: diagnostic.insertedCount });
}));

// All administration/reporting reads require an administrator capability.
router.use(systemAdminMiddleware);

// Verified account directory. This is deliberately separate from tenant
// listings because a newly verified owner may not have completed shop
// provisioning yet; the admin must still see the account immediately.
router.get('/users', asyncHandler(async (_req: Request, res: Response) => {
  const users = [];
  let cursor: { id: string } | undefined;
  while (true) {
    const page = await prisma.user.findMany({
      ...(cursor ? { cursor, skip: 1 } : {}),
      take: userDirectoryPageSize,
      select: {
        id: true,
        emailVerifiedAt: true,
        createdAt: true,
        profiles: {
          select: {
            id: true,
            name: true,
            role: true,
            active: true,
            deletedAt: true,
            photoUrl: true,
            tenant: { select: { id: true, shopName: true, deletedAt: true } },
          },
          orderBy: { createdAt: 'asc' },
        },
      },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
    });
    users.push(...page.map((user) => ({
      id: user.id,
      displayName: user.profiles.find((profile) => profile.role === 'admin' && profile.name.trim())?.name
        ?? user.profiles.find((profile) => profile.name.trim())?.name
        ?? null,
      emailVerifiedAt: user.emailVerifiedAt,
      createdAt: user.createdAt,
      profiles: user.profiles.map((profile) => ({
        id: profile.id,
        name: profile.name,
        role: profile.role,
        active: profile.active,
        deletedAt: profile.deletedAt,
        photoUrl: profile.photoUrl,
        tenant: profile.tenant,
      })),
    })));
    if (page.length < userDirectoryPageSize) break;
    cursor = { id: page[page.length - 1].id };
  }
  return res.json({ users });
}));

router.get('/billing/shop-options', asyncHandler(async (_req: Request, res: Response) => {
  const tenants = await prisma.tenant.findMany({
    where: { deletedAt: null },
    select: { id: true, shopName: true, createdAt: true },
    orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
  });
  return res.json({ tenants });
}));

router.get('/billing/provider', asyncHandler(async (_req: Request, res: Response) => {
  return res.json(await getPlatformPaymentMethodConfiguration());
}));

router.get('/billing/channel-registrations', asyncHandler(async (req: Request, res: Response) => {
  const query = parseBody(z.object({
    offset: z.coerce.number().int().nonnegative().max(1000000).default(0),
    limit: z.coerce.number().int().positive().max(500).default(100),
  }).strict(), req.query);
  const rows = await prisma.payHeroChannelRegistration.findMany({
    orderBy: [{ updatedAt: 'desc' }, { fingerprint: 'desc' }],
    skip: query.offset,
    take: query.limit + 1,
    select: {
      tenantId: true,
      channelType: true,
      status: true,
      channelId: true,
      createdAt: true,
      updatedAt: true,
    },
  });
  const hasMore = rows.length > query.limit;
  const registrations = hasMore ? rows.slice(0, query.limit) : rows;
  return res.json({
    registrations: registrations.map((registration) => ({
      tenantId: registration.tenantId,
      channelType: registration.channelType,
      status: registration.status,
      channelId: registration.channelId,
      createdAt: registration.createdAt.toISOString(),
      updatedAt: registration.updatedAt.toISOString(),
    })),
    nextOffset: hasMore ? query.offset + registrations.length : null,
  });
}));

router.post('/billing/provider', asyncHandler(async (req: Request, res: Response) => {
  if (!req.adminAccess?.isSuperAdmin) {
    return res.status(403).json({ error: 'Only a super administrator can add payment methods' });
  }
  const input = parseBody(billingProviderSchema, req.body);
  const { label, ...channelInput } = input;
  const channel = await registerPaymentChannel({
    ...channelInput,
    ...(label ? { description: label } : {}),
  });
  const current = await getPlatformPaymentMethodConfiguration();
  if (current.paymentMethods.some((method) => method.channelId === channel.id)) {
    return res.status(409).json({ error: 'Payment method already exists' });
  }
  const typeLabel = input.channelType === 'bank'
    ? 'Bank'
    : input.channelType === 'till'
      ? 'M-Pesa till'
      : 'M-Pesa paybill';
  const method = platformPaymentMethodSchema.parse({
    id: String(channel.id),
    label: input.label || `${typeLabel} ${input.shortCode}`,
    channelType: input.channelType,
    channelId: channel.id,
    shortCode: input.shortCode,
    accountNumber: input.accountNumber ?? null,
  });
  const methods = [...current.paymentMethods, method];
  await savePlatformPaymentMethods(methods, current.provider ?? method);
  await prisma.adminAuditLog.create({
    data: {
      adminId: req.auth?.sub ?? 'unknown',
      action: 'add_billing_payment_method',
      targetType: 'system_settings',
      targetId: method.id,
      tenantId: null,
    },
  });
  await recordAuthAuditEvent({
    actorType: 'admin',
    actorId: req.auth?.sub ?? null,
    action: 'admin.billing_provider.add',
    outcome: 'success',
    ip: req.ip,
    userAgent: req.get('user-agent'),
    metadata: { channelType: method.channelType, channelId: method.id },
  });
  return res.status(201).json(await getPlatformPaymentMethodConfiguration());
}));

router.patch('/billing/provider', asyncHandler(async (req: Request, res: Response) => {
  if (!req.adminAccess?.isSuperAdmin) {
    return res.status(403).json({ error: 'Only a super administrator can change the active payment method' });
  }
  if (
    req.body &&
    typeof req.body === 'object' &&
    'paymentMethodId' in req.body
  ) {
    const input = parseBody(billingProviderSelectionSchema, req.body);
    const configuration = await selectPlatformPaymentMethod(input.paymentMethodId);
    if (!configuration) return res.status(404).json({ error: 'Payment method not found' });
    await prisma.adminAuditLog.create({
      data: {
        adminId: req.auth?.sub ?? 'unknown',
        action: 'select_billing_payment_method',
        targetType: 'system_settings',
        targetId: input.paymentMethodId,
        tenantId: null,
      },
    });
    await recordAuthAuditEvent({
      actorType: 'admin',
      actorId: req.auth?.sub ?? null,
      action: 'admin.billing_provider.select',
      outcome: 'success',
      ip: req.ip,
      userAgent: req.get('user-agent'),
      metadata: { paymentMethodId: input.paymentMethodId },
    });
    return res.json(configuration);
  }

  const input = parseBody(billingProviderSchema, req.body);
  const { label, ...channelInput } = input;
  const channel = await registerPaymentChannel({
    ...channelInput,
    ...(label ? { description: label } : {}),
  });
  const current = await getPlatformPaymentMethodConfiguration();
  const method = current.paymentMethods.find((item) => item.channelId === channel.id) ??
    platformPaymentMethodSchema.parse({
      id: String(channel.id),
      label: input.label || `${input.channelType === 'bank' ? 'Bank' : input.channelType === 'till' ? 'M-Pesa till' : 'M-Pesa paybill'} ${input.shortCode}`,
      channelType: input.channelType,
      channelId: channel.id,
      shortCode: input.shortCode,
      accountNumber: input.accountNumber ?? null,
    });
  const methods = current.paymentMethods.some((item) => item.id === method.id)
    ? current.paymentMethods
    : [...current.paymentMethods, method];
  await savePlatformPaymentMethods(methods, method);
  await prisma.adminAuditLog.create({
    data: {
      adminId: req.auth?.sub ?? 'unknown',
      action: 'update_billing_provider',
      targetType: 'system_settings',
      targetId: method.id,
      tenantId: null,
    },
  });
  await recordAuthAuditEvent({
    actorType: 'admin',
    actorId: req.auth?.sub ?? null,
    action: 'admin.billing_provider.update',
    outcome: 'success',
    ip: req.ip,
    userAgent: req.get('user-agent'),
    metadata: { channelType: method.channelType, channelId: method.id },
  });
  return res.json(await getPlatformPaymentMethodConfiguration());
}));

// Subscription terms are negotiated per shop. Only system administrators can
// set the amount or activate/suspend access; the app never decides entitlement.
router.get('/billing/subscriptions', asyncHandler(async (_req: Request, res: Response) => {
  const rows = await prisma.tenantSubscription.findMany({
    include: {
      tenant: {
        select: {
          id: true,
          shopName: true,
          profiles: {
            where: { role: 'admin', active: true, deletedAt: null },
            take: 1,
            select: { id: true },
          },
        },
      },
    },
    orderBy: { updatedAt: 'desc' },
  });
  return res.json({
    subscriptions: rows.map(({ tenant, ...subscription }) => ({
      ...subscription,
      tenant: {
        id: tenant.id,
        shopName: tenant.shopName,
        ownerProfileLinked: tenant.profiles.length > 0,
      },
    })),
  });
}));

router.get('/billing/payments', asyncHandler(async (req: Request, res: Response) => {
  const query = parseBody(z.object({
    cursor: z.string().trim().min(1).max(120).optional(),
    limit: z.coerce.number().int().positive().max(100).default(50),
  }).strict(), req.query);
  const rows = await prisma.subscriptionPayment.findMany({
    ...(query.cursor ? { cursor: { id: query.cursor }, skip: 1 } : {}),
    take: query.limit + 1,
    orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
    select: { id: true, tenantId: true, amountMinor: true, durationMonths: true, discountPercent: true, status: true, providerStatus: true, createdAt: true, updatedAt: true, tenant: { select: { shopName: true, subscription: { select: { currency: true } } } } },
  });
  const page = adminPage(rows, query.limit);
  return res.json({ payments: page.records, nextCursor: page.nextCursor });
}));

router.patch('/billing/subscriptions/:tenantId', asyncHandler(async (req: Request, res: Response) => {
  const input = parseBody(subscriptionUpdateSchema, req.body);
  const tenantId = String(req.params.tenantId);
  const currentPeriodEnd = input.currentPeriodEnd !== undefined
    ? input.currentPeriodEnd ? new Date(input.currentPeriodEnd) : null
    : (input.status ?? 'active') === 'active'
      ? new Date(Date.now() + 30 * 24 * 60 * 60 * 1000)
      : null;
  const subscription = await prisma.tenantSubscription.upsert({
    where: { tenantId },
    create: {
      tenantId,
      status: input.status ?? 'active',
      priceMinor: input.priceMinor ?? null,
      discountPercent: input.discountPercent ?? 0,
      currency: input.currency ?? 'KES',
      billingInterval: input.billingInterval ?? 'monthly',
      currentPeriodEnd,
      graceUntil: input.graceUntil ? new Date(input.graceUntil) : null,
      updatedBy: req.auth?.sub,
    },
    update: { ...input, currentPeriodEnd: input.currentPeriodEnd === undefined ? undefined : input.currentPeriodEnd ? new Date(input.currentPeriodEnd) : null, graceUntil: input.graceUntil === undefined ? undefined : input.graceUntil ? new Date(input.graceUntil) : null, updatedBy: req.auth?.sub },
  });
  await prisma.adminAuditLog.create({ data: { adminId: req.auth?.sub ?? 'unknown', action: 'update_subscription', targetType: 'tenant_subscription', targetId: subscription.id, tenantId } });
  await recordAuthAuditEvent({ tenantId, actorType: 'admin', actorId: req.auth?.sub ?? null, action: 'admin.subscription.update', outcome: 'success', ip: req.ip, userAgent: req.get('user-agent'), metadata: { status: subscription.status, priceMinor: subscription.priceMinor } });
  return res.json({ subscription });
}));

router.post('/billing/vouchers', asyncHandler(async (req: Request, res: Response) => {
  const input = parseBody(voucherCreateSchema, req.body);
  const mailer = buildMailer();
  if (!mailer.configured) {
    return res.status(503).json({
      error: 'Access voucher email delivery is not configured',
      code: 'EMAIL_NOT_CONFIGURED',
    });
  }
  let profile = input.profileId
    ? await prisma.profile.findUnique({
      where: { id: input.profileId },
      select: { id: true, tenantId: true, email: true, user: { select: { email: true } } },
    })
    : null;
  if (!profile && input.tenantId && !input.email) {
    profile = await prisma.profile.findFirst({
      where: { tenantId: input.tenantId, role: 'admin', active: true, deletedAt: null },
      orderBy: { createdAt: 'asc' },
      select: { id: true, tenantId: true, email: true, user: { select: { email: true } } },
    });
  }
  const profileEmail = profile?.user?.email?.trim().toLowerCase() ||
    profile?.email?.trim().toLowerCase();
  const recipientEmail = input.email ?? profileEmail;
  if (!recipientEmail) {
    return res.status(400).json({
      error: 'A recipient email is required when the selected shop has no owner email',
      code: 'VOUCHER_RECIPIENT_REQUIRED',
    });
  }
  if (profile) {
    if (profileEmail !== recipientEmail) {
      return res.status(400).json({
        error: 'Voucher email must match the selected profile',
        code: 'VOUCHER_RECIPIENT_MISMATCH',
      });
    }
    if (input.tenantId && profile.tenantId !== input.tenantId) {
      return res.status(400).json({
        error: 'Profile does not belong to the selected shop',
        code: 'VOUCHER_TENANT_MISMATCH',
      });
    }
  }
  const tenantId = input.tenantId ?? profile?.tenantId;
  const profileId = input.profileId ?? (input.tenantId && !input.email ? profile?.id : undefined);
  const generated = generateVoucher();
  const voucher = await prisma.accessVoucher.create({
    data: {
      codeHash: generated.hash,
      codePrefix: generated.prefix,
      tenantId,
      issuedToProfileId: profileId,
      issuedToEmail: recipientEmail,
      expiresAt: null,
      voucherType: input.voucherType,
      durationMonths: input.durationMonths,
      discountPercent: input.discountPercent,
      createdBy: req.auth?.sub ?? 'unknown',
      autoIssued: false,
    },
  });
  try {
    await mailer.send({
      kind: 'access_voucher',
      to: recipientEmail,
      code: generated.code,
      voucherType: input.voucherType,
      durationMonths: input.durationMonths,
      discountPercent: input.discountPercent,
    });
  } catch (error) {
    await prisma.accessVoucher.update({
      where: { id: voucher.id },
      data: { revokedAt: new Date() },
    });
    await prisma.adminAuditLog.create({
      data: {
        adminId: req.auth?.sub ?? 'unknown',
        action: 'access_voucher_email_failed',
        targetType: 'access_voucher',
        targetId: voucher.id,
        tenantId: tenantId ?? null,
      },
    });
    log('error', 'admin.voucher_email_failed', {
      voucherId: voucher.id,
      errorType: safeErrorType(error),
    });
    return res.status(502).json({
      error: 'Voucher email could not be sent. The code was revoked; issue a new voucher and retry.',
      code: 'VOUCHER_EMAIL_UNAVAILABLE',
    });
  }
  await prisma.adminAuditLog.create({ data: { adminId: req.auth?.sub ?? 'unknown', action: input.voucherType === 'discount' ? 'create_discount_voucher' : 'create_access_voucher', targetType: 'access_voucher', targetId: voucher.id, tenantId: input.tenantId ?? null } });
  await recordAuthAuditEvent({ tenantId: voucher.tenantId, actorType: 'admin', actorId: req.auth?.sub ?? null, action: `admin.voucher.create`, outcome: 'success', ip: req.ip, userAgent: req.get('user-agent'), metadata: { voucherId: voucher.id, voucherType: input.voucherType } });
  // The plaintext is returned exactly once. It is never persisted or exposed
  // in list/audit responses.
  return res.status(201).json({ voucher: { id: voucher.id, code: generated.code, codePrefix: voucher.codePrefix, tenantId: voucher.tenantId, voucherType: input.voucherType, durationMonths: input.durationMonths, discountPercent: input.discountPercent, expiresAt: null, emailSent: true } });
}));

router.get('/billing/vouchers', asyncHandler(async (_req: Request, res: Response) => {
  const vouchers = await prisma.accessVoucher.findMany({ select: { id: true, codePrefix: true, tenantId: true, expiresAt: true, voucherType: true, durationMonths: true, discountPercent: true, redeemedAt: true, revokedAt: true, pausedAt: true, deletedAt: true, autoIssued: true, createdAt: true }, orderBy: { createdAt: 'desc' } });
  return res.json({ vouchers });
}));

router.post('/billing/vouchers/:id/:action', asyncHandler(async (req: Request, res: Response) => {
  const action = String(req.params.action);
  if (!['pause', 'resume', 'revoke', 'delete'].includes(action)) return res.status(400).json({ error: 'Unsupported voucher action' });
  const id = String(req.params.id);
  const voucher = await prisma.accessVoucher.update({ where: { id }, data: action === 'pause' ? { pausedAt: new Date() } : action === 'resume' ? { pausedAt: null } : action === 'revoke' ? { revokedAt: new Date() } : { deletedAt: new Date() } });
  await prisma.adminAuditLog.create({ data: { adminId: req.auth?.sub ?? 'unknown', action: `${action}_access_voucher`, targetType: 'access_voucher', targetId: voucher.id, tenantId: voucher.tenantId } });
  await recordAuthAuditEvent({ tenantId: voucher.tenantId, actorType: 'admin', actorId: req.auth?.sub ?? null, action: `admin.voucher.${action}`, outcome: 'success', ip: req.ip, userAgent: req.get('user-agent'), metadata: { voucherId: voucher.id } });
  return res.json({ status: action });
}));

// Policy disclosure is visible only in the existing system-admin console.
// This endpoint exposes no contribution rows and cannot enable collection.
router.get('/commercial/policy', asyncHandler(async (_req: Request, res: Response) => {
  return res.json({ policy: COMMERCIAL_POLICY });
}));

router.get('/commercial/consent-status', asyncHandler(async (req: Request, res: Response) => {
  const statusRows = await prisma.commercialConsentGrant.groupBy({
    by: ['status'],
    _count: { _all: true },
  });
  const statusCounts = Object.fromEntries(
    statusRows.map((row) => [row.status, row._count._all]),
  );
  await prisma.adminAuditLog.create({
    data: {
      adminId: req.auth?.sub ?? 'unknown',
      action: 'view_commercial_consent_status',
      targetType: 'commercial_consent_status',
      targetId: null,
      tenantId: null,
    },
  });
  return res.json({
    collectionEnabled: COMMERCIAL_POLICY.collectionEnabled,
    statusCounts,
  });
}));

router.get('/commercial/data-intelligence/overview', asyncHandler(async (req: Request, res: Response) => {
  const query = commercialLedgerQuerySchema.parse(req.query);
  const where: Record<string, unknown> = {};
  where.deletedAt = null;
  if (query.profile) where.businessProfile = query.profile;
  if (query.categoryFamily) where.categoryFamily = query.categoryFamily;
  if (query.from || query.to) {
    where.periodStart = {
      ...(query.from ? { gte: new Date(query.from) } : {}),
      ...(query.to ? { lte: new Date(query.to) } : {}),
    };
  }
  const rows = await collectCursorPages((cursor, limit) => prisma.commercialContribution.findMany({
    where,
    select: commercialContributionSelect,
    orderBy: { recordId: 'asc' },
    ...(cursor ? { cursor: { recordId: cursor }, skip: 1 } : {}),
    take: limit,
  }));
  const eligible = dedupeCommercialRows(rows.filter(isEligibleForCommercialOutput));
  const report = buildCommercialQualityReport(rows);
  const contributingBusinesses = new Set(eligible.map((row) => row.tenantId).filter(Boolean)).size;
  const underlyingTransactions = eligible.reduce((total, row) => total + row.transactionCount, 0);
  const scopeSummaryState = eligible.length === 0
    ? 'no_data'
    : contributingBusinesses < COMMERCIAL_DISCLOSURE_THRESHOLDS.minimumContributions ||
        underlyingTransactions < COMMERCIAL_DISCLOSURE_THRESHOLDS.minimumTransactions ||
        report.mixedCurrency ||
        report.hasMissingCurrency
      ? 'suppressed'
      : 'available';
  await prisma.adminAuditLog.create({
    data: {
      adminId: req.auth?.sub ?? 'unknown',
      action: 'view_data_intelligence_overview',
      targetType: 'commercial_overview',
      targetId: null,
      tenantId: null,
    },
  });
  return res.json({
    data: {
      eligible_contributions_internal: eligible.length,
      rejected_batches: rows.filter((row) => row.status === 'rejected').length,
      eligible_contributors_internal: contributingBusinesses,
      snapshot_reference_count: new Set(eligible.map((row) => row.datasetSnapshotId).filter(Boolean)).size,
      published_dataset_count: 0,
      pending_validation_count: rows.filter((row) => row.status === 'pending').length,
      suppressed_cell_count: report.suppression.suppressedCohortCount,
      latest_period_end_utc: report.freshness.latestPeriodEndUtc,
    },
    scope_summary_state: scopeSummaryState,
    scope_summary_thresholds: COMMERCIAL_DISCLOSURE_THRESHOLDS,
    scope_summaries: scopeSummaryState === 'available'
      ? aggregateCommercialScopeMetrics(eligible)
      : {},
    meta: {
      generated_at_utc: report.asOfUtc,
      period_from_utc: query.from ?? null,
      period_to_utc: query.to ?? null,
      reporting_timezone: 'Africa/Nairobi',
      dictionary_version: report.dictionaryVersion,
      schema_version: 'ci-contribution-v2',
      currency: report.currencies.length === 1 && !report.hasMissingCurrency
        ? report.currencies[0]
        : null,
      freshness: report.freshness.status,
      coverage: {
        numerator: report.coverage.complete,
        denominator: report.sourceRowCount,
        ratio: report.coverage.completeRatio,
        state: report.sourceRowCount === 0
          ? 'no_data'
          : report.coverage.partial > 0 || report.coverage.unknown > 0
            ? 'limited'
            : 'sufficient',
      },
      warnings: report.qualityNotes,
    },
  });
}));

router.get('/commercial/partners', asyncHandler(async (req: Request, res: Response) => {
  const partners = await prisma.partner.findMany({
    select: {
      id: true,
      status: true,
      grants: {
        select: {
          id: true,
          productId: true,
          status: true,
          expiresAt: true,
          quotaPerDay: true,
        },
      },
      credentials: {
        select: {
          id: true,
          status: true,
          expiresAt: true,
          quotaPerDay: true,
          revokedAt: true,
        },
      },
      deliveries: {
        select: {
          id: true,
          status: true,
          productId: true,
          createdAt: true,
        },
        orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
        take: 21,
      },
    },
    orderBy: { createdAt: 'desc' },
  });
  await prisma.adminAuditLog.create({
    data: { adminId: req.auth?.sub ?? 'unknown', action: 'view_partner_products', targetType: 'partner', targetId: null, tenantId: null },
  });
  return res.json({ partners: partners.map((partner) => ({
    id: partner.id,
    status: partner.status,
    grants: partner.grants.map((grant) => ({
      id: grant.id,
      productId: grant.productId,
      status: grant.status,
      expiresAt: grant.expiresAt,
      quotaPerDay: grant.quotaPerDay,
    })),
    credentials: partner.credentials.map((credential) => ({
      id: credential.id,
      status: credential.status,
      expiresAt: credential.expiresAt,
      quotaPerDay: credential.quotaPerDay,
      revokedAt: credential.revokedAt,
    })),
    deliveries: partner.deliveries.slice(0, 20).map((delivery) => ({
      id: delivery.id,
      status: delivery.status,
      productId: delivery.productId,
      createdAt: delivery.createdAt,
    })),
    nextDeliveryCursor: partner.deliveries.length > 20
      ? partner.deliveries[19]?.id ?? null
      : null,
  })) });
}));

router.get('/commercial/partners/:partnerId/deliveries', asyncHandler(async (req: Request, res: Response) => {
  const partnerId = z.string().trim().min(1).max(120).parse(req.params.partnerId);
  const query = z.object({
    cursor: z.string().trim().min(1).max(120).optional(),
    limit: z.coerce.number().int().positive().max(100).default(50),
  }).strict().parse(req.query);
  const rows = await prisma.partnerDelivery.findMany({
    where: { partnerId },
    orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
    ...(query.cursor ? { cursor: { id: query.cursor }, skip: 1 } : {}),
    take: query.limit + 1,
    select: { id: true, status: true, productId: true, createdAt: true },
  });
  const page = adminPage(rows, query.limit);
  await prisma.adminAuditLog.create({
    data: {
      adminId: req.auth?.sub ?? 'unknown',
      action: 'view_partner_delivery_history',
      targetType: 'partner_delivery',
      targetId: partnerId,
      tenantId: null,
    },
  });
  return res.json({
    deliveries: page.records.map((delivery) => ({
      id: delivery.id,
      status: delivery.status,
      productId: delivery.productId,
      createdAt: delivery.createdAt.toISOString(),
    })),
    nextCursor: page.nextCursor,
  });
}));

router.post('/commercial/partners', asyncHandler(async (req: Request, res: Response) => {
  if (!COMMERCIAL_POLICY.partnerReleaseEnabled) {
    return res.status(423).json({ error: 'Commercial partner release is disabled by production policy' });
  }
  const input = z.object({
    legalName: z.string().trim().min(2).max(200),
    contractRef: z.string().trim().min(2).max(200),
    purpose: z.string().trim().min(10).max(1000),
  }).strict().parse(req.body);
  const partner = await prisma.partner.create({
    data: { legalName: input.legalName, contractRef: input.contractRef, purpose: input.purpose, status: 'contracted' },
  });
  await prisma.adminAuditLog.create({
    data: { adminId: req.auth?.sub ?? 'unknown', action: 'create_partner', targetType: 'partner', targetId: partner.id, tenantId: null },
  });
  await recordAuthAuditEvent({ actorType: 'admin', actorId: req.auth?.sub ?? null, action: 'admin.partner.create', outcome: 'success', ip: req.ip, userAgent: req.get('user-agent'), metadata: { partnerId: partner.id } });
  return res.status(201).json({ partner });
}));

router.post('/commercial/partners/:partnerId/grant', asyncHandler(async (req: Request, res: Response) => {
  if (!COMMERCIAL_POLICY.partnerReleaseEnabled) {
    return res.status(423).json({ error: 'Commercial partner release is disabled by production policy' });
  }
  const partnerId = Array.isArray(req.params.partnerId) ? req.params.partnerId[0] : req.params.partnerId;
  const input = z.object({
    productId: z.enum(['ngo_digitisation_pulse', 'manufacturer_category_brand_demand', 'supplier_replenishment_supply']),
    snapshotId: z.string().trim().min(1).max(200),
    permittedScope: z.string().trim().min(5).max(200),
    expiresAt: z.string().datetime({ offset: true }),
    quotaPerDay: z.number().int().min(1).max(10000).default(100),
  }).strict().parse(req.body);
  const partner = await prisma.partner.findUnique({ where: { id: partnerId } });
  if (!partner) return res.status(404).json({ error: 'Partner not found' });
  if (partner.status !== 'contracted') return res.status(409).json({ error: 'Partner contract is not approved' });

  const grant = await prisma.partnerGrant.create({
    data: {
      partnerId,
      productId: input.productId,
      snapshotId: input.snapshotId,
      permittedScope: input.permittedScope,
      expiresAt: new Date(input.expiresAt),
      quotaPerDay: input.quotaPerDay,
    },
  });
  const rawKey = `dukap-${crypto.randomBytes(24).toString('base64url')}`;
  const keyHash = crypto.createHash('sha256').update(rawKey).digest('hex');
  const credential = await prisma.partnerCredential.create({
    data: {
      partnerId,
      keyPrefix: rawKey.substring(0, 12),
      keyHash,
      expiresAt: new Date(input.expiresAt),
      quotaPerDay: input.quotaPerDay,
    },
  });
  await prisma.adminAuditLog.create({
    data: { adminId: req.auth?.sub ?? 'unknown', action: 'issue_partner_credential', targetType: 'partner_credential', targetId: credential.id, tenantId: null },
  });
  await recordAuthAuditEvent({ actorType: 'admin', actorId: req.auth?.sub ?? null, action: 'admin.partner_credential.issue', outcome: 'success', ip: req.ip, userAgent: req.get('user-agent'), metadata: { partnerId, credentialId: credential.id, grantId: grant.id } });
  return res.status(201).json({
    grant,
    credential: { id: credential.id, keyPrefix: credential.keyPrefix, expiresAt: credential.expiresAt, quotaPerDay: credential.quotaPerDay },
    oneTimeKey: rawKey,
  });
}));

router.post('/commercial/partners/credentials/:credentialId/revoke', asyncHandler(async (req: Request, res: Response) => {
  const credentialId = Array.isArray(req.params.credentialId) ? req.params.credentialId[0] : req.params.credentialId;
  const input = z.object({ reason: z.string().trim().min(3).max(500) }).strict().parse(req.body);
  const updated = await prisma.partnerCredential.updateMany({
    where: { id: credentialId, status: 'active' },
    data: { status: 'revoked', revokedAt: new Date() },
  });
  if (updated.count !== 1) return res.status(404).json({ error: 'Active credential not found' });
  await prisma.adminAuditLog.create({
    data: { adminId: req.auth?.sub ?? 'unknown', action: 'revoke_partner_credential', targetType: 'partner_credential', targetId: credentialId, tenantId: null },
  });
  await recordAuthAuditEvent({ actorType: 'admin', actorId: req.auth?.sub ?? null, action: 'admin.partner_credential.revoke', outcome: 'success', ip: req.ip, userAgent: req.get('user-agent'), metadata: { credentialId, reason: input.reason } });
  log('info', 'partner.credential_revoked', { credentialId, reason: input.reason });
  return res.json({ status: 'revoked' });
}));

router.get('/data-sharing/institutions', asyncHandler(async (req: Request, res: Response) => {
  const institutions = await prisma.partner.findMany({
    select: {
      id: true,
      legalName: true,
      contractRef: true,
      status: true,
      dataAccessPurposes: true,
      credentials: {
        select: { id: true, status: true, expiresAt: true, revokedAt: true, quotaPerDay: true },
        orderBy: { createdAt: 'desc' },
      },
    },
    orderBy: { createdAt: 'desc' },
  });
  return res.json({
    liveAccessEnabled: process.env.MERCHANT_DATA_SHARING_ENABLED === 'true',
    institutions: institutions.filter((institution) =>
      Array.isArray(institution.dataAccessPurposes) && institution.dataAccessPurposes.length > 0,
    ),
  });
}));

router.post('/data-sharing/institutions', asyncHandler(async (req: Request, res: Response) => {
  const input = z.object({
    legalName: z.string().trim().min(2).max(200),
    contractRef: z.string().trim().min(2).max(200),
    purpose: z.string().trim().min(10).max(1000),
    dataAccessPurposes: z.array(z.enum(['lending', 'insurance'])).min(1).max(2)
      .refine((value) => new Set(value).size === value.length),
  }).strict().parse(req.body);
  const partner = await prisma.partner.create({
    data: {
      legalName: input.legalName,
      contractRef: input.contractRef,
      purpose: input.purpose,
      dataAccessPurposes: [...input.dataAccessPurposes].sort(),
      status: 'contracted',
    },
    select: { id: true, legalName: true, status: true, dataAccessPurposes: true },
  });
  await prisma.adminAuditLog.create({
    data: {
      adminId: req.auth?.sub ?? 'unknown',
      action: 'register_data_sharing_institution',
      targetType: 'partner',
      targetId: partner.id,
      tenantId: null,
    },
  });
  return res.status(201).json({ institution: partner });
}));

router.post('/data-sharing/institutions/:partnerId/credentials', asyncHandler(async (req: Request, res: Response) => {
  const partnerId = z.string().trim().min(1).max(120).parse(req.params.partnerId);
  const input = z.object({
    expiresAt: z.string().datetime({ offset: true }),
    quotaPerDay: z.number().int().min(1).max(1000).default(100),
  }).strict().parse(req.body);
  const expiresAt = new Date(input.expiresAt);
  if (expiresAt <= new Date() || expiresAt.getTime() > Date.now() + 365 * 24 * 60 * 60 * 1000) {
    return res.status(400).json({ error: 'Institution credentials must expire within one year' });
  }
  const partner = await prisma.partner.findUnique({
    where: { id: partnerId },
    select: { id: true, status: true, dataAccessPurposes: true },
  });
  if (
    !partner ||
    partner.status !== 'contracted' ||
    !Array.isArray(partner.dataAccessPurposes) ||
    partner.dataAccessPurposes.length === 0
  ) {
    return res.status(404).json({ error: 'Contracted data-sharing institution not found' });
  }
  const rawKey = `duka-data-${crypto.randomBytes(32).toString('base64url')}`;
  const credential = await prisma.partnerCredential.create({
    data: {
      partnerId,
      keyPrefix: rawKey.substring(0, 16),
      keyHash: crypto.createHash('sha256').update(rawKey).digest('hex'),
      expiresAt,
      quotaPerDay: input.quotaPerDay,
    },
    select: { id: true, keyPrefix: true, expiresAt: true, quotaPerDay: true },
  });
  await prisma.adminAuditLog.create({
    data: {
      adminId: req.auth?.sub ?? 'unknown',
      action: 'issue_data_sharing_credential',
      targetType: 'partner_credential',
      targetId: credential.id,
      tenantId: null,
    },
  });
  return res.status(201).json({ credential, oneTimeKey: rawKey });
}));

router.get('/data-sharing/grants', asyncHandler(async (req: Request, res: Response) => {
  const query = adminCursorListQuerySchema.parse(req.query);
  const limit = Math.min(query.limit ?? 50, 100);
  const grants = await prisma.merchantDataShareGrant.findMany({
    include: {
      tenant: { select: { id: true, shopName: true } },
      partner: { select: { id: true, legalName: true } },
      evidence: { select: { payload: true, contentHash: true, generatedAt: true } },
      _count: { select: { accesses: true } },
    },
    orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
    ...(query.cursor ? { cursor: { id: query.cursor }, skip: 1 } : {}),
    take: limit + 1,
  });
  const page = adminPage(grants, limit);
  await prisma.adminAuditLog.create({
    data: {
      adminId: req.auth?.sub ?? 'unknown',
      action: 'view_merchant_data_share_grants',
      targetType: 'merchant_data_share_grant',
      targetId: null,
      tenantId: null,
    },
  });
  return res.json({
    grants: page.records.map((grant) => ({
      id: grant.id,
      tenant: grant.tenant,
      institution: grant.partner,
      purpose: grant.purpose,
      scopes: Array.isArray(grant.scopes) ? grant.scopes : [],
      periodStart: grant.periodStart.toISOString(),
      periodEnd: grant.periodEnd.toISOString(),
      createdAt: grant.createdAt.toISOString(),
      expiresAt: grant.expiresAt.toISOString(),
      revokedAt: grant.revokedAt?.toISOString() ?? null,
      status: grant.status === 'active' && grant.expiresAt <= new Date() ? 'expired' : grant.status,
      evidencePack: grant.evidence ? {
        payload: grant.evidence.payload,
        contentHash: grant.evidence.contentHash,
        generatedAt: grant.evidence.generatedAt.toISOString(),
      } : null,
      recipientReadCount: grant._count.accesses,
    })),
    nextCursor: page.nextCursor,
  });
}));

router.post('/data-sharing/institutions/:partnerId/revoke', asyncHandler(async (req: Request, res: Response) => {
  const partnerId = z.string().trim().min(1).max(120).parse(req.params.partnerId);
  const updated = await prisma.partner.updateMany({
    where: { id: partnerId, status: 'contracted' },
    data: { status: 'suspended' },
  });
  if (updated.count !== 1) return res.status(404).json({ error: 'Active data-sharing institution not found' });
  await prisma.partnerCredential.updateMany({
    where: { partnerId, status: 'active' },
    data: { status: 'revoked', revokedAt: new Date() },
  });
  await prisma.merchantDataShareGrant.updateMany({
    where: { partnerId, status: 'active' },
    data: { status: 'revoked', revokedAt: new Date() },
  });
  await prisma.adminAuditLog.create({
    data: {
      adminId: req.auth?.sub ?? 'unknown',
      action: 'suspend_data_sharing_institution',
      targetType: 'partner',
      targetId: partnerId,
      tenantId: null,
    },
  });
  return res.json({ status: 'suspended' });
}));

router.get('/commercial/data-intelligence/datasets', asyncHandler(async (req: Request, res: Response) => {
  const rows = await collectCursorPages((cursor, limit) => prisma.commercialContribution.findMany({
    where: {
      datasetSnapshotId: { not: null },
      tenantId: { not: null },
      status: 'accepted',
      retentionState: 'active',
      deletedAt: null,
      consentPurposeVersion: { not: '' },
    },
    select: {
      recordId: true,
      tenantId: true,
      datasetSnapshotId: true,
      periodStart: true,
      periodEnd: true,
      schemaVersion: true,
      normalizedVersion: true,
      status: true,
    },
    orderBy: { recordId: 'asc' },
    ...(cursor ? { cursor: { recordId: cursor }, skip: 1 } : {}),
    take: limit,
  }));
  const grouped = new Map<string, {
    row: typeof rows[number];
    contributionCount: number;
    businesses: Set<string>;
  }>();
  for (const row of rows) {
    if (!row.datasetSnapshotId || !row.tenantId?.trim()) continue;
    const current = grouped.get(row.datasetSnapshotId);
    if (!current) {
      grouped.set(row.datasetSnapshotId, {
        row,
        contributionCount: 1,
        businesses: new Set(row.tenantId ? [row.tenantId] : []),
      });
    } else {
      current.contributionCount++;
      if (row.tenantId) current.businesses.add(row.tenantId);
      if (row.periodStart > current.row.periodStart) current.row = row;
    }
  }
  await prisma.adminAuditLog.create({
    data: {
      adminId: req.auth?.sub ?? 'unknown',
      action: 'view_data_intelligence_datasets',
      targetType: 'commercial_datasets',
      targetId: null,
      tenantId: null,
    },
  });
  return res.json({
    data: [...grouped.entries()].map(([snapshotId, group]) => ({
      snapshot_id: snapshotId,
      period_start_utc: group.row.periodStart.toISOString(),
      period_end_utc: group.row.periodEnd.toISOString(),
      schema_version: group.row.schemaVersion,
      normalized_version: group.row.normalizedVersion,
      source_contribution_count: group.contributionCount,
      contributing_businesses: group.businesses.size,
      artifact_state: 'reference_only',
    })),
    meta: {
      generated_at_utc: new Date().toISOString(),
      reporting_timezone: 'Africa/Nairobi',
      dictionary_version: 'duka-pos-data-dictionary-v2',
      schema_version: 'ci-contribution-v2',
      freshness: 'current',
      coverage: { numerator: 0, denominator: grouped.size, ratio: grouped.size === 0 ? null : 0, state: grouped.size === 0 ? 'no_data' : 'not_published' },
      warnings: grouped.size === 0
        ? ['No eligible dataset snapshot references are registered']
        : ['Snapshot IDs are contribution references; no immutable dataset publication pipeline is registered'],
    },
  });
}));

// Restricted source-of-truth view. This is deliberately under the existing
// system-admin boundary; no merchant, analyst, or partner route is mounted.
router.get('/commercial/ledger', asyncHandler(async (req: Request, res: Response) => {
  const query = commercialLedgerQuerySchema.parse(req.query);
  const where: Record<string, unknown> = {};
  if (query.profile) where.businessProfile = query.profile;
  if (query.categoryFamily) where.categoryFamily = query.categoryFamily;
  if (query.batchId) where.batchId = query.batchId;
  if (query.status) where.status = query.status;
  if (query.from || query.to) {
    where.periodStart = {
      ...(query.from ? { gte: new Date(query.from) } : {}),
      ...(query.to ? { lte: new Date(query.to) } : {}),
    };
  }
  const rows = await prisma.commercialContribution.findMany({
    where,
    select: commercialContributionSelect,
    orderBy: [{ acceptedAt: 'desc' }, { recordId: 'desc' }],
    ...(query.cursor ? { cursor: { recordId: query.cursor }, skip: 1 } : {}),
    take: query.limit + 1,
  });
  const hasNextPage = rows.length > query.limit;
  const page = hasNextPage ? rows.slice(0, query.limit) : rows;
  await prisma.adminAuditLog.create({
    data: {
      adminId: req.auth?.sub ?? 'unknown',
      action: 'view_commercial_ledger',
      targetType: 'commercial_contribution',
      targetId: query.batchId ?? null,
      tenantId: null,
    },
  });
  return res.json({
    policy: {
      policyId: COMMERCIAL_POLICY.policyId,
      version: COMMERCIAL_POLICY.version,
      collectionEnabled: COMMERCIAL_POLICY.collectionEnabled,
      access: 'restricted_system_admin',
    },
    contributions: page.map(projectCommercialContribution),
    nextCursor: hasNextPage ? page[page.length - 1]?.recordId ?? null : null,
  });
}));

// Internal quality/reconciliation view. It is intentionally not mounted as a
// partner endpoint and returns suppressed cohorts as metadata, never as data.
router.get('/commercial/aggregate-preview', asyncHandler(async (req: Request, res: Response) => {
  const query = commercialLedgerQuerySchema.parse(req.query);
  const rows = await collectCursorPages((cursor, limit) => prisma.commercialContribution.findMany({
    where: {
      status: 'accepted',
      retentionState: 'active',
      deletedAt: null,
      ...(query.profile ? { businessProfile: query.profile } : {}),
      ...(query.categoryFamily ? { categoryFamily: query.categoryFamily } : {}),
      ...(query.from || query.to ? { periodStart: { ...(query.from ? { gte: new Date(query.from) } : {}), ...(query.to ? { lte: new Date(query.to) } : {}) } } : {}),
    },
    select: commercialContributionSelect,
    orderBy: { recordId: 'asc' },
    ...(cursor ? { cursor: { recordId: cursor }, skip: 1 } : {}),
    take: limit,
  }));
  const eligible = rows.filter(isEligibleForCommercialOutput);
  const aggregates = aggregateCommercialRows(dedupeCommercialRows(eligible));
  const partnerSafeAggregates = prepareCommercialAggregateOutput('approved_aggregate_dataset', aggregates);
  await prisma.adminAuditLog.create({
    data: { adminId: req.auth?.sub ?? 'unknown', action: 'view_commercial_aggregate_preview', targetType: 'commercial_aggregate', tenantId: null },
  });
  return res.json({
    policy: { collectionEnabled: COMMERCIAL_POLICY.collectionEnabled, access: 'restricted_system_admin' },
    aggregates,
    // Partner release is separately gated; partner-safe output is aggregate-only.
    partnerSafeAggregates,
    eligibleContributionCount: eligible.length,
    suppressedGroupCount: aggregates.filter((aggregate) => aggregate.suppressed).length,
  });
}));

// Internal data-quality view. It returns definitions and reconciliation
// metadata, never the contribution rows themselves, and remains inside the
// system-admin boundary while collection is disabled.
router.get('/commercial/quality', asyncHandler(async (req: Request, res: Response) => {
  const query = commercialLedgerQuerySchema.parse(req.query);
  const rows = await collectCursorPages((cursor, limit) => prisma.commercialContribution.findMany({
    where: {
      deletedAt: null,
      ...(query.profile ? { businessProfile: query.profile } : {}),
      ...(query.categoryFamily ? { categoryFamily: query.categoryFamily } : {}),
      ...(query.batchId ? { batchId: query.batchId } : {}),
      ...(query.status ? { status: query.status } : {}),
      ...(query.from || query.to ? { periodStart: { ...(query.from ? { gte: new Date(query.from) } : {}), ...(query.to ? { lte: new Date(query.to) } : {}) } } : {}),
    },
    select: commercialContributionSelect,
    orderBy: { recordId: 'asc' },
    ...(cursor ? { cursor: { recordId: cursor }, skip: 1 } : {}),
    take: limit,
  }));
  const report = buildCommercialQualityReport(rows);
  await prisma.adminAuditLog.create({
    data: { adminId: req.auth?.sub ?? 'unknown', action: 'view_commercial_quality', targetType: 'commercial_quality', targetId: query.batchId ?? null, tenantId: null },
  });
  return res.json({
    policy: { collectionEnabled: COMMERCIAL_POLICY.collectionEnabled, access: 'restricted_system_admin' },
    definitions: {
      dictionaryVersion: report.dictionaryVersion,
      qualityStates: report.qualityStates,
      metricDefinitions: report.metricDefinitions,
      currency: 'ISO-4217 uppercase code; cohorts never mix currencies',
      money: 'integer minor units',
      coverage: 'complete, partial or unknown source coverage',
      freshnessThresholdDays: report.freshness.thresholdDays,
      suppression: COMMERCIAL_DISCLOSURE_THRESHOLDS,
      reproducibility: 'SHA-256 fingerprint over sorted eligible normalized contribution inputs',
    },
    report,
  });
}));

const commercialWithdrawalSchema = z.object({
  reason: z.string().trim().min(1).max(500),
}).strict();

// Withdrawal is an append-only state transition. It makes the contribution
// ineligible for every future aggregate while retaining a minimal audit trail.
router.post('/commercial/ledger/:recordId/withdraw', asyncHandler(async (req: Request, res: Response) => {
  const input = commercialWithdrawalSchema.parse(req.body);
  const recordId = Array.isArray(req.params.recordId) ? req.params.recordId[0] : req.params.recordId;
  const existing = await prisma.commercialContribution.findUnique({ where: { recordId } });
  if (!existing) return res.status(404).json({ error: 'Commercial contribution not found' });
  const db = getD1DatabaseBinding();
  const results = await db.batch([
    db.prepare(`
      UPDATE commercial_contributions
      SET status = 'withdrawn', retention_state = 'withdrawn'
      WHERE record_id = ?
    `).bind(recordId),
    prepareAdminAudit({
      adminId: req.auth?.sub ?? 'unknown',
      action: 'withdraw_commercial_contribution',
      targetType: 'commercial_contribution',
      targetId: recordId,
      onlyAfterSuccessfulWrite: true,
    }, db),
  ]);
  if ((results[0]?.meta.changes ?? 0) !== 1) throw new Error('Commercial contribution could not be withdrawn');
  const updated = await prisma.commercialContribution.findUnique({
    where: { recordId },
    select: commercialContributionSelect,
  });
  if (!updated) throw new Error('Withdrawn commercial contribution could not be reloaded');
  log('info', 'commercial.contribution_withdrawn', { recordId, reason: input.reason, adminId: req.auth?.sub ?? 'unknown' });
  return res.json({ contribution: projectCommercialContribution(updated), withdrawn: true });
}));

const commercialRetentionSchema = z.object({
  olderThanDays: z.coerce.number().int().min(30).max(3650).default(365),
  dryRun: z.boolean().default(true),
}).strict();

// Retention expires eligible source rows rather than silently rewriting them;
// all output queries exclude expired/deleted rows through the eligibility gate.
router.post('/commercial/retention/run', asyncHandler(async (req: Request, res: Response) => {
  const input = commercialRetentionSchema.parse(req.body ?? {});
  const cutoff = commercialRetentionCutoff(new Date(), input.olderThanDays);
  const where = { retentionState: 'active', acceptedAt: { lt: cutoff } };
  const expiredCount = await prisma.commercialContribution.count({ where });
  if (!input.dryRun && expiredCount > 0) {
    await prisma.commercialContribution.updateMany({
      where,
      data: { status: 'deleted', retentionState: 'expired', deletedAt: new Date() },
    });
  }
  await prisma.adminAuditLog.create({
    data: {
      adminId: req.auth?.sub ?? 'unknown',
      action: input.dryRun ? 'dry_run_commercial_retention' : 'expire_commercial_contributions',
      targetType: 'commercial_contribution',
      tenantId: null,
    },
  });
  return res.json({ expiredCount, olderThanDays: input.olderThanDays, dryRun: input.dryRun, cutoff: cutoff.toISOString() });
}));

// ---------------------------------------------------------------------------
// Platform announcements — delivered by the public update manifest on the
// next app check. They contain no tenant data and are still audit logged.
// ---------------------------------------------------------------------------

router.get('/announcement', asyncHandler(async (_req: Request, res: Response) => {
  const rows = await prisma.systemSettings.findMany({
    where: { key: { in: ['platform_announcement_id', 'platform_announcement_title', 'platform_announcement_body', 'platform_announcement_active'] } },
  });
  const values = Object.fromEntries(rows.map((row) => [row.key, row.value]));
  if (values.platform_announcement_active !== 'true' || !values.platform_announcement_id) {
    return res.json({ announcement: null });
  }
  return res.json({ announcement: {
    id: values.platform_announcement_id,
    title: redactPiiText(values.platform_announcement_title) ?? '',
    body: redactPiiText(values.platform_announcement_body) ?? '',
  } });
}));

router.post('/announcement', asyncHandler(async (req: Request, res: Response) => {
  const input = parseBody(platformAnnouncementSchema, req.body);
  const title = redactPiiText(input.title) ?? 'Announcement';
  const body = redactPiiText(input.body) ?? '';
  const id = crypto.randomUUID();
  const db = getD1DatabaseBinding();
  const announcementValues = {
    platform_announcement_id: id,
    platform_announcement_title: title,
    platform_announcement_body: body,
    platform_announcement_active: String(input.active),
  };
  const updatedAt = new Date().toISOString();
  await db.batch([
    ...Object.entries(announcementValues).map(([key, value]) => db.prepare(`
      INSERT INTO system_settings (id, key, value, updated_at) VALUES (?, ?, ?, ?)
      ON CONFLICT (key) DO UPDATE SET value = excluded.value, updated_at = excluded.updated_at
    `).bind(crypto.randomUUID(), key, value, updatedAt)),
    prepareAdminAudit({
      adminId: req.auth?.sub ?? 'unknown',
      action: 'publish_platform_announcement',
      targetType: 'platform_announcement',
      targetId: id,
    }, db),
  ]);
  platformAnnouncementNotifier?.({ id, title, body });
  await broadcastAdmin({ type: 'platform_announcement', announcement: { id, title, body } });
  await recordAuthAuditEvent({ actorType: 'admin', actorId: req.auth?.sub ?? null, action: 'admin.announcement.publish', outcome: 'success', ip: req.ip, userAgent: req.get('user-agent'), metadata: { announcementId: id } });
  return res.status(201).json({ id, title, body, active: input.active });
}));

router.delete('/announcement', asyncHandler(async (req: Request, res: Response) => {
  await prisma.systemSettings.updateMany({ where: { key: 'platform_announcement_active' }, data: { value: 'false' } });
  await prisma.adminAuditLog.create({ data: { adminId: req.auth?.sub ?? 'unknown', action: 'clear_platform_announcement', targetType: 'platform_announcement', tenantId: null } });
  await recordAuthAuditEvent({ actorType: 'admin', actorId: req.auth?.sub ?? null, action: 'admin.announcement.clear', outcome: 'success', ip: req.ip, userAgent: req.get('user-agent') });
  platformAnnouncementNotifier?.({ id: '', title: '', body: '' });
  await broadcastAdmin({ type: 'platform_announcement_cleared' });
  return res.status(204).send();
}));

// ---------------------------------------------------------------------------
// GET /api/admin/dashboard — platform overview
// ---------------------------------------------------------------------------

router.get(
  '/dashboard',
  asyncHandler(async (_req: Request, res: Response) => {
    const [tenantCount, activeUserCount, sales, profileRows] = await Promise.all([
      prisma.tenant.count({ where: { deletedAt: null } }),
      prisma.profile.count({ where: { active: true, deletedAt: null } }),
      prisma.sale.aggregate({ _count: true, _sum: { total: true, profit: true } }),
      prisma.tenant.groupBy({ by: ['businessProfile'], where: { deletedAt: null }, _count: { _all: true } }),
    ]);
    const churnByRisk = await prisma.churnSnapshot.groupBy({
      by: ['risk'],
      _count: { risk: true },
    });
    const distribution: Record<string, number> = {};
    for (const row of churnByRisk as Array<{ risk: string; _count: { risk: number } }>) {
      distribution[row.risk] = row._count.risk;
    }
    return res.json({
      tenants: tenantCount,
      activeUsers: activeUserCount,
      sales: {
        count: sales._count,
        total: Number(sales._sum.total ?? 0),
        profit: Number(sales._sum.profit ?? 0),
      },
      churnByRisk: distribution,
      businessProfiles: Object.fromEntries(
        ['drinks', 'duka', 'fashion', 'open'].map((profile) => [
          profile,
          (profileRows as Array<{ businessProfile: string; _count: { _all: number } }>)
              .find((row) => row.businessProfile === profile)?._count._all ?? 0,
        ]),
      ),
    });
  })
);

// ---------------------------------------------------------------------------
// GET /api/admin/churn — churn snapshots across all tenants
// ---------------------------------------------------------------------------

router.get(
  '/churn',
  asyncHandler(async (req: Request, res: Response) => {
    const { from, to, tenantId, limit, cursor } = parseBody(adminCursorListQuerySchema, req.query);
    const where: Record<string, unknown> = {};
    if (tenantId) where.tenantId = tenantId;
    if (from || to) {
      where.date = {};
      if (from) (where.date as Record<string, unknown>).gte = from;
      if (to) (where.date as Record<string, unknown>).lte = to;
    }
    const rows = await prisma.churnSnapshot.findMany({
      where,
      include: { tenant: { select: { id: true, shopName: true } } },
      orderBy: [{ computedAt: 'desc' }, { id: 'desc' }],
      ...(cursor ? { cursor: { id: cursor }, skip: 1 } : {}),
      take: limit + 1,
    });
    const page = adminPage(rows, limit);
    const now = Date.now();
    const snapshotsWithCurrentRisk = page.records.map((snapshot) => {
      const elapsedDays = Math.max(
        0,
        Math.floor((now - snapshot.computedAt.getTime()) / (24 * 60 * 60 * 1000)),
      );
      const daysSinceLastActive = snapshot.daysSinceLastActive + elapsedDays;
      const risk = daysSinceLastActive >= 14
        ? 'high'
        : daysSinceLastActive >= 7
          ? 'medium'
          : daysSinceLastActive >= 3
            ? 'low'
            : 'none';
      const score = risk === 'high'
        ? 0.9
        : risk === 'medium'
          ? 0.6
          : risk === 'low'
            ? 0.3
            : 0;
      return { ...snapshot, daysSinceLastActive, risk, score };
    });
    return res.json({ snapshots: snapshotsWithCurrentRisk, nextCursor: page.nextCursor });
  })
);

// ---------------------------------------------------------------------------
// GET /api/admin/sales — sales across all tenants
// ---------------------------------------------------------------------------

const adminSalesQuerySchema = adminListQuerySchema.extend({
  cursor: z.string().trim().min(1).max(120).optional(),
}).strict();

router.get(
  '/sales',
  asyncHandler(async (req: Request, res: Response) => {
    const { from, to, tenantId, limit, cursor } = parseBody(adminSalesQuerySchema, req.query);
    const fromDate = from ? new Date(from) : new Date(Date.now() - 30 * 24 * 60 * 60 * 1000);
    const toDate = to ? new Date(to) : new Date();
    if (!Number.isFinite(fromDate.getTime()) || !Number.isFinite(toDate.getTime()) || fromDate > toDate) {
      return res.status(400).json({ error: 'Invalid report date range' });
    }
    const where: Record<string, unknown> = { createdAt: { gte: fromDate, lte: toDate } };
    if (tenantId) where.tenantId = tenantId;
    const [rows, summary, returnAdjustments] = await Promise.all([
      prisma.sale.findMany({
        where,
        select: {
          id: true,
          tenantId: true,
          total: true,
          profit: true,
          paymentMethod: true,
          createdAt: true,
          tenant: { select: { id: true, shopName: true } },
        },
        orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
        ...(cursor ? { cursor: { id: cursor }, skip: 1 } : {}),
        take: limit + 1,
      }),
      prisma.sale.aggregate({
        where,
        _count: { _all: true },
        _sum: { total: true, profit: true },
      }),
      prisma.$queryRaw<Array<{ total_minor: unknown; profit_minor: unknown }>>(
        Prisma.sql`
          SELECT
            COALESCE(SUM(CAST(json_extract(payload, '$.total') AS INTEGER)), 0)
              AS total_minor,
            COALESCE(SUM(CAST(json_extract(payload, '$.profit') AS INTEGER)), 0)
              AS profit_minor
          FROM sync_records
          WHERE kind = 'returns'
            AND created_at >= ${fromDate}
            AND created_at <= ${toDate}
            AND json_extract(payload, '$.kind') IN ('refund', 'credit_note')
            ${tenantId ? Prisma.sql`AND tenant_id = ${tenantId}` : Prisma.empty}
        `,
      ),
    ]);
    const returnTotalMinor = Number(returnAdjustments[0]?.total_minor ?? 0);
    const returnProfitMinor = Number(returnAdjustments[0]?.profit_minor ?? 0);
    if (
      !Number.isSafeInteger(returnTotalMinor) ||
      !Number.isSafeInteger(returnProfitMinor)
    ) {
      throw new Error('Stored return totals exceed the supported money range');
    }
    const hasMore = rows.length > limit;
    const sales = hasMore ? rows.slice(0, limit) : rows;
    return res.json({
      sales,
      nextCursor: hasMore ? sales[sales.length - 1]?.id ?? null : null,
      summary: {
        total:
          (Math.round(Number(summary._sum.total ?? 0) * 100) -
            returnTotalMinor) /
          100,
        profit:
          (Math.round(Number(summary._sum.profit ?? 0) * 100) -
            returnProfitMinor) /
          100,
        transactions: summary._count._all,
      },
    });
  })
);

// GET /api/admin/laybys — current lay-by snapshots across all shops.
router.get(
  '/laybys',
  asyncHandler(async (req: Request, res: Response) => {
    const { tenantId, limit, cursor } = parseBody(adminCursorListQuerySchema, req.query);
    const rows = await prisma.syncRecord.findMany({
      where: { kind: 'laybys', ...(tenantId ? { tenantId } : {}) },
      orderBy: [{ updatedAt: 'desc' }, { id: 'desc' }],
      ...(cursor ? { cursor: { id: cursor }, skip: 1 } : {}),
      take: limit + 1,
      include: { tenant: { select: { id: true, shopName: true, businessProfile: true } } },
    });
    const page = adminPage(rows, limit);
    return res.json({
      laybys: page.records.map((record) => {
        const payload = record.payload as Record<string, unknown>;
        const items = Array.isArray(payload.items) ? payload.items.map((item) => {
          const row = item as Record<string, unknown>;
          return {
            productName: row.productName,
            variantName: row.variantName,
            qty: row.qty,
            totalMinor: row.totalMinor,
          };
        }) : [];
        const payments = Array.isArray(payload.payments) ? payload.payments.map((payment) => {
          const row = payment as Record<string, unknown>;
          return {
            amountMinor: row.amountMinor,
            direction: row.direction,
            method: row.method,
          };
        }) : [];
        return {
          localId: payload.localId,
          uuid: payload.uuid,
          status: payload.status,
          totalMinor: payload.totalMinor,
          paidMinor: payload.paidMinor,
          dueAt: payload.dueAt,
          createdAt: payload.createdAt,
          items,
          payments,
          remoteId: record.id,
          remoteUpdatedAt: record.updatedAt.toISOString(),
          tenant: record.tenant,
        };
      }),
      nextCursor: page.nextCursor,
    });
  }),
);

router.get('/exchanges', asyncHandler(async (req: Request, res: Response) => {
  const { tenantId, limit, cursor } = parseBody(adminCursorListQuerySchema, req.query);
  const rows = await prisma.syncRecord.findMany({
    where: { kind: 'exchanges', ...(tenantId ? { tenantId } : {}) },
    orderBy: [{ updatedAt: 'desc' }, { id: 'desc' }],
    ...(cursor ? { cursor: { id: cursor }, skip: 1 } : {}),
    take: limit + 1,
    include: { tenant: { select: { id: true, shopName: true, businessProfile: true } } },
  });
  const page = adminPage(rows, limit);
  return res.json({ exchanges: page.records.map((record) => {
    const payload = record.payload as Record<string, unknown>;
    return {
      localId: payload.localId,
      uuid: payload.uuid,
      originalSaleLocalId: payload.originalSaleLocalId,
      returnLocalId: payload.returnLocalId,
      replacementSaleLocalId: payload.replacementSaleLocalId,
      status: payload.status,
      returnedTotalMinor: payload.returnedTotalMinor,
      replacementTotalMinor: payload.replacementTotalMinor,
      differenceMinor: payload.differenceMinor,
      differenceDirection: payload.differenceDirection,
      createdAt: payload.createdAt,
      remoteId: record.id,
      remoteUpdatedAt: record.updatedAt.toISOString(),
      tenant: record.tenant,
    };
  }), nextCursor: page.nextCursor });
}));

// ---------------------------------------------------------------------------
// GET /api/admin/sessions — app sessions across all tenants
// ---------------------------------------------------------------------------

const sessionActivityQuerySchema = adminListQuerySchema.extend({
  offset: z.coerce.number().int().nonnegative().max(100000).default(0),
}).strict();

router.get(
  '/sessions',
  asyncHandler(async (req: Request, res: Response) => {
    const { from, tenantId, limit, offset } = parseBody(sessionActivityQuerySchema, req.query);
    const fromDate = from ? new Date(from) : new Date(Date.now() - 30 * 24 * 60 * 60 * 1000);
    if (!Number.isFinite(fromDate.getTime())) {
      return res.status(400).json({ error: 'Invalid report date range' });
    }
    const where: Record<string, unknown> = { sessionJti: { not: null }, at: { gte: fromDate } };
    if (tenantId) where.tenantId = tenantId;
    const groups = await prisma.telemetryEvent.groupBy({
      by: ['sessionJti', 'tenantId'], where, _count: { _all: true }, _min: { at: true }, _max: { at: true },
      orderBy: [{ _max: { at: 'desc' } }, { sessionJti: 'asc' }, { tenantId: 'asc' }],
      skip: offset,
      take: limit + 1,
    });
    const sessionIds = groups.map((g) => g.sessionJti).filter((id): id is string => Boolean(id));
    const [tenantRows, deviceRows] = await Promise.all([
      prisma.tenant.findMany({ where: { id: { in: [...new Set(groups.map((g) => g.tenantId))] } }, select: { id: true, shopName: true } }),
      sessionIds.length ? prisma.telemetryEvent.findMany({ where: { sessionJti: { in: sessionIds } }, select: { sessionJti: true, deviceId: true }, distinct: ['sessionJti'], orderBy: { at: 'desc' } }) : Promise.resolve([]),
    ]);
    const tenantsById = new Map(tenantRows.map((t) => [t.id, t]));
    const devicesBySession = new Map(deviceRows.map((d) => [d.sessionJti, d.deviceId]));
    const hasMore = groups.length > limit;
    const sessions = groups.slice(0, limit).filter((g) => g.sessionJti && g._min.at && g._max.at).map((g) => ({
      id: g.sessionJti!, tenantId: g.tenantId, tenant: tenantsById.get(g.tenantId) ?? null,
      deviceId: publicDeviceIdentifier(devicesBySession.get(g.sessionJti!), g.tenantId),
      createdAt: g._min.at!, lastActivityAt: g._max.at!, expiresAt: new Date(g._max.at!.getTime() + 60 * 60 * 1000),
      eventCount: g._count._all,
    })).sort((a, b) => b.lastActivityAt.getTime() - a.lastActivityAt.getTime());
    return res.json({ sessions, nextOffset: hasMore ? offset + limit : null });
  })
);

router.get('/auth-sessions/summary', asyncHandler(async (req: Request, res: Response) => {
  const tenantId = tenantIdentifier.optional().parse(req.query.tenantId);
  const now = new Date();
  const [rows, legacyRows] = await Promise.all([
    prisma.authSession.groupBy({
      by: ['tenantId', 'actorType'],
      where: {
        ...(tenantId ? { tenantId } : {}),
        revokedAt: null,
        OR: [{ expiresAt: null }, { expiresAt: { gt: now } }],
      },
      _count: { _all: true },
      _max: { lastSeenAt: true },
    }),
    prisma.appSession.groupBy({
      by: ['tenantId'],
      where: {
        ...(tenantId ? { tenantId } : {}),
        expiresAt: { gt: now },
      },
      _count: { _all: true },
      _max: { createdAt: true },
    }),
  ]);
  const sessions = rows.map((row) => ({
    tenantId: row.tenantId,
    actorType: row.actorType,
    activeCount: row._count._all,
    lastSeenAt: row._max.lastSeenAt?.toISOString() ?? null,
  }));
  const legacyAppSessions = legacyRows.map((row) => ({
    tenantId: row.tenantId,
    activeCount: row._count._all,
    latestIssuedAt: row._max.createdAt?.toISOString() ?? null,
  }));
  return res.json({
    totalActive: sessions.reduce((total, row) => total + row.activeCount, 0),
    sessions,
    legacyAppSessions,
  });
}));

const telemetryAdminListQuerySchema = z.object({
  tenantId: tenantIdentifier.optional(),
  name: z.string().trim().min(1).max(120).regex(/^[A-Za-z0-9_.-]+$/).optional(),
  from: z.string().datetime().optional(),
  to: z.string().datetime().optional(),
  cursor: z.string().trim().min(1).max(120).optional(),
  limit: z.coerce.number().int().positive().max(200).default(100),
}).strict().superRefine((query, context) => {
  if (query.from && query.to && new Date(query.from) > new Date(query.to)) {
    context.addIssue({
      code: 'custom',
      path: ['to'],
      message: 'End date must be on or after start date',
    });
  }
});

router.get('/telemetry/events', asyncHandler(async (req: Request, res: Response) => {
  const query = parseBody(telemetryAdminListQuerySchema, req.query);
  const where: Record<string, unknown> = {};
  if (query.tenantId) where.tenantId = query.tenantId;
  if (query.name) where.name = query.name;
  if (query.from || query.to) {
    where.at = {
      ...(query.from ? { gte: new Date(query.from) } : {}),
      ...(query.to ? { lte: new Date(query.to) } : {}),
    };
  }
  const records = await prisma.telemetryEvent.findMany({
    where,
    select: {
      id: true,
      tenantId: true,
      deviceId: true,
      sessionJti: true,
      name: true,
      at: true,
      route: true,
      createdAt: true,
      tenant: { select: { id: true, shopName: true } },
    },
    orderBy: [{ at: 'desc' }, { id: 'desc' }],
    ...(query.cursor ? { cursor: { id: query.cursor }, skip: 1 } : {}),
    take: query.limit + 1,
  });
  const hasMore = records.length > query.limit;
  const events = hasMore ? records.slice(0, query.limit) : records;
  return res.json({
    events: events.map((event) => ({
      ...event,
      deviceId: publicDeviceIdentifier(event.deviceId, event.tenantId),
      route: scrubDiagnostic(event.route),
    })),
    nextCursor: hasMore ? events[events.length - 1]?.id ?? null : null,
  });
}));

const observabilityRangeSchema = z.object({
  range: z.enum(['24h', '7d', '30d']).default('24h'),
}).strict();

function rangeStart(range: '24h' | '7d' | '30d'): Date {
  const durationMs = range === '24h'
    ? 24 * 60 * 60 * 1000
    : range === '7d'
      ? 7 * 24 * 60 * 60 * 1000
      : 30 * 24 * 60 * 60 * 1000;
  return new Date(Date.now() - durationMs);
}

router.get('/observability/telemetry', asyncHandler(async (req: Request, res: Response) => {
  const { range } = parseBody(observabilityRangeSchema, req.query);
  const from = rangeStart(range);
  const where = { at: { gte: from } };
  const [eventCount, eventTypes, trend] = await Promise.all([
    prisma.telemetryEvent.count({ where }),
    prisma.telemetryEvent.groupBy({
      by: ['name'],
      where,
      _count: { _all: true },
      orderBy: { _count: { name: 'desc' } },
      take: 8,
    }),
    getD1DatabaseBinding().prepare(`
      SELECT strftime('%Y-%m-%dT%H:00:00Z', at) AS hour, COUNT(*) AS count
      FROM telemetry_events
      WHERE at >= ?
      GROUP BY hour
      ORDER BY hour ASC
    `).bind(from.toISOString()).all<{ hour: string; count: number }>(),
  ]);
  return res.json({
    range,
    from: from.toISOString(),
    eventCount,
    eventTypes: eventTypes.map((row) => ({ name: row.name, count: row._count._all })),
    trend: trend.results ?? [],
  });
}));

router.get('/observability/sync-health', asyncHandler(async (req: Request, res: Response) => {
  const { range } = parseBody(observabilityRangeSchema, req.query);
  const from = rangeStart(range);
  const routes = OWNER_SYNC_DOMAINS.map(ownerSyncRoute);
  const routePlaceholders = routes.map(() => '?').join(', ');
  const result = await getD1DatabaseBinding().prepare(`
    WITH sync_events AS (
      SELECT id, tenant_id, device_id, route, name, at
      FROM telemetry_events
      WHERE at >= ?
        AND name IN (?, ?)
        AND route IN (${routePlaceholders})
        AND device_id IS NOT NULL
    ),
    ranked_events AS (
      SELECT
        tenant_id,
        device_id,
        route,
        name,
        at,
        ROW_NUMBER() OVER (
          PARTITION BY tenant_id, device_id, route
          ORDER BY at DESC, id DESC
        ) AS position
      FROM sync_events
    ),
    latest_device_states AS (
      SELECT
        substr(route, 7) AS domain,
        COUNT(*) AS reporting_devices,
        SUM(CASE WHEN name = ? THEN 1 ELSE 0 END) AS successful_devices,
        SUM(CASE WHEN name = ? THEN 1 ELSE 0 END) AS failed_devices,
        MAX(at) AS last_attempt_at
      FROM ranked_events
      WHERE position = 1
      GROUP BY route
    ),
    attempt_totals AS (
      SELECT
        substr(route, 7) AS domain,
        COUNT(*) AS attempts,
        SUM(CASE WHEN name = ? THEN 1 ELSE 0 END) AS failures,
        MAX(CASE WHEN name = ? THEN at ELSE NULL END) AS last_failure_at
      FROM sync_events
      GROUP BY route
    )
    SELECT
      latest_device_states.domain,
      latest_device_states.reporting_devices,
      latest_device_states.successful_devices,
      latest_device_states.failed_devices,
      latest_device_states.last_attempt_at,
      attempt_totals.attempts,
      attempt_totals.failures,
      attempt_totals.last_failure_at
    FROM latest_device_states
    JOIN attempt_totals USING (domain)
  `).bind(
    from.toISOString(),
    OWNER_SYNC_SUCCESS_EVENT,
    OWNER_SYNC_FAILURE_EVENT,
    ...routes,
    OWNER_SYNC_SUCCESS_EVENT,
    OWNER_SYNC_FAILURE_EVENT,
    OWNER_SYNC_FAILURE_EVENT,
    OWNER_SYNC_FAILURE_EVENT,
  ).all<{
    domain: string;
    reporting_devices: number;
    successful_devices: number;
    failed_devices: number;
    last_attempt_at: string;
    attempts: number;
    failures: number;
    last_failure_at: string | null;
  }>();
  const byDomain = new Map((result.results ?? []).map((row) => [row.domain, row]));
  return res.json({
    range,
    from: from.toISOString(),
    domains: OWNER_SYNC_DOMAINS.map((domain) => {
      const row = byDomain.get(domain);
      return {
        domain,
        reportingDevices: row?.reporting_devices ?? 0,
        latestSuccessDevices: row?.successful_devices ?? 0,
        latestFailureDevices: row?.failed_devices ?? 0,
        latestAttemptAt: row?.last_attempt_at ?? null,
        attempts: row?.attempts ?? 0,
        failures: row?.failures ?? 0,
        latestFailureAt: row?.last_failure_at ?? null,
      };
    }),
  });
}));

router.get('/observability/diagnostics', asyncHandler(async (req: Request, res: Response) => {
  const { range } = parseBody(observabilityRangeSchema, req.query);
  const from = rangeStart(range);
  const [deviceCount, entries] = await Promise.all([
    prisma.deviceDiagnostic.count(),
    prisma.deviceCrashEntry.groupBy({
      by: ['kind'],
      where: { createdAt: { gte: from } },
      _count: { _all: true },
    }),
  ]);
  return res.json({
    range,
    from: from.toISOString(),
    deviceCount,
    entries: entries.map((row) => ({ kind: row.kind, count: row._count._all })),
  });
}));

const sessionReplayQuerySchema = z.object({
  limit: z.coerce.number().int().positive().max(500).default(100),
  offset: z.coerce.number().int().nonnegative().max(2_147_483_647).default(0),
}).strict();

router.get('/sessions/:sessionJti/replay', asyncHandler(async (req: Request, res: Response) => {
  const sessionJti = req.params.sessionJti as string;
  if (!/^[A-Za-z0-9_-]{8,128}$/.test(sessionJti)) return res.status(400).json({ error: 'Invalid session identifier' });
  const { limit, offset } = parseBody(sessionReplayQuerySchema, req.query);
  const database = getD1DatabaseBinding();
  const identity = await database.prepare(`
    SELECT tenant_id, device_id
    FROM telemetry_events
    WHERE session_jti = ?
    UNION ALL
    SELECT diagnostic.tenant_id, diagnostic.device_id
    FROM device_crash_entries AS crash
    JOIN device_diagnostics AS diagnostic ON diagnostic.id = crash.diagnostic_id
    WHERE crash.session_jti = ?
    LIMIT 1
  `).bind(sessionJti, sessionJti).first<{ tenant_id: string | null; device_id: string | null }>();
  const tenantId = identity?.tenant_id;
  if (!tenantId) return res.status(404).json({ error: 'Session replay is no longer available' });

  const replayResult = await database.prepare(`
    SELECT
      id,
      name,
      at,
      route,
      device_id,
      message,
      kind,
      action,
      diagnostic_id
    FROM (
      SELECT
        id,
        name,
        at,
        route,
        device_id,
        NULL AS message,
        NULL AS kind,
        NULL AS action,
        NULL AS diagnostic_id
      FROM telemetry_events
      WHERE session_jti = ? AND tenant_id = ?
      UNION ALL
      SELECT
        crash.id,
        'diagnostic_' || crash.kind AS name,
        crash.created_at AS at,
        crash.route,
        diagnostic.device_id,
        crash.message,
        crash.kind,
        crash.action,
        crash.diagnostic_id
      FROM device_crash_entries AS crash
      JOIN device_diagnostics AS diagnostic ON diagnostic.id = crash.diagnostic_id
      WHERE crash.session_jti = ? AND diagnostic.tenant_id = ?
    )
    ORDER BY at ASC, id ASC
    LIMIT ? OFFSET ?
  `).bind(sessionJti, tenantId, sessionJti, tenantId, limit + 1, offset).all<{
    id: string;
    name: string;
    at: string;
    route: string | null;
    device_id: string | null;
    message: string | null;
    kind: string | null;
    action: string | null;
    diagnostic_id: string | null;
  }>();
  const found = replayResult.results ?? [];
  const hasMore = found.length > limit;
  const page = hasMore ? found.slice(0, limit) : found;
  const tenant = await prisma.tenant.findUnique({ where: { id: tenantId }, select: { id: true, shopName: true } });
  const activity = page.map((event) => ({
    id: event.id,
    name: event.name,
    route: scrubDiagnostic(event.route),
    at: new Date(event.at),
    deviceId: publicDeviceIdentifier(event.device_id, tenantId),
    message: scrubDiagnostic(event.message),
    kind: event.kind,
    action: scrubDiagnostic(event.action),
    actorName: null,
    diagnosticId: event.diagnostic_id,
  }));
  await prisma.adminAuditLog.create({ data: { adminId: req.auth?.sub ?? 'unknown', action: 'view_session_replay', targetType: 'app_session_activity', targetId: sessionJti, tenantId } });
  return res.json({
    sessionId: sessionJti,
    tenant,
    deviceId: publicDeviceIdentifier(identity.device_id, tenantId),
    events: activity,
    nextOffset: hasMore ? offset + page.length : null,
  });
}));

// ---------------------------------------------------------------------------
// GET /api/admin/tenants — tenant counts, with optional bounded activity data
// ---------------------------------------------------------------------------

router.get(
  '/tenants',
  asyncHandler(async (req: Request, res: Response) => {
    const limitValue = req.query.limit;
    let limit = tenantDirectoryPageSize;
    if (limitValue !== undefined) {
      if (typeof limitValue !== 'string' || !/^\d+$/.test(limitValue) || Number(limitValue) < 1) {
        return res.status(400).json({ error: 'limit must be a positive integer' });
      }
      limit = Math.min(Number(limitValue), 100);
    }

    const statusValue = req.query.status ?? 'active';
    if (typeof statusValue !== 'string' || !['active', 'archived', 'all'].includes(statusValue)) {
      return res.status(400).json({ error: 'status must be active, archived, or all' });
    }

    const cursorValue = req.query.cursor;
    const cursor = cursorValue === undefined ? undefined : tenantIdentifier.safeParse(cursorValue);
    if (cursorValue !== undefined && (!cursor || !cursor.success)) {
      return res.status(400).json({ error: 'cursor must be a valid tenant identifier' });
    }

    const includeActivity = req.query.activity === '30d';
    const rows = await prisma.tenant.findMany({
      where: statusValue === 'active'
        ? { deletedAt: null }
        : statusValue === 'archived'
          ? { deletedAt: { not: null } }
          : {},
      ...(cursor ? { cursor: { id: cursor.data }, skip: 1 } : {}),
      take: limit + 1,
      select: {
        id: true,
        shopName: true,
        businessProfile: true,
        mpesaEnabled: true,
        etimsEnabled: true,
        createdAt: true,
        deletedAt: true,
        profiles: {
          where: { role: 'admin' },
          select: { name: true, email: true, photoUrl: true, user: { select: { id: true } } },
          orderBy: { createdAt: 'asc' },
        },
        _count: {
          select: {
            profiles: { where: { active: true, deletedAt: null } },
            sales: true,
          },
        },
      },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
    });
    const hasMore = rows.length > limit;
    const tenants = rows.slice(0, limit);
    const orphanedOwnerEmails = [...new Set(tenants.flatMap((tenant) =>
      tenant.profiles.flatMap((profile) =>
        !profile.user?.id && profile.email ? [profile.email] : [],
      ),
    ))];
    const verifiedOwners = orphanedOwnerEmails.length > 0
      ? await prisma.user.findMany({
          where: { email: { in: orphanedOwnerEmails }, emailVerifiedAt: { not: null } },
          select: { email: true },
        })
      : [];
    const verifiedOwnerEmails = new Set(verifiedOwners.map((user) => user.email));
    const activityRows = includeActivity && tenants.length > 0
      ? await prisma.sale.groupBy({
          by: ['tenantId'],
          where: {
            tenantId: { in: tenants.map((tenant) => tenant.id) },
            createdAt: { gte: new Date(Date.now() - 30 * 24 * 60 * 60 * 1000) },
          },
          _count: { _all: true },
          _max: { createdAt: true },
        })
      : [];
    const activityByTenant = new Map(activityRows.map((row) => [row.tenantId, {
      salesCount: row._count._all,
      lastSaleAt: row._max.createdAt?.toISOString() ?? null,
    }]));
    const responseTenants = tenants.map(({ profiles, ...tenant }) => ({
      ...tenant,
      ownerName: (profiles.find((profile) => profile.user?.id) ?? profiles[0])?.name ?? null,
      ownerProfilePhotoUrl: (profiles.find((profile) => profile.user?.id) ?? profiles[0])?.photoUrl ?? null,
      ownerAccountLinked: profiles.some((profile) => Boolean(profile.user?.id)),
      ownerAccountRestorable: profiles.some((profile) =>
        Boolean(profile.user?.id || (profile.email && verifiedOwnerEmails.has(profile.email))),
      ),
      ...(includeActivity
        ? { activity30d: activityByTenant.get(tenant.id) ?? { salesCount: 0, lastSaleAt: null } }
        : {}),
    }));
    return res.json({
      tenants: responseTenants,
      nextCursor: hasMore ? tenants[tenants.length - 1].id : null,
    });
  })
);

// Business details are operational tenant data, not commercial contributions.
// Access is covered by tenants:read and every tenant-specific view is audited.
router.get('/tenants/:tenantId/business-context', asyncHandler(async (req: Request, res: Response) => {
  const tenantId = tenantIdentifier.parse(req.params.tenantId);
  const tenant = await prisma.tenant.findUnique({
    where: { id: tenantId },
    select: {
      id: true,
      shopName: true,
      businessProfile: true,
      businessContext: true,
    },
  });
  if (!tenant) return res.status(404).json({ error: 'Shop not found' });
  await prisma.adminAuditLog.create({
    data: {
      adminId: req.auth?.sub ?? 'unknown',
      action: 'view_business_context',
      targetType: 'business_context',
      targetId: tenant.businessContext?.id ?? tenant.id,
      tenantId,
    },
  });
  return res.json({ tenant: { ...tenant, businessContext: tenant.businessContext ? { ...tenant.businessContext, appProfile: tenant.businessProfile } : null } });
}));

router.get(
  '/tax-entities',
  asyncHandler(async (_req: Request, res: Response) => {
    const entities = await prisma.taxEntity.findMany({
      include: {
        shops: { select: { tenantId: true, outletReference: true } },
      },
      orderBy: { displayLabel: 'asc' },
    });
    return res.json({
      entities: entities.map((entity) => ({
        id: entity.id,
        display_label: `Tax entity ${entity.id.slice(0, 8)}`,
        legal_form: entity.legalForm,
        status: entity.status,
        linked_shop_count: entity.shops.length,
      })),
    });
  }),
);

router.get(
  '/tax-compliance',
  asyncHandler(async (req: Request, res: Response) => {
    const query = z.object({
      taxEntityId: z.string().trim().min(1).max(80).optional(),
      status: z.enum(['prepared', 'submitted', 'accepted', 'rejected', 'settled']).optional(),
      vatCursor: z.string().trim().min(1).max(120).optional(),
      totCursor: z.string().trim().min(1).max(120).optional(),
      limit: z.coerce.number().int().positive().max(500).default(200),
    }).strict().parse(req.query);
    const whereEntity = query.taxEntityId ? { taxEntityId: query.taxEntityId } : {};
    const whereStatus = query.status ? { status: query.status } : {};
    const [vatReturns, totReturns] = await Promise.all([
      prisma.vatReturn.findMany({
        where: { ...whereEntity, ...whereStatus },
        include: {
          taxEntity: { select: { id: true, legalForm: true } },
          events: {
            orderBy: { createdAt: 'asc' },
            select: { id: true, fromStatus: true, toStatus: true, createdAt: true },
          },
        },
        orderBy: [{ periodStart: 'desc' }, { updatedAt: 'desc' }, { id: 'desc' }],
        ...(query.vatCursor ? { cursor: { id: query.vatCursor }, skip: 1 } : {}),
        take: query.limit + 1,
      }),
      prisma.totReturn.findMany({
        where: { ...whereEntity, ...whereStatus },
        include: {
          taxEntity: { select: { id: true, legalForm: true } },
          events: {
            orderBy: { createdAt: 'asc' },
            select: { id: true, fromStatus: true, toStatus: true, createdAt: true },
          },
        },
        orderBy: [{ periodStart: 'desc' }, { updatedAt: 'desc' }, { id: 'desc' }],
        ...(query.totCursor ? { cursor: { id: query.totCursor }, skip: 1 } : {}),
        take: query.limit + 1,
      }),
    ]);
    const vatPage = adminPage(vatReturns, query.limit);
    const totPage = adminPage(totReturns, query.limit);
    return res.json({
      vat_returns: vatPage.records.map((record) => ({
        id: record.id,
        tax_type: 'vat',
        tax_entity: { ...record.taxEntity, displayLabel: `Tax entity ${record.taxEntity.id.slice(0, 8)}` },
        period_start: record.periodStart,
        period_end: record.periodEnd,
        output_vat: Number(record.outputVat),
        eligible_input_vat: Number(record.eligibleInputVat),
        adjustments: Number(record.adjustments),
        net_payable: Number(record.netPayable),
        status: record.status,
        rejection_reason: redactPiiText(record.rejectionReason),
        status_events: record.events,
        updated_at: record.updatedAt,
      })),
      tot_returns: totPage.records.map((record) => ({
        id: record.id,
        tax_type: 'tot',
        tax_entity: { ...record.taxEntity, displayLabel: `Tax entity ${record.taxEntity.id.slice(0, 8)}` },
        period_start: record.periodStart,
        period_end: record.periodEnd,
        gross_sales: Number(record.grossSales),
        estimate: Number(record.estimate),
        rate_basis_points: record.rateBasisPoints,
        status: record.status,
        rejection_reason: redactPiiText(record.rejectionReason),
        status_events: record.events,
        updated_at: record.updatedAt,
      })),
      vatNextCursor: vatPage.nextCursor,
      totNextCursor: totPage.nextCursor,
    });
  }),
);

// ---------------------------------------------------------------------------
// Tax-rule registry — reviewed by a system tax owner before app use
// ---------------------------------------------------------------------------

const taxRuleListQuerySchema = z.object({
  status: z.enum(['draft', 'needs_review', 'approved', 'active', 'retired', 'conflicted']).optional(),
  taxEntityId: z.string().trim().min(1).max(80).optional(),
  cursor: z.string().trim().min(1).max(120).optional(),
  limit: z.coerce.number().int().positive().max(1000).default(200),
}).strict();

const taxRuleApprovalSchema = z.object({
  approvalNote: z.string().trim().max(1000).optional().nullable(),
}).strict();

const taxRuleView = (rule: any) => ({
  id: rule.id,
  tax_entity_id: rule.taxEntityId,
  tax_entity: rule.taxEntity
    ? { id: rule.taxEntity.id, display_label: `Tax entity ${rule.taxEntity.id.slice(0, 8)}`, legal_form: rule.taxEntity.legalForm }
    : null,
  tax_type: rule.taxType,
  scope: rule.scope,
  jurisdiction: rule.jurisdiction,
  rate_basis_points: rule.rateBasisPoints,
  version: rule.version,
  tax_base: rule.taxBase,
  filing_frequency: rule.filingFrequency,
  filing_due_day: rule.filingDueDay,
  threshold_minor: rule.thresholdMinor == null ? null : Number(rule.thresholdMinor),
  effective_from: rule.effectiveFrom,
  effective_to: rule.effectiveTo,
  source_url: rule.sourceUrl,
  source_reference: rule.sourceReference,
  reviewed_at: rule.reviewedAt,
  approved_by: rule.approvedBy,
  approval_note: redactPiiText(rule.approvalNote),
  status: rule.status,
  created_at: rule.createdAt,
  updated_at: rule.updatedAt,
});

router.get(
  '/tax-rules',
  asyncHandler(async (req: Request, res: Response) => {
    const { status, taxEntityId, limit, cursor } = parseBody(taxRuleListQuerySchema, req.query);
    const rows = await prisma.taxRule.findMany({
      where: { ...(status ? { status } : {}), ...(taxEntityId ? { taxEntityId } : {}) },
      include: { taxEntity: { select: { id: true, displayLabel: true, legalForm: true } } },
      orderBy: [{ effectiveFrom: 'desc' }, { createdAt: 'desc' }, { id: 'desc' }],
      ...(cursor ? { cursor: { id: cursor }, skip: 1 } : {}),
      take: limit + 1,
    });
    const page = adminPage(rows, limit);
    return res.json({ rules: page.records.map(taxRuleView), nextCursor: page.nextCursor });
  }),
);

router.post(
  '/tax-rules',
  asyncHandler(async (req: Request, res: Response) => {
    const input = parseBody(taxRuleSchema, req.body);
    const effectiveFrom = new Date(input.effectiveFrom);
    const effectiveTo = input.effectiveTo ? new Date(input.effectiveTo) : null;
    if (effectiveTo && effectiveTo <= effectiveFrom) {
      return res.status(400).json({ error: 'effectiveTo must be after effectiveFrom' });
    }
    const entity = await prisma.taxEntity.findUnique({ where: { id: input.taxEntityId }, select: { id: true } });
    if (!entity) return res.status(404).json({ error: 'Tax entity not found' });
    const rule = await prisma.taxRule.create({
      data: {
        taxEntityId: input.taxEntityId,
        taxType: input.taxType,
        scope: input.scope,
        jurisdiction: input.jurisdiction,
        rateBasisPoints: input.rateBasisPoints ?? null,
        taxBase: input.taxBase,
        filingFrequency: input.filingFrequency,
        filingDueDay: input.filingDueDay ?? null,
        thresholdMinor: input.thresholdMinor ?? null,
        effectiveFrom,
        effectiveTo,
        sourceUrl: input.sourceUrl,
        sourceReference: input.sourceReference ?? null,
        approvalNote: input.approvalNote ?? null,
        status: 'needs_review',
      },
      include: { taxEntity: { select: { id: true, displayLabel: true, legalForm: true } } },
    });
    await prisma.adminAuditLog.create({
      data: {
        adminId: req.auth?.sub ?? 'unknown',
        action: 'create_tax_rule',
        targetType: 'tax_rule',
        targetId: rule.id,
        tenantId: null,
      },
    });
    return res.status(201).json({ rule: taxRuleView(rule) });
  }),
);

router.post(
  '/tax-rules/:id/approve',
  asyncHandler(async (req: Request, res: Response) => {
    const input = parseBody(taxRuleApprovalSchema, req.body ?? {});
    const ruleId = Array.isArray(req.params.id) ? req.params.id[0] : req.params.id;
    const existing = await prisma.taxRule.findUnique({ where: { id: ruleId } });
    if (!existing) return res.status(404).json({ error: 'Tax rule not found' });
    if (existing.status === 'retired') return res.status(409).json({ error: 'Retired tax rules cannot be approved' });
    const activeRules = await prisma.taxRule.findMany({
      where: {
        taxEntityId: existing.taxEntityId,
        taxType: existing.taxType,
        scope: existing.scope,
        status: { in: ['approved', 'active'] },
        NOT: { id: existing.id },
      },
    });
    const overlaps = activeRules.some((rule) => {
      const leftEnd = existing.effectiveTo?.getTime() ?? Number.POSITIVE_INFINITY;
      const rightEnd = rule.effectiveTo?.getTime() ?? Number.POSITIVE_INFINITY;
      return existing.effectiveFrom.getTime() < rightEnd && rule.effectiveFrom.getTime() < leftEnd;
    });
    if (overlaps) return res.status(409).json({ error: 'An approved rule already covers part of this effective period' });
    const now = new Date();
    const db = getD1DatabaseBinding();
    const results = await db.batch([
      db.prepare(`
        UPDATE tax_rules
        SET status = ?, reviewed_at = ?, approved_by = ?, approval_note = ?
        WHERE id = ?
      `).bind(
        existing.effectiveFrom <= now ? 'active' : 'approved',
        now.toISOString(),
        req.auth?.sub ?? 'unknown',
        input.approvalNote ?? existing.approvalNote,
        existing.id,
      ),
      prepareAdminAudit({
        adminId: req.auth?.sub ?? 'unknown',
        action: 'approve_tax_rule',
        targetType: 'tax_rule',
        targetId: existing.id,
        onlyAfterSuccessfulWrite: true,
      }, db),
    ]);
    if ((results[0]?.meta.changes ?? 0) !== 1) throw new Error('Tax rule could not be approved');
    const rule = await prisma.taxRule.findUnique({
      where: { id: existing.id },
      include: { taxEntity: { select: { id: true, displayLabel: true, legalForm: true } } },
    });
    if (!rule) throw new Error('Approved tax rule could not be reloaded');
    return res.json({ rule: taxRuleView(rule) });
  }),
);

// ---------------------------------------------------------------------------
// GET /api/admin/support-tickets — support tickets across all tenants
// ---------------------------------------------------------------------------

const supportTicketListQuerySchema = z.object({
  status: z.enum(['open', 'in_progress', 'resolved']).optional().nullable(),
  tenantId: tenantIdentifier.optional().nullable(),
  cursor: z.string().trim().min(1).max(120).optional(),
  limit: z.coerce.number().int().positive().max(1000).default(100),
}).strict();

router.get(
  '/support-tickets',
  asyncHandler(async (req: Request, res: Response) => {
    const { status, tenantId, limit, cursor } = parseBody(supportTicketListQuerySchema, req.query);
    const where: Record<string, unknown> = {};
    if (status) where.status = status;
    if (tenantId) where.tenantId = tenantId;
    const rows = await prisma.supportTicket.findMany({
      where,
      select: {
        id: true,
        type: true,
        status: true,
        createdAt: true,
        tenantId: true,
        tenant: { select: { id: true, shopName: true } },
      },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      ...(cursor ? { cursor: { id: cursor }, skip: 1 } : {}),
      take: limit + 1,
    });
    const page = adminPage(rows, limit);
    return res.json({
      tickets: page.records.map((ticket) => ({
        ...ticket,
        title: 'Support request details withheld for privacy',
        description: null,
      })),
      nextCursor: page.nextCursor,
    });
  })
);

// ---------------------------------------------------------------------------
// GET /api/admin/audit — admin audit log
// POST /api/admin/audit — record an admin action
// ---------------------------------------------------------------------------

router.get(
  '/audit',
  asyncHandler(async (req: Request, res: Response) => {
    const { limit, cursor } = parseBody(adminCursorListQuerySchema, req.query);
    const rows = await prisma.adminAuditLog.findMany({
      orderBy: [{ at: 'desc' }, { id: 'desc' }],
      ...(cursor ? { cursor: { id: cursor }, skip: 1 } : {}),
      take: limit + 1,
    });
    const page = adminPage(rows, limit);
    return res.json({ logs: page.records, nextCursor: page.nextCursor });
  })
);

router.post(
  '/audit',
  asyncHandler(async (req: Request, res: Response) => {
    const { action, targetType, targetId, tenantId } = parseBody(adminAuditSchema, req.body);
    if (!req.auth?.sub) {
      return res.status(401).json({ error: 'Authenticated system admin required' });
    }
    const log = await prisma.adminAuditLog.create({
      data: { adminId: req.auth.sub, action, targetType, targetId, tenantId },
    });
    return res.status(201).json(log);
  })
);



// ---------------------------------------------------------------------------
// POST /api/admin/retention/run — purge aged telemetry events (data retention)
// ---------------------------------------------------------------------------

const retentionRunSchema = z.object({
  olderThanDays: z.coerce.number().int().positive().optional().nullable(),
  dryRun: z.coerce.number().int().nonnegative().optional().nullable(),
}).strict();

router.post(
  '/retention/run',
  asyncHandler(async (req: Request, res: Response) => {
    const { olderThanDays, dryRun } = parseBody(retentionRunSchema, req.body);
    if (!req.auth?.sub) {
      return res.status(401).json({ error: 'Authenticated system admin required' });
    }
    const { deletedTelemetryEvents } = await runRetention({
      olderThanDays: olderThanDays ?? undefined,
      dryRun: dryRun ?? undefined,
    });
    await prisma.adminAuditLog.create({
      data: { adminId: req.auth.sub, action: 'purge_telemetry', targetType: 'telemetry_event', tenantId: null },
    });
    log('info', 'admin.purge_telemetry', { adminId: req.auth.sub, deletedTelemetryEvents, olderThanDays, dryRun });
    return res.json({ deletedTelemetryEvents, olderThanDays, dryRun });
  })
);

// ---------------------------------------------------------------------------
// GET    /api/admin/diagnostics — list device diagnostics
// GET    /api/admin/diagnostics/:id — one device with its crash entries
// ---------------------------------------------------------------------------

const diagnosticListQuerySchema = z.object({
  tenantId: tenantIdentifier.optional().nullable(),
  platform: z.string().optional().nullable(),
  kind: z.enum(['crash', 'error', 'warning']).optional().nullable(),
  from: z.string().datetime().optional().nullable(),
  to: z.string().datetime().optional().nullable(),
  cursor: z.string().trim().min(1).max(120).optional(),
  limit: z.coerce.number().int().positive().max(500).default(100),
}).strict();

router.get(
  '/diagnostics',
  asyncHandler(async (req: Request, res: Response) => {
    const { tenantId, platform, kind, from, to, cursor, limit } = parseBody(diagnosticListQuerySchema, req.query);

    const where: Record<string, unknown> = {};
    if (tenantId) where.tenantId = tenantId;
    if (platform) where.platform = platform;
    if (from || to) {
      where.lastSeen = {};
      if (from) (where.lastSeen as Record<string, unknown>).gte = from;
      if (to) (where.lastSeen as Record<string, unknown>).lte = to;
    }

    const found = await prisma.deviceDiagnostic.findMany({
      where,
      include: {
        _count: { select: { crashes: true } },
        crashes: kind
          ? { where: { kind }, orderBy: { createdAt: 'desc' }, take: 5 }
          : { orderBy: { createdAt: 'desc' }, take: 5 },
        tenant: { select: { id: true, shopName: true } },
      },
      orderBy: [{ lastSeen: 'desc' }, { id: 'desc' }],
      ...(cursor ? { cursor: { id: cursor }, skip: 1 } : {}),
      take: limit + 1,
    });
    const hasMore = found.length > limit;
    const diagnostics = hasMore ? found.slice(0, limit) : found;

    return res.json({
      diagnostics: diagnostics.map((d) => ({
        id: d.id,
        deviceId: publicDeviceIdentifier(d.deviceId, d.tenantId),
        tenantId: d.tenantId,
        tenant: d.tenant,
        platform: d.platform,
        osVersion: d.osVersion,
        appVersion: d.appVersion,
        buildNumber: d.buildNumber,
        locale: d.locale,
        manufacturer: d.manufacturer,
        model: d.model,
        crashCount: d.crashCount,
        errorCount: d.errorCount,
        warningCount: d.warningCount,
        firstSeen: d.firstSeen,
        lastSeen: d.lastSeen,
        recentCrashes: d.crashes.map((c) => ({
          id: c.id,
          kind: c.kind,
          message: scrubDiagnostic(c.message) ?? 'Diagnostic event',
          route: scrubDiagnostic(c.route),
          actorName: null,
          action: scrubDiagnostic(c.action),
          createdAt: c.createdAt,
        })),
      })),
      nextCursor: hasMore ? diagnostics[diagnostics.length - 1]?.id ?? null : null,
    });
  })
);

router.get(
  '/diagnostics/:id',
  asyncHandler(async (req: Request, res: Response) => {
    const id = Array.isArray(req.params.id) ? req.params.id[0] : req.params.id;
    const diagnostic = await prisma.deviceDiagnostic.findUnique({
      where: { id },
      include: {
        crashes: { orderBy: { createdAt: 'desc' } },
        tenant: { select: { id: true, shopName: true } },
      },
    });
    if (!diagnostic) return res.status(404).json({ error: 'Device diagnostic not found' });
    await prisma.adminAuditLog.create({ data: { adminId: req.auth?.sub ?? 'unknown', action: 'view_device_diagnostic', targetType: 'device_diagnostic', targetId: diagnostic.id, tenantId: diagnostic.tenantId } });
    return res.json({
      id: diagnostic.id,
      deviceId: publicDeviceIdentifier(diagnostic.deviceId, diagnostic.tenantId),
      tenantId: diagnostic.tenantId,
      tenant: diagnostic.tenant,
      platform: diagnostic.platform,
      osVersion: diagnostic.osVersion,
      appVersion: diagnostic.appVersion,
      buildNumber: diagnostic.buildNumber,
      locale: diagnostic.locale,
      manufacturer: diagnostic.manufacturer,
      model: diagnostic.model,
      crashCount: diagnostic.crashCount,
      errorCount: diagnostic.errorCount,
      warningCount: diagnostic.warningCount,
      firstSeen: diagnostic.firstSeen,
      lastSeen: diagnostic.lastSeen,
      crashes: diagnostic.crashes.map((c) => ({
        id: c.id,
        kind: c.kind,
        message: scrubDiagnostic(c.message) ?? 'Diagnostic event',
        stack: scrubDiagnostic(c.stack),
        route: scrubDiagnostic(c.route),
        actorName: null,
        action: scrubDiagnostic(c.action),
        breadcrumbs: scrubDiagnostic(c.breadcrumbs) ?? '',
        createdAt: c.createdAt,
      })),
    });
  })
);


// Cross-shop aggregated product catalog (deduplicated by name + category).
// System admin only; tenant identifiers are stripped from the response to
// avoid leaking which shop stocks what.
router.get('/products', asyncHandler(async (_req: Request, res: Response) => {
  const rows = await prisma.product.findMany({
    where: { active: true },
    select: { name: true, category: true, sellPrice: true, stockQty: true, tenantId: true, itemKind: true, gpcMappingStatus: true, unitMappingStatus: true, gtin: true },
  });
  const identityCoverage = {
    activeProducts: rows.length,
    verifiedGtinProducts: 0,
    itemKinds: { good: 0, service: 0, fee: 0, unknown: 0 },
    gpcMapping: { mapped: 0, unmapped: 0, unknown: 0, notApplicable: 0, rejected: 0 },
    unitMapping: { mapped: 0, unmapped: 0, unknown: 0, notApplicable: 0, rejected: 0 },
  };
  for (const row of rows) {
    if (row.gtin) identityCoverage.verifiedGtinProducts++;
    const kind = row.itemKind as keyof typeof identityCoverage.itemKinds;
    if (kind in identityCoverage.itemKinds) identityCoverage.itemKinds[kind]++;
    const gpc = row.gpcMappingStatus === 'not_applicable' ? 'notApplicable' : row.gpcMappingStatus;
    if (gpc in identityCoverage.gpcMapping) identityCoverage.gpcMapping[gpc as keyof typeof identityCoverage.gpcMapping]++;
    const unit = row.unitMappingStatus === 'not_applicable' ? 'notApplicable' : row.unitMappingStatus;
    if (unit in identityCoverage.unitMapping) identityCoverage.unitMapping[unit as keyof typeof identityCoverage.unitMapping]++;
  }
  const map = new Map<string, { name: string; category: string; shops: Set<string>; minPrice: number; maxPrice: number; totalStock: number }>();
  for (const r of rows) {
    const key = `${r.name}::${r.category}`;
    const entry = map.get(key) ?? { name: r.name, category: r.category, shops: new Set(), minPrice: Number(r.sellPrice), maxPrice: Number(r.sellPrice), totalStock: 0 };
    entry.shops.add(r.tenantId);
    entry.minPrice = Math.min(entry.minPrice, Number(r.sellPrice));
    entry.maxPrice = Math.max(entry.maxPrice, Number(r.sellPrice));
    entry.totalStock += Number(r.stockQty);
    map.set(key, entry);
  }
  const products = [...map.values()].map((e) => ({
    key: `${e.name}::${e.category}`,
    name: e.name,
    category: e.category,
    shops: e.shops.size,
    minPrice: Math.round(e.minPrice * 100),
    maxPrice: Math.round(e.maxPrice * 100),
    totalStock: e.totalStock,
  }));
  return res.json({ products, total: products.length, identityCoverage });
}));

const inventoryRecordsQuerySchema = adminListQuerySchema.extend({
  variantsCursor: z.string().trim().min(1).max(120).optional(),
  adjustmentsCursor: z.string().trim().min(1).max(120).optional(),
}).strict();

router.get('/inventory-records', asyncHandler(async (req: Request, res: Response) => {
  const { from, to, tenantId, limit, variantsCursor, adjustmentsCursor } = parseBody(inventoryRecordsQuerySchema, req.query);
  const fromDate = from ? new Date(from) : undefined;
  const toDate = to ? new Date(to) : undefined;
  if (fromDate && toDate && fromDate > toDate) {
    return res.status(400).json({ error: 'Invalid report date range' });
  }
  const createdAt: { gte?: Date; lte?: Date } = {};
  if (fromDate) createdAt.gte = fromDate;
  if (toDate) createdAt.lte = toDate;
  const dateFilter = Object.keys(createdAt).length ? { createdAt } : {};
  const tenantFilter = tenantId ? { tenantId } : {};
  const [variants, adjustments] = await Promise.all([
    prisma.productVariant.findMany({
      where: { ...tenantFilter, ...dateFilter },
      orderBy: [{ updatedAt: 'desc' }, { id: 'desc' }],
      ...(variantsCursor ? { cursor: { id: variantsCursor }, skip: 1 } : {}),
      take: limit + 1,
      select: {
        id: true,
        tenantId: true,
        productId: true,
        name: true,
        sku: true,
        unit: true,
        sizeMl: true,
        sellPrice: true,
        costPrice: true,
        stockQty: true,
        reservedQty: true,
        reorderLevel: true,
        active: true,
        updatedAt: true,
        product: { select: { name: true, category: true } },
      },
    }),
    prisma.stockAdjustment.findMany({
      where: { ...tenantFilter, ...dateFilter },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      ...(adjustmentsCursor ? { cursor: { id: adjustmentsCursor }, skip: 1 } : {}),
      take: limit + 1,
      select: {
        id: true,
        tenantId: true,
        productId: true,
        delta: true,
        createdAt: true,
        product: { select: { name: true, category: true } },
      },
    }),
  ]);
  const variantPage = adminPage(variants, limit);
  const adjustmentPage = adminPage(adjustments, limit);
  return res.json({
    variants: variantPage.records.map((variant) => ({
      id: variant.id,
      tenantId: variant.tenantId,
      productId: variant.productId,
      productName: redactPiiText(variant.product.name) ?? 'Product',
      category: redactPiiText(variant.product.category) ?? 'Uncategorized',
      name: redactPiiText(variant.name) ?? 'Variant',
      sku: redactPiiText(variant.sku) ?? '',
      unit: variant.unit,
      sizeMl: variant.sizeMl,
      sellPrice: Number(variant.sellPrice),
      costPrice: Number(variant.costPrice),
      stockQty: Number(variant.stockQty),
      reservedQty: Number(variant.reservedQty),
      reorderLevel: variant.reorderLevel,
      active: variant.active,
      updatedAt: variant.updatedAt.toISOString(),
    })),
    adjustments: adjustmentPage.records.map((adjustment) => ({
      id: adjustment.id,
      tenantId: adjustment.tenantId,
      productId: adjustment.productId,
      productName: redactPiiText(adjustment.product.name) ?? 'Product',
      category: redactPiiText(adjustment.product.category) ?? 'Uncategorized',
      delta: Number(adjustment.delta),
      createdAt: adjustment.createdAt.toISOString(),
    })),
    nextCursors: {
      variants: variantPage.nextCursor,
      adjustments: adjustmentPage.nextCursor,
    },
  });
}));

const etimsRecordsQuerySchema = adminListQuerySchema.extend({
  devicesCursor: z.string().trim().min(1).max(120).optional(),
  receiptsCursor: z.string().trim().min(1).max(120).optional(),
  zReportsCursor: z.string().trim().min(1).max(120).optional(),
}).strict();

router.get('/etims-records', asyncHandler(async (req: Request, res: Response) => {
  const { from, to, tenantId, limit, devicesCursor, receiptsCursor, zReportsCursor } = parseBody(etimsRecordsQuerySchema, req.query);
  const fromDate = from ? new Date(from) : undefined;
  const toDate = to ? new Date(to) : undefined;
  if (fromDate && toDate && fromDate > toDate) {
    return res.status(400).json({ error: 'Invalid report date range' });
  }
  const dateRange: { gte?: Date; lte?: Date } = {};
  if (fromDate) dateRange.gte = fromDate;
  if (toDate) dateRange.lte = toDate;
  const tenantFilter = tenantId ? { tenantId } : {};
  const [devices, receipts, zReports] = await Promise.all([
    prisma.etimsDevice.findMany({
      where: {
        ...tenantFilter,
        ...(Object.keys(dateRange).length ? { registeredAt: dateRange } : {}),
      },
      orderBy: [{ registeredAt: 'desc' }, { id: 'desc' }],
      ...(devicesCursor ? { cursor: { id: devicesCursor }, skip: 1 } : {}),
      take: limit + 1,
      select: {
        id: true,
        tenantId: true,
        status: true,
        registeredAt: true,
        initialisedAt: true,
      },
    }),
    prisma.etimsReceipt.findMany({
      where: {
        ...tenantFilter,
        ...(Object.keys(dateRange).length ? { createdAt: dateRange } : {}),
      },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      ...(receiptsCursor ? { cursor: { id: receiptsCursor }, skip: 1 } : {}),
      take: limit + 1,
      select: {
        id: true,
        tenantId: true,
        status: true,
        documentType: true,
        total: true,
        vatTotal: true,
        itemCount: true,
        createdAt: true,
        issuedAt: true,
      },
    }),
    prisma.etimsZReport.findMany({
      where: {
        ...tenantFilter,
        ...(Object.keys(dateRange).length ? { createdAt: dateRange } : {}),
      },
      orderBy: [{ businessDate: 'desc' }, { id: 'desc' }],
      ...(zReportsCursor ? { cursor: { id: zReportsCursor }, skip: 1 } : {}),
      take: limit + 1,
      select: {
        id: true,
        tenantId: true,
        zNumber: true,
        businessDate: true,
        invoiceCount: true,
        total: true,
        vatTotal: true,
        pendingCount: true,
        rejectedCount: true,
        status: true,
        createdAt: true,
      },
    }),
  ]);
  const devicePage = adminPage(devices, limit);
  const receiptPage = adminPage(receipts, limit);
  const zReportPage = adminPage(zReports, limit);
  return res.json({
    devices: devicePage.records.map((device) => ({
      id: device.id,
      tenantId: device.tenantId,
      status: device.status,
      registeredAt: device.registeredAt.toISOString(),
      initialisedAt: device.initialisedAt?.toISOString() ?? null,
    })),
    receipts: receiptPage.records.map((receipt) => ({
      id: receipt.id,
      tenantId: receipt.tenantId,
      status: receipt.status,
      documentType: receipt.documentType,
      total: receipt.total,
      vatTotal: receipt.vatTotal,
      itemCount: receipt.itemCount,
      createdAt: receipt.createdAt.toISOString(),
      issuedAt: receipt.issuedAt?.toISOString() ?? null,
    })),
    zReports: zReportPage.records.map((report) => ({
      id: report.id,
      tenantId: report.tenantId,
      zNumber: report.zNumber,
      businessDate: report.businessDate.toISOString(),
      invoiceCount: report.invoiceCount,
      total: report.total,
      vatTotal: report.vatTotal,
      pendingCount: report.pendingCount,
      rejectedCount: report.rejectedCount,
      status: report.status,
      createdAt: report.createdAt.toISOString(),
    })),
    nextCursors: {
      devices: devicePage.nextCursor,
      receipts: receiptPage.nextCursor,
      zReports: zReportPage.nextCursor,
    },
  });
}));

const securityRecordsQuerySchema = adminListQuerySchema.extend({
  authEventsCursor: z.string().trim().min(1).max(120).optional(),
  deviceAuthorizationsCursor: z.string().trim().min(1).max(120).optional(),
}).strict();

router.get('/security-records', asyncHandler(async (req: Request, res: Response) => {
  const { from, to, tenantId, limit, authEventsCursor, deviceAuthorizationsCursor } = parseBody(securityRecordsQuerySchema, req.query);
  const fromDate = from ? new Date(from) : undefined;
  const toDate = to ? new Date(to) : undefined;
  if (fromDate && toDate && fromDate > toDate) {
    return res.status(400).json({ error: 'Invalid report date range' });
  }
  const createdAt: { gte?: Date; lte?: Date } = {};
  if (fromDate) createdAt.gte = fromDate;
  if (toDate) createdAt.lte = toDate;
  const dateFilter = Object.keys(createdAt).length ? { createdAt } : {};
  const tenantFilter = tenantId ? { tenantId } : {};
  const [authEvents, deviceAuthorizations] = await Promise.all([
    prisma.authAuditEvent.findMany({
      where: { ...tenantFilter, ...dateFilter },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      ...(authEventsCursor ? { cursor: { id: authEventsCursor }, skip: 1 } : {}),
      take: limit + 1,
      select: {
        id: true,
        tenantId: true,
        eventType: true,
        outcome: true,
        metadata: true,
        createdAt: true,
      },
    }),
    prisma.deviceAuthorization.findMany({
      where: {
        ...tenantFilter,
        ...(Object.keys(createdAt).length ? { updatedAt: createdAt } : {}),
      },
      orderBy: [{ updatedAt: 'desc' }, { id: 'desc' }],
      ...(deviceAuthorizationsCursor ? { cursor: { id: deviceAuthorizationsCursor }, skip: 1 } : {}),
      take: limit + 1,
      select: {
        id: true,
        tenantId: true,
        status: true,
        enrolledAt: true,
        lastSeenAt: true,
        revokedAt: true,
        offlineLeaseExpiresAt: true,
        credentialVersion: true,
      },
    }),
  ]);
  const authEventPage = adminPage(authEvents, limit);
  const deviceAuthorizationPage = adminPage(deviceAuthorizations, limit);
  return res.json({
    authEvents: authEventPage.records.map((event) => ({
      id: event.id,
      tenantId: event.tenantId,
      eventType: event.eventType,
      outcome: event.outcome,
      createdAt: event.createdAt.toISOString(),
      source: event.metadata && typeof event.metadata === 'object' &&
          !Array.isArray(event.metadata) && event.metadata.source === 'client_reported'
        ? 'client_reported'
        : 'server',
      reportedAt: event.metadata && typeof event.metadata === 'object' &&
          !Array.isArray(event.metadata) &&
          typeof event.metadata.reportedAt === 'string' &&
          !Number.isNaN(Date.parse(event.metadata.reportedAt))
        ? event.metadata.reportedAt
        : null,
    })),
    deviceAuthorizations: deviceAuthorizationPage.records.map((device) => ({
      id: device.id,
      tenantId: device.tenantId,
      status: device.status,
      enrolledAt: device.enrolledAt.toISOString(),
      lastSeenAt: device.lastSeenAt?.toISOString() ?? null,
      revokedAt: device.revokedAt?.toISOString() ?? null,
      offlineLeaseExpiresAt: device.offlineLeaseExpiresAt?.toISOString() ?? null,
      credentialVersion: device.credentialVersion,
    })),
    nextCursors: {
      authEvents: authEventPage.nextCursor,
      deviceAuthorizations: deviceAuthorizationPage.nextCursor,
    },
  });
}));

const privacyRecordsQuerySchema = adminListQuerySchema.extend({
  backupsCursor: z.string().trim().min(1).max(120).optional(),
  receiptLinksCursor: z.string().trim().min(1).max(120).optional(),
  deletionsCursor: z.string().trim().min(1).max(120).optional(),
}).strict();

router.get('/privacy-records', asyncHandler(async (req: Request, res: Response) => {
  const { from, to, tenantId, limit, backupsCursor, receiptLinksCursor, deletionsCursor } = parseBody(privacyRecordsQuerySchema, req.query);
  const fromDate = from ? new Date(from) : undefined;
  const toDate = to ? new Date(to) : undefined;
  if (fromDate && toDate && fromDate > toDate) {
    return res.status(400).json({ error: 'Invalid report date range' });
  }
  const createdAt: { gte?: Date; lte?: Date } = {};
  if (fromDate) createdAt.gte = fromDate;
  if (toDate) createdAt.lte = toDate;
  const dateFilter = Object.keys(createdAt).length ? { createdAt } : {};
  const tenantFilter = tenantId ? { tenantId } : {};
  const [backups, receiptLinks, deletions] = await Promise.all([
    prisma.cloudBackup.findMany({
      where: { ...tenantFilter, ...dateFilter },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      ...(backupsCursor ? { cursor: { id: backupsCursor }, skip: 1 } : {}),
      take: limit + 1,
      select: {
        id: true,
        tenantId: true,
        kind: true,
        storageKey: true,
        createdAt: true,
      },
    }),
    prisma.receiptLink.findMany({
      where: { ...tenantFilter, ...dateFilter },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      ...(receiptLinksCursor ? { cursor: { id: receiptLinksCursor }, skip: 1 } : {}),
      take: limit + 1,
      select: {
        id: true,
        tenantId: true,
        createdAt: true,
        expiresAt: true,
        revokedAt: true,
      },
    }),
    prisma.deletionLedger.findMany({
      where: {
        ...tenantFilter,
        ...(Object.keys(createdAt).length ? { completedAt: createdAt } : {}),
      },
      orderBy: [{ completedAt: 'desc' }, { id: 'desc' }],
      ...(deletionsCursor ? { cursor: { id: deletionsCursor }, skip: 1 } : {}),
      take: limit + 1,
      select: {
        id: true,
        tenantId: true,
        subjectType: true,
        completedAt: true,
      },
    }),
  ]);
  const backupPage = adminPage(backups, limit);
  const receiptLinkPage = adminPage(receiptLinks, limit);
  const deletionPage = adminPage(deletions, limit);
  const now = Date.now();
  return res.json({
    backups: backupPage.records.map((backup) => ({
      id: backup.id,
      tenantId: backup.tenantId,
      kind: backup.kind,
      storageMode: backup.storageKey ? 'r2' : 'inline_encrypted',
      createdAt: backup.createdAt.toISOString(),
    })),
    receiptLinks: receiptLinkPage.records.map((link) => ({
      id: link.id,
      tenantId: link.tenantId,
      status: link.revokedAt ? 'revoked' : link.expiresAt.getTime() <= now ? 'expired' : 'active',
      createdAt: link.createdAt.toISOString(),
      expiresAt: link.expiresAt.toISOString(),
      revokedAt: link.revokedAt?.toISOString() ?? null,
    })),
    deletions: deletionPage.records.map((deletion) => ({
      id: deletion.id,
      tenantId: deletion.tenantId,
      subjectType: deletion.subjectType,
      completedAt: deletion.completedAt.toISOString(),
    })),
    nextCursors: {
      backups: backupPage.nextCursor,
      receiptLinks: receiptLinkPage.nextCursor,
      deletions: deletionPage.nextCursor,
    },
  });
}));

const saleRecordsQuerySchema = adminListQuerySchema.extend({
  itemsCursor: z.string().trim().min(1).max(120).optional(),
  paymentsCursor: z.string().trim().min(1).max(120).optional(),
  evidenceCursor: z.string().trim().min(1).max(120).optional(),
}).strict();

router.get('/sale-records', asyncHandler(async (req: Request, res: Response) => {
  const { from, to, tenantId, limit, itemsCursor, paymentsCursor, evidenceCursor } = parseBody(saleRecordsQuerySchema, req.query);
  const fromDate = from ? new Date(from) : new Date(Date.now() - 30 * 24 * 60 * 60 * 1000);
  const toDate = to ? new Date(to) : new Date();
  if (!Number.isFinite(fromDate.getTime()) || !Number.isFinite(toDate.getTime()) || fromDate > toDate) {
    return res.status(400).json({ error: 'Invalid report date range' });
  }
  const createdAt = { gte: fromDate, lte: toDate };
  const dateFilter = Object.keys(createdAt).length ? { createdAt } : {};
  const tenantFilter = tenantId ? { tenantId } : {};
  const saleDateFilter = Object.keys(createdAt).length ? { sale: { is: { createdAt } } } : {};
  const [items, payments, evidence] = await Promise.all([
    prisma.saleItem.findMany({
      where: { ...tenantFilter, ...saleDateFilter },
      orderBy: [{ sale: { createdAt: 'desc' } }, { id: 'desc' }],
      ...(itemsCursor ? { cursor: { id: itemsCursor }, skip: 1 } : {}),
      take: limit + 1,
      select: {
        id: true,
        tenantId: true,
        saleId: true,
        productName: true,
        qty: true,
        unitPrice: true,
        unitCost: true,
        taxableAmount: true,
        vatAmount: true,
        taxClass: true,
        vatRateBps: true,
        portion: true,
        portionMl: true,
      },
    }),
    prisma.salePayment.findMany({
      where: { ...tenantFilter, ...dateFilter },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      ...(paymentsCursor ? { cursor: { id: paymentsCursor }, skip: 1 } : {}),
      take: limit + 1,
      select: {
        id: true,
        tenantId: true,
        saleId: true,
        method: true,
        amount: true,
        tendered: true,
        change: true,
        status: true,
        createdAt: true,
      },
    }),
    prisma.saleEvidence.findMany({
      where: { ...tenantFilter, ...dateFilter },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      ...(evidenceCursor ? { cursor: { id: evidenceCursor }, skip: 1 } : {}),
      take: limit + 1,
      select: {
        id: true,
        tenantId: true,
        saleId: true,
        mimeType: true,
        byteSize: true,
        createdAt: true,
      },
    }),
  ]);
  const itemPage = adminPage(items, limit);
  const paymentPage = adminPage(payments, limit);
  const evidencePage = adminPage(evidence, limit);
  return res.json({
    items: itemPage.records.map((item) => ({
      id: item.id,
      tenantId: item.tenantId,
      saleId: item.saleId,
      productName: redactPiiText(item.productName) ?? 'Product',
      quantity: Number(item.qty),
      unitPrice: Number(item.unitPrice),
      unitCost: Number(item.unitCost),
      taxableAmount: item.taxableAmount == null ? null : Number(item.taxableAmount),
      vatAmount: item.vatAmount == null ? null : Number(item.vatAmount),
      taxClass: redactPiiText(item.taxClass),
      vatRateBps: item.vatRateBps,
      portion: redactPiiText(item.portion) ?? 'full',
      portionMl: item.portionMl,
    })),
    payments: paymentPage.records.map((payment) => ({
      id: payment.id,
      tenantId: payment.tenantId,
      saleId: payment.saleId,
      method: payment.method,
      amount: Number(payment.amount),
      tendered: payment.tendered == null ? null : Number(payment.tendered),
      change: payment.change == null ? null : Number(payment.change),
      status: payment.status,
      createdAt: payment.createdAt.toISOString(),
    })),
    evidence: evidencePage.records.map((record) => ({
      id: record.id,
      tenantId: record.tenantId,
      saleId: record.saleId,
      mimeType: record.mimeType,
      byteSize: record.byteSize,
      createdAt: record.createdAt.toISOString(),
    })),
    nextCursors: {
      items: itemPage.nextCursor,
      payments: paymentPage.nextCursor,
      evidence: evidencePage.nextCursor,
    },
  });
}));


// Aggregated expenses across all tenants (from synced operational records).
const financialRecordQuerySchema = adminListQuerySchema.extend({
  cursor: z.string().trim().min(1).max(120).optional(),
}).strict();

router.get('/cost-pools', asyncHandler(async (req: Request, res: Response) => {
  const { from, to, tenantId, limit, cursor } = parseBody(financialRecordQuerySchema, req.query);
  const fromDate = from ? new Date(from) : undefined;
  const toDate = to ? new Date(to) : undefined;
  if (fromDate && toDate && fromDate > toDate) {
    return res.status(400).json({ error: 'Invalid report date range' });
  }
  const createdAt: { gte?: Date; lte?: Date } = {};
  if (fromDate) createdAt.gte = fromDate;
  if (toDate) createdAt.lte = toDate;
  const costPools = await prisma.costPool.findMany({
    where: {
      ...(tenantId ? { tenantId } : {}),
      ...(Object.keys(createdAt).length ? { createdAt } : {}),
    },
    orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
    ...(cursor ? { cursor: { id: cursor }, skip: 1 } : {}),
    take: limit + 1,
    select: {
      id: true,
      tenantId: true,
      poolType: true,
      investedMinor: true,
      recoveredMinor: true,
      profitMinor: true,
      writtenOffMinor: true,
      remainingQuantityMicrounits: true,
      status: true,
      createdAt: true,
      updatedAt: true,
    },
  });
  const page = adminPage(costPools, limit);
  return res.json({
    costPools: page.records.map((pool) => ({
      id: pool.id,
      tenantId: pool.tenantId,
      poolType: pool.poolType,
      investedMinor: pool.investedMinor,
      recoveredMinor: pool.recoveredMinor,
      profitMinor: pool.profitMinor,
      writtenOffMinor: pool.writtenOffMinor,
      remainingQuantityMicrounits: pool.remainingQuantityMicrounits,
      status: pool.status,
      createdAt: pool.createdAt.toISOString(),
      updatedAt: pool.updatedAt.toISOString(),
    })),
    nextCursor: page.nextCursor,
  });
}));

router.get('/owner-transactions', asyncHandler(async (req: Request, res: Response) => {
  const { from, to, tenantId, limit, cursor } = parseBody(financialRecordQuerySchema, req.query);
  const fromDate = from ? new Date(from) : undefined;
  const toDate = to ? new Date(to) : undefined;
  if (fromDate && toDate && fromDate > toDate) {
    return res.status(400).json({ error: 'Invalid report date range' });
  }
  const createdAt: { gte?: Date; lte?: Date } = {};
  if (fromDate) createdAt.gte = fromDate;
  if (toDate) createdAt.lte = toDate;
  const ownerTransactions = await prisma.ownerTransaction.findMany({
    where: {
      ...(tenantId ? { tenantId } : {}),
      ...(Object.keys(createdAt).length ? { createdAt } : {}),
    },
    orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
    ...(cursor ? { cursor: { id: cursor }, skip: 1 } : {}),
    take: limit + 1,
    select: {
      id: true,
      tenantId: true,
      transactionType: true,
      amountMinor: true,
      shiftId: true,
      createdAt: true,
    },
  });
  const page = adminPage(ownerTransactions, limit);
  return res.json({
    ownerTransactions: page.records.map((transaction) => ({
      id: transaction.id,
      tenantId: transaction.tenantId,
      transactionType: transaction.transactionType,
      amountMinor: transaction.amountMinor,
      shiftId: transaction.shiftId,
      createdAt: transaction.createdAt.toISOString(),
    })),
    nextCursor: page.nextCursor,
  });
}));

const paymentRecordsQuerySchema = adminListQuerySchema.extend({
  paymentCursor: z.string().trim().min(1).max(120).optional(),
  incomingCursor: z.string().trim().min(1).max(120).optional(),
}).strict();

router.get('/payment-records', asyncHandler(async (req: Request, res: Response) => {
  const { from, to, tenantId, limit, paymentCursor, incomingCursor } = parseBody(paymentRecordsQuerySchema, req.query);
  const fromDate = from ? new Date(from) : undefined;
  const toDate = to ? new Date(to) : undefined;
  if (fromDate && toDate && fromDate > toDate) {
    return res.status(400).json({ error: 'Invalid report date range' });
  }
  const dateRange: { gte?: Date; lte?: Date } = {};
  if (fromDate) dateRange.gte = fromDate;
  if (toDate) dateRange.lte = toDate;
  const paymentWhere = {
    ...(tenantId ? { tenantId } : {}),
    ...(Object.keys(dateRange).length ? { createdAt: dateRange } : {}),
  };
  const incomingWhere = {
    ...(tenantId ? { tenantId } : {}),
    ...(Object.keys(dateRange).length ? { receivedAt: dateRange } : {}),
  };
  const [paymentRows, incomingRows] = await Promise.all([
    prisma.payment.findMany({
      where: paymentWhere,
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      ...(paymentCursor ? { cursor: { id: paymentCursor }, skip: 1 } : {}),
      take: limit + 1,
      select: {
        id: true,
        tenantId: true,
        amount: true,
        status: true,
        paymentMode: true,
        createdAt: true,
      },
    }),
    prisma.mpesaIncoming.findMany({
      where: incomingWhere,
      orderBy: [{ receivedAt: 'desc' }, { id: 'desc' }],
      ...(incomingCursor ? { cursor: { id: incomingCursor }, skip: 1 } : {}),
      take: limit + 1,
      select: {
        id: true,
        tenantId: true,
        amount: true,
        status: true,
        receivedAt: true,
      },
    }),
  ]);
  const paymentPage = adminPage(paymentRows, limit);
  const incomingPage = adminPage(incomingRows, limit);
  return res.json({
    paymentIntents: paymentPage.records.map((payment) => ({
      id: payment.id,
      tenantId: payment.tenantId,
      amountMinor: Math.round(Number(payment.amount) * 100),
      status: payment.status,
      paymentMode: payment.paymentMode,
      createdAt: payment.createdAt.toISOString(),
    })),
    incomingCollections: incomingPage.records.map((incoming) => ({
      id: incoming.id,
      tenantId: incoming.tenantId,
      amountMinor: Math.round(Number(incoming.amount) * 100),
      status: incoming.status,
      receivedAt: incoming.receivedAt.toISOString(),
    })),
    nextCursors: {
      paymentIntents: paymentPage.nextCursor,
      incomingCollections: incomingPage.nextCursor,
    },
  });
}));

router.get('/credit-exposure', asyncHandler(async (_req: Request, res: Response) => {
  const rows = await prisma.customer.groupBy({
    by: ['tenantId'],
    _count: { _all: true },
    _sum: { balanceMinor: true },
  });
  return res.json({
    shops: rows.map((row) => ({
      tenantId: row.tenantId,
      customerAccounts: row._count._all,
      netCreditBalanceMinor: row._sum.balanceMinor ?? 0,
    })),
  });
}));

const saleConflictsQuerySchema = adminListQuerySchema.extend({
  cursor: z.string().trim().min(1).max(120).optional(),
}).strict();

router.get('/sale-conflicts', asyncHandler(async (req: Request, res: Response) => {
  const { from, to, tenantId, limit, cursor } = parseBody(saleConflictsQuerySchema, req.query);
  const fromDate = from ? new Date(from) : undefined;
  const toDate = to ? new Date(to) : undefined;
  if (fromDate && toDate && fromDate > toDate) {
    return res.status(400).json({ error: 'Invalid report date range' });
  }
  const createdAt: { gte?: Date; lte?: Date } = {};
  if (fromDate) createdAt.gte = fromDate;
  if (toDate) createdAt.lte = toDate;
  const conflicts = await prisma.saleSyncConflict.findMany({
    where: {
      ...(tenantId ? { tenantId } : {}),
      ...(Object.keys(createdAt).length ? { createdAt } : {}),
    },
    orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
    ...(cursor ? { cursor: { id: cursor }, skip: 1 } : {}),
    take: limit + 1,
    select: {
      id: true,
      tenantId: true,
      reason: true,
      status: true,
      createdAt: true,
      resolvedAt: true,
    },
  });
  const page = adminPage(conflicts, limit);
  return res.json({
    conflicts: page.records.map((conflict) => ({
      id: conflict.id,
      tenantId: conflict.tenantId,
      reason: redactPiiText(conflict.reason) ?? 'Conflict details withheld',
      status: conflict.status,
      createdAt: conflict.createdAt.toISOString(),
      resolvedAt: conflict.resolvedAt?.toISOString() ?? null,
    })),
    nextCursor: page.nextCursor,
  });
}));

router.get('/expenses', asyncHandler(async (req: Request, res: Response) => {
  const { limit, cursor } = parseBody(financialRecordQuerySchema, req.query);
  const rows = await prisma.syncRecord.findMany({
    where: { kind: 'expenses' },
    orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
    ...(cursor ? { cursor: { id: cursor }, skip: 1 } : {}),
    take: limit + 1,
    select: {
      id: true,
      tenantId: true,
      deviceId: true,
      payload: true,
      createdAt: true,
      tenant: { select: { id: true, shopName: true } },
    },
  });
  const page = adminPage(rows, limit);
  const items = page.records.map((r) => {
    const p = (r.payload ?? {}) as Record<string, unknown>;
    return {
      id: r.id,
      tenantId: r.tenantId,
      tenant: r.tenant,
      source: r.deviceId === 'admin' ? 'platform' : 'shop',
      category: redactPiiText((p['category'] as string) ?? (p['categoryId'] as string)) ?? 'General',
      description: redactPiiText((p['description'] as string) ?? (p['note'] as string)) ?? 'Expense',
      amount: Number(p['amount'] ?? p['amountMinor'] ?? 0),
      date: r.createdAt.toISOString(),
    };
  });
  return res.json({ items, nextCursor: page.nextCursor });
}));

// Create a manual expense entry (app/infra costs) recorded by a system admin.
router.post('/expenses', asyncHandler(async (req: Request, res: Response) => {
  const input = (req.body ?? {}) as { category?: string; description?: string; amount?: number };
  const tenantId = (req as any).user?.tenantId ?? (process.env.SYSTEM_ADMIN_DEFAULT_TENANT ?? '');
  // Admin-entered expenses are stored under a synthetic tenant-less record by
  // using the first available tenant; if none, skip persistence but still audit.
  const tenant = tenantId
    ? await prisma.tenant.findUnique({ where: { id: tenantId } })
    : await prisma.tenant.findFirst();
  if (!tenant) {
    await prisma.adminAuditLog.create({ data: { adminId: (req as any).auth?.sub ?? 'unknown', action: 'add_expense', targetType: 'expense', targetId: null, tenantId: null } });
    return res.status(201).json({ ok: true });
  }
  const record = await prisma.syncRecord.create({
    data: {
      tenantId: tenant.id,
      kind: 'expenses',
      deviceId: 'admin',
      localId: Date.now(),
      createdAt: new Date(),
      payload: {
        category: redactPiiText(input.category) ?? 'General',
        description: redactPiiText(input.description) ?? 'Expense',
        amount: input.amount ?? 0,
      },
    },
  });
  await prisma.adminAuditLog.create({ data: { adminId: (req as any).auth?.sub ?? 'unknown', action: 'add_expense', targetType: 'expense', targetId: record.id, tenantId: tenant.id } });
  return res.status(201).json({ ok: true, id: record.id });
}));

export default router;
