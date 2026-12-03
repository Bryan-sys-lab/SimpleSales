import crypto from 'node:crypto';
import { Router } from 'express';
import { z } from 'zod';
import { Prisma } from '../generated/prisma/client';
import { asyncHandler, HttpError, requireUser } from '../lib/http';
import { parseBody } from '../lib/validation';
import { prisma } from '../lib/prisma';

const router = Router();
export const MERCHANT_DATA_SHARING_ENABLED = process.env.MERCHANT_DATA_SHARING_ENABLED === 'true';

export const MERCHANT_SHARE_NOTICE_VERSION = 'merchant-evidence-share-v1';
export const MERCHANT_SHARE_NOTICE =
  'You choose a specific contracted institution, purpose, data scopes, reporting period, and expiry. '
  + 'The recipient can read a minimized business evidence pack for this shop only. It may contain '
  + 'owner-confirmed business classification and period totals from records synced to SimpleSales. '
  + 'It does not include customer, staff, supplier, receipt, phone, or free-text details and does not '
  + 'create a credit score or lending or insurance decision. Synced records may be incomplete; source '
  + 'coverage is shown. You may revoke access before expiry. The institution must use the data only '
  + 'for the selected purpose.';

const purposes = ['lending', 'insurance'] as const;
const scopes = [
  'business_profile',
  'financial_activity',
  'financing_history',
  'liabilities_summary',
  'operational_readiness',
] as const;

const grantSchema = z.object({
  requestId: z.string().uuid(),
  partnerId: z.string().trim().min(1).max(120),
  purpose: z.enum(purposes),
  scopes: z.array(z.enum(scopes)).min(1).max(scopes.length)
    .refine((value) => new Set(value).size === value.length),
  periodStart: z.string().datetime({ offset: true }),
  periodEnd: z.string().datetime({ offset: true }),
  expiresAt: z.string().datetime({ offset: true }),
  noticeVersion: z.literal(MERCHANT_SHARE_NOTICE_VERSION),
  noticeDigest: z.string().regex(/^sha256:[a-f0-9]{64}$/),
  confirmConsent: z.literal(true),
}).strict();

function canonicalJson(value: unknown): string {
  if (Array.isArray(value)) return `[${value.map(canonicalJson).join(',')}]`;
  if (value !== null && typeof value === 'object') {
    const record = value as Record<string, unknown>;
    return `{${Object.keys(record).sort().map((key) => `${JSON.stringify(key)}:${canonicalJson(record[key])}`).join(',')}}`;
  }
  return JSON.stringify(value);
}

function safeScopes(value: unknown): string[] {
  return Array.isArray(value)
    ? value.filter((scope): scope is string => typeof scope === 'string' && scopes.includes(scope as typeof scopes[number]))
    : [];
}

function safePurposes(value: unknown): string[] {
  return Array.isArray(value)
    ? value.filter((purpose): purpose is string => typeof purpose === 'string' && purposes.includes(purpose as typeof purposes[number]))
    : [];
}

function assertGrantWindow(input: z.infer<typeof grantSchema>): {
  periodStart: Date;
  periodEnd: Date;
  expiresAt: Date;
} {
  const periodStart = new Date(input.periodStart);
  const periodEnd = new Date(input.periodEnd);
  const expiresAt = new Date(input.expiresAt);
  const now = Date.now();
  const maxPeriodMs = 366 * 24 * 60 * 60 * 1000;
  const maxGrantMs = 90 * 24 * 60 * 60 * 1000;
  if (
    periodStart >= periodEnd ||
    periodEnd.getTime() > now ||
    periodEnd.getTime() - periodStart.getTime() > maxPeriodMs ||
    expiresAt.getTime() <= now ||
    expiresAt.getTime() - now > maxGrantMs
  ) {
    throw new HttpError(400, 'Choose a completed period of at most 366 days and an expiry within 90 days.');
  }
  return { periodStart, periodEnd, expiresAt };
}

async function buildEvidencePack(input: {
  grantId: string;
  partnerName: string;
  purpose: string;
  tenantId: string;
  scopes: string[];
  periodStart: Date;
  periodEnd: Date;
}) {
  const start = input.periodStart.toISOString();
  const end = input.periodEnd.toISOString();
  const evidenceWhere = {
    tenantId: input.tenantId,
    occurredAtUtc: { gte: start, lt: end },
  };
  const pack: Record<string, Prisma.InputJsonValue> = {
    schemaVersion: 'business-evidence-pack-v1',
    grantId: input.grantId,
    recipient: input.partnerName,
    purpose: input.purpose,
    reportingPeriod: { fromUtc: start, toUtc: end },
    currency: 'KES',
    generatedAtUtc: new Date().toISOString(),
    limitations: [
      'This pack is not an independent audit, credit score, lending decision, insurance decision, or guarantee.',
      'Coverage reflects records received by the backend only; missing offline or historical records cannot be ruled out.',
      'Loan activity reports flows in the selected period and does not claim an outstanding loan balance.',
      'Insurance policies and claims are not represented in this pack.',
    ],
  };

  if (input.scopes.includes('business_profile')) {
    const tenant = await prisma.tenant.findUnique({
      where: { id: input.tenantId },
      select: {
        businessProfile: true,
        businessContext: {
          select: {
            primaryActivityCode: true,
            primaryActivityStatus: true,
            activityScheme: true,
            activityVersion: true,
            secondaryActivityCodes: true,
            operatorRoles: true,
            salesChannels: true,
            countyCode: true,
            settlementContext: true,
            confirmedAt: true,
            schemaVersion: true,
          },
        },
      },
    });
    const context = tenant?.businessContext;
    pack.businessProfile = {
      posProfile: tenant?.businessProfile ?? null,
      classification: context ? {
        primaryActivityCode: context.primaryActivityCode,
        primaryActivityStatus: context.primaryActivityStatus,
        activityScheme: context.activityScheme,
        activityVersion: context.activityVersion,
        secondaryActivityCodes: Array.isArray(context.secondaryActivityCodes)
          ? context.secondaryActivityCodes.filter((value): value is string => typeof value === 'string')
          : [],
        operatorRoles: Array.isArray(context.operatorRoles)
          ? context.operatorRoles.filter((value): value is string => typeof value === 'string')
          : [],
        salesChannels: Array.isArray(context.salesChannels)
          ? context.salesChannels.filter((value): value is string => typeof value === 'string')
          : [],
        countyCode: context.countyCode,
        settlementContext: context.settlementContext,
        confirmedAt: context.confirmedAt?.toISOString() ?? null,
        schemaVersion: context.schemaVersion,
      } : null,
    };
  }

  if (
    input.scopes.includes('financial_activity') ||
    input.scopes.includes('operational_readiness')
  ) {
    const [summary, chainStatuses] = await Promise.all([
      prisma.financialEvidenceEvent.aggregate({
        where: evidenceWhere,
        _count: { _all: true },
        _sum: {
          revenueMinor: true,
          cashInMinor: true,
          cashOutMinor: true,
          cogsMinor: true,
          operatingExpenseMinor: true,
          taxCollectedMinor: true,
          receivableDeltaMinor: true,
          payableDeltaMinor: true,
          inventoryDeltaMilliunits: true,
        },
      }),
      prisma.financialEvidenceEvent.groupBy({
        by: ['chainStatus'],
        where: evidenceWhere,
        _count: { _all: true },
      }),
    ]);
    pack.financialActivity = {
      receivedEventCount: summary._count._all,
      revenueMinor: summary._sum.revenueMinor ?? 0,
      cashInMinor: summary._sum.cashInMinor ?? 0,
      cashOutMinor: summary._sum.cashOutMinor ?? 0,
      cogsMinor: summary._sum.cogsMinor ?? 0,
      operatingExpenseMinor: summary._sum.operatingExpenseMinor ?? 0,
      taxCollectedMinor: summary._sum.taxCollectedMinor ?? 0,
      receivableDeltaMinor: summary._sum.receivableDeltaMinor ?? 0,
      payableDeltaMinor: summary._sum.payableDeltaMinor ?? 0,
      inventoryMovementMilliunits: summary._sum.inventoryDeltaMilliunits ?? 0,
      chainStatusCounts: chainStatuses.reduce<Record<string, number>>((counts, row) => {
        counts[row.chainStatus] = row._count._all;
        return counts;
      }, {}),
      periodSyncCoverage: 'not_verifiable_from_backend',
      amountQuality: summary._count._all === 0 ? 'unknown' : 'received_events_only',
    };
  }

  if (input.scopes.includes('financing_history')) {
    const financing = await prisma.ownerTransaction.groupBy({
      by: ['transactionType'],
      where: {
        tenantId: input.tenantId,
        createdAt: { gte: input.periodStart, lt: input.periodEnd },
        transactionType: { in: ['loan_received', 'loan_repayment'] },
      },
      _count: { _all: true },
      _sum: { amountMinor: true },
    });
    pack.financingHistory = {
      loanFlows: financing.map((row) => ({
        type: row.transactionType,
        eventCount: row._count._all,
        amountMinor: row._sum.amountMinor ?? 0,
      })),
      completeness: 'synced_owner_transactions_only',
      outstandingBalance: null,
    };
  }

  if (input.scopes.includes('liabilities_summary')) {
    const [credit, payables, supplierPayments] = await Promise.all([
      prisma.creditLedger.aggregate({
        where: { tenantId: input.tenantId, createdAt: { gte: input.periodStart, lt: input.periodEnd } },
        _count: { _all: true },
        _sum: { amountMinor: true },
      }),
      prisma.supplierPayable.aggregate({
        where: { tenantId: input.tenantId, createdAt: { gte: input.periodStart, lt: input.periodEnd } },
        _count: { _all: true },
        _sum: { amountMinor: true },
      }),
      prisma.supplierPayment.aggregate({
        where: { tenantId: input.tenantId, createdAt: { gte: input.periodStart, lt: input.periodEnd } },
        _count: { _all: true },
        _sum: { amountMinor: true },
      }),
    ]);
    pack.liabilitiesSummary = {
      customerCreditLedgerActivityMinor: credit._sum.amountMinor ?? 0,
      customerCreditLedgerEntryCount: credit._count._all,
      supplierPayablesIssuedMinor: payables._sum.amountMinor ?? 0,
      supplierPayableCount: payables._count._all,
      supplierPaymentsMinor: supplierPayments._sum.amountMinor ?? 0,
      supplierPaymentCount: supplierPayments._count._all,
      outstandingBalances: null,
      completeness: 'synced_ledger_activity_only',
    };
  }

  if (input.scopes.includes('operational_readiness')) {
    const evidence = await prisma.financialEvidenceEvent.aggregate({
      where: evidenceWhere,
      _count: { _all: true },
      _sum: { inventoryDeltaMilliunits: true },
    });
    pack.operationalReadiness = {
      evidenceEventCount: evidence._count._all,
      inventoryMovementMilliunits: evidence._sum.inventoryDeltaMilliunits ?? 0,
      stockOnHand: null,
      insurancePolicyOrClaimData: 'not_collected',
    };
  }
  return pack;
}

router.get('/institutions', asyncHandler(async (req, res) => {
  requireUser(req);
  const partners = await prisma.partner.findMany({
    where: { status: 'contracted' },
    select: { id: true, legalName: true, dataAccessPurposes: true },
    orderBy: { legalName: 'asc' },
  });
  return res.json({
    liveAccessEnabled: MERCHANT_DATA_SHARING_ENABLED,
    institutions: partners.flatMap((partner) => {
      const availablePurposes = safePurposes(partner.dataAccessPurposes);
      return availablePurposes.length > 0
        ? [{ id: partner.id, name: partner.legalName, purposes: availablePurposes }]
        : [];
    }),
  });
}));

router.get('/grants', asyncHandler(async (req, res) => {
  const user = requireUser(req);
  if (user.role !== 'admin') return res.status(403).json({ error: 'Shop owner or authorized representative required' });
  const grants = await prisma.merchantDataShareGrant.findMany({
    where: { tenantId: user.tenantId },
    include: {
      partner: { select: { id: true, legalName: true } },
      evidence: { select: { contentHash: true, generatedAt: true } },
      _count: { select: { accesses: true } },
    },
    orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
    take: 100,
  });
  return res.json({
    grants: grants.map((grant) => ({
      id: grant.id,
      partnerId: grant.partnerId,
      institutionName: grant.partner.legalName,
      purpose: grant.purpose,
      scopes: safeScopes(grant.scopes),
      periodStart: grant.periodStart.toISOString(),
      periodEnd: grant.periodEnd.toISOString(),
      createdAt: grant.createdAt.toISOString(),
      expiresAt: grant.expiresAt.toISOString(),
      revokedAt: grant.revokedAt?.toISOString() ?? null,
      status: grant.status === 'active' && grant.expiresAt <= new Date() ? 'expired' : grant.status,
      verificationToken: grant.verificationToken,
      evidencePackHash: grant.evidence?.contentHash ?? null,
      evidencePackGeneratedAt: grant.evidence?.generatedAt.toISOString() ?? null,
      recipientReadCount: grant._count.accesses,
    })),
  });
}));

router.post('/grants', asyncHandler(async (req, res) => {
  if (!MERCHANT_DATA_SHARING_ENABLED) {
    return res.status(423).json({ error: 'Merchant-authorized institution sharing is disabled by deployment policy' });
  }
  const user = requireUser(req);
  if (user.role !== 'admin') return res.status(403).json({ error: 'Shop owner or authorized representative required' });
  const input = parseBody(grantSchema, req.body);
  const { periodStart, periodEnd, expiresAt } = assertGrantWindow(input);
  const digest = `sha256:${crypto.createHash('sha256').update(MERCHANT_SHARE_NOTICE, 'utf8').digest('hex')}`;
  if (input.noticeDigest !== digest) return res.status(400).json({ error: 'Consent notice digest does not match the approved notice' });
  const actor = await prisma.profile.findFirst({
    where: { id: user.id, tenantId: user.tenantId, role: 'admin', active: true, deletedAt: null },
    select: { id: true },
  });
  if (!actor) return res.status(403).json({ error: 'Active shop owner profile required' });
  const partner = await prisma.partner.findFirst({
    where: { id: input.partnerId, status: 'contracted' },
    select: { id: true, legalName: true, dataAccessPurposes: true },
  });
  if (!partner) return res.status(404).json({ error: 'Approved institution not found' });
  if (!safePurposes(partner.dataAccessPurposes).includes(input.purpose)) {
    return res.status(403).json({ error: 'This institution is not approved for the selected purpose' });
  }
  const requestHash = crypto.createHash('sha256').update(canonicalJson(input)).digest('hex');
  const existing = await prisma.merchantDataShareGrant.findUnique({
    where: { tenantId_requestId: { tenantId: user.tenantId, requestId: input.requestId } },
  });
  if (existing) {
    if (existing.requestHash !== requestHash) return res.status(409).json({ error: 'Request ID was reused with different consent details' });
    if (existing.status === 'preparing') {
      const pack = await buildEvidencePack({
        grantId: existing.id,
        partnerName: partner.legalName,
        purpose: input.purpose,
        tenantId: user.tenantId,
        scopes: input.scopes,
        periodStart,
        periodEnd,
      });
      const contentHash = crypto.createHash('sha256').update(canonicalJson(pack)).digest('hex');
      await prisma.merchantEvidencePack.upsert({
        where: { grantId: existing.id },
        create: { grantId: existing.id, payload: pack, contentHash },
        update: { payload: pack, contentHash },
      });
      await prisma.merchantDataShareGrant.update({
        where: { id: existing.id },
        data: { status: 'active' },
      });
    }
    return res.status(200).json({ grantId: existing.id, status: existing.status === 'preparing' ? 'active' : existing.status, idempotent: true });
  }

  const grantId = crypto.randomUUID();
  const verificationToken = crypto.randomBytes(32).toString('base64url');
  const grant = await prisma.merchantDataShareGrant.create({
    data: {
      id: grantId,
      requestId: input.requestId,
      requestHash,
      tenantId: user.tenantId,
      partnerId: partner.id,
      actorId: actor.id,
      purpose: input.purpose,
      scopes: [...input.scopes].sort(),
      periodStart,
      periodEnd,
      noticeVersion: input.noticeVersion,
      noticeDigest: input.noticeDigest,
      verificationToken,
      status: 'preparing',
      expiresAt,
    },
  });
  const pack = await buildEvidencePack({
    grantId,
    partnerName: partner.legalName,
    purpose: input.purpose,
    tenantId: user.tenantId,
    scopes: input.scopes,
    periodStart,
    periodEnd,
  });
  const contentHash = crypto.createHash('sha256').update(canonicalJson(pack)).digest('hex');
  await prisma.merchantEvidencePack.create({
    data: { grantId, payload: pack, contentHash },
  });
  await prisma.merchantDataShareGrant.update({
    where: { id: grant.id },
    data: { status: 'active' },
  });
  return res.status(201).json({
    grantId,
    status: 'active',
    verificationToken,
    evidencePackHash: contentHash,
    idempotent: false,
  });
}));

router.post('/grants/:grantId/revoke', asyncHandler(async (req, res) => {
  const user = requireUser(req);
  if (user.role !== 'admin') return res.status(403).json({ error: 'Shop owner or authorized representative required' });
  const grantId = z.string().uuid().parse(req.params.grantId);
  const result = await prisma.merchantDataShareGrant.updateMany({
    where: { id: grantId, tenantId: user.tenantId, status: 'active' },
    data: { status: 'revoked', revokedAt: new Date() },
  });
  if (result.count !== 1) return res.status(404).json({ error: 'Active grant not found for this shop' });
  return res.json({ status: 'revoked' });
}));

router.get('/verify/:verificationToken', asyncHandler(async (req, res) => {
  const verificationToken = z.string().regex(/^[A-Za-z0-9_-]{40,64}$/).parse(req.params.verificationToken);
  const grant = await prisma.merchantDataShareGrant.findUnique({
    where: { verificationToken },
    include: {
      partner: { select: { legalName: true } },
      evidence: { select: { contentHash: true, generatedAt: true } },
    },
  });
  if (!grant) return res.status(404).json({ valid: false });
  const active = grant.status === 'active' && grant.expiresAt > new Date();
  return res.json({
    valid: active,
    institution: grant.partner.legalName,
    purpose: grant.purpose,
    scopes: safeScopes(grant.scopes),
    periodStart: grant.periodStart.toISOString(),
    periodEnd: grant.periodEnd.toISOString(),
    expiresAt: grant.expiresAt.toISOString(),
    status: grant.status === 'active' && !active ? 'expired' : grant.status,
    evidencePackHash: grant.evidence?.contentHash ?? null,
    evidencePackGeneratedAt: grant.evidence?.generatedAt.toISOString() ?? null,
  });
}));

export default router;
