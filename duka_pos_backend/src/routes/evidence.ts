import { createHash } from 'node:crypto';
import { Router } from 'express';
import { getD1DatabaseBinding } from '../lib/prisma';
import { asyncHandler, HttpError, requireUser } from '../lib/http';
import { financialEvidenceSyncSchema, parseBody } from '../lib/validation';
import { requireRole } from '../middleware/auth';

type EvidenceRow = {
  id: string;
  device_id: string;
  local_id: number;
  uuid: string;
  event_type: string;
  source_type: string;
  source_id: number | null;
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
  client_previous_hash: string | null;
  client_integrity_hash: string;
  server_previous_hash: string | null;
  server_integrity_hash: string;
  chain_status: string;
};

const router = Router();

function sanitizedEvidenceCanonical(event: {
  uuid: string;
  eventType: string;
  sourceType: string;
  sourceId?: number | null;
  occurredAtUtc: string;
  revenueMinor: number;
  cashInMinor: number;
  cashOutMinor: number;
  cogsMinor: number;
  operatingExpenseMinor: number;
  taxCollectedMinor: number;
  receivableDeltaMinor: number;
  payableDeltaMinor: number;
  customerDepositDeltaMinor: number;
  inventoryDeltaMilliunits: number;
  previousHash?: string | null;
}) {
  return {
    uuid: event.uuid,
    eventType: event.eventType,
    sourceType: event.sourceType,
    sourceId: event.sourceId ?? null,
    occurredAtUtc: event.occurredAtUtc,
    revenueMinor: event.revenueMinor,
    cashInMinor: event.cashInMinor,
    cashOutMinor: event.cashOutMinor,
    cogsMinor: event.cogsMinor,
    operatingExpenseMinor: event.operatingExpenseMinor,
    taxCollectedMinor: event.taxCollectedMinor,
    receivableDeltaMinor: event.receivableDeltaMinor,
    payableDeltaMinor: event.payableDeltaMinor,
    customerDepositDeltaMinor: event.customerDepositDeltaMinor,
    inventoryDeltaMilliunits: event.inventoryDeltaMilliunits,
    previousHash: event.previousHash ?? null,
  };
}

// Separate from operational/customer and future commercial-intelligence sync.
router.post(
  '/sync',
  requireRole('admin', 'manager', 'cashier'),
  asyncHandler(async (req, res) => {
    const input = parseBody(financialEvidenceSyncSchema, req.body);
    const tenantId = requireUser(req).tenantId;
    const db = getD1DatabaseBinding();
    const seenLocalIds = new Set<number>();
    const seenUuids = new Set<string>();

    for (let index = 0; index < input.events.length; index += 1) {
      const event = input.events[index];
      if (seenLocalIds.has(event.localId) || seenUuids.has(event.uuid)) {
        throw new HttpError(400, 'Duplicate financial evidence event in batch');
      }
      if (index > 0 && event.localId <= input.events[index - 1].localId) {
        throw new HttpError(400, 'Financial evidence events must be ordered by local id');
      }
      if (event.hashVersion === 'sanitized-v1') {
        const expectedHash = createHash('sha256')
          .update(JSON.stringify(sanitizedEvidenceCanonical(event)))
          .digest('hex');
        if (event.integrityHash !== expectedHash) {
          throw new HttpError(400, 'Sanitized financial evidence hash is invalid');
        }
      }
      seenLocalIds.add(event.localId);
      seenUuids.add(event.uuid);
    }

    if (input.events.length === 0) return res.json({ synced: [] });

    const localIdPlaceholders = input.events.map(() => '?').join(', ');
    const uuidPlaceholders = input.events.map(() => '?').join(', ');
    const existingResult = await db
      .prepare(
        `
    SELECT *
    FROM financial_evidence_events
    WHERE tenant_id = ?
      AND ((device_id = ? AND local_id IN (${localIdPlaceholders}))
        OR uuid IN (${uuidPlaceholders}))
  `,
      )
      .bind(tenantId, input.deviceId, ...input.events.map((event) => event.localId), ...input.events.map((event) => event.uuid))
      .all<EvidenceRow>();
    const existingRows = existingResult.results ?? [];
    const existingByLocalId = new Map(existingRows.filter((row) => row.device_id === input.deviceId).map((row) => [row.local_id, row]));
    const existingByUuid = new Map(existingRows.map((row) => [row.uuid, row]));
    const head = await db
      .prepare(
        `
    SELECT *
    FROM financial_evidence_events
    WHERE tenant_id = ? AND device_id = ?
    ORDER BY local_id DESC
    LIMIT 1
  `,
      )
      .bind(tenantId, input.deviceId)
      .first<EvidenceRow>();

    let latest = head ?? null;
    const synced: Array<{
      localId: number;
      remoteId: string;
      serverIntegrityHash: string;
    }> = [];
    const inserts: Array<{
      id: string;
      event: (typeof input.events)[number];
      previousServerHash: string | null;
      serverIntegrityHash: string;
      chainStatus: string;
    }> = [];

    for (const event of input.events) {
      const byLocalId = existingByLocalId.get(event.localId);
      const byUuid = existingByUuid.get(event.uuid);
      if ((byLocalId && byUuid && byLocalId.id !== byUuid.id) || (byUuid && (byUuid.device_id !== input.deviceId || byUuid.local_id !== event.localId))) {
        throw new HttpError(409, 'Financial evidence identity conflicts with an existing event');
      }

      const existing = byLocalId ?? byUuid;
      if (existing) {
        const exactRetry =
          existing.uuid === event.uuid &&
          existing.event_type === event.eventType &&
          existing.source_type === event.sourceType &&
          existing.source_id === (event.sourceId ?? null) &&
          existing.occurred_at_utc === event.occurredAtUtc &&
          existing.revenue_minor === event.revenueMinor &&
          existing.cash_in_minor === event.cashInMinor &&
          existing.cash_out_minor === event.cashOutMinor &&
          existing.cogs_minor === event.cogsMinor &&
          existing.operating_expense_minor === event.operatingExpenseMinor &&
          existing.tax_collected_minor === event.taxCollectedMinor &&
          existing.receivable_delta_minor === event.receivableDeltaMinor &&
          existing.payable_delta_minor === event.payableDeltaMinor &&
          existing.customer_deposit_delta_minor === event.customerDepositDeltaMinor &&
          existing.inventory_delta_milliunits === event.inventoryDeltaMilliunits &&
          existing.client_previous_hash === (event.previousHash ?? null) &&
          existing.client_integrity_hash === event.integrityHash &&
          (event.hashVersion === 'sanitized-v1' ? existing.chain_status.startsWith('sanitized_v1_') : !existing.chain_status.startsWith('sanitized_v1_'));
        if (!exactRetry) {
          throw new HttpError(409, 'A financial evidence event cannot be replaced');
        }
        synced.push({
          localId: event.localId,
          remoteId: existing.id,
          serverIntegrityHash: existing.server_integrity_hash,
        });
        continue;
      }

      if (latest && event.localId <= latest.local_id) {
        throw new HttpError(409, 'Financial evidence is out of order');
      }
      const sanitizedChain = event.hashVersion === 'sanitized-v1';
      if (sanitizedChain) {
        const latestIsSanitized = latest?.chain_status.startsWith('sanitized_v1_') ?? false;
        if (event.previousHash) {
          if (!latestIsSanitized || event.previousHash !== latest?.client_integrity_hash) {
            throw new HttpError(409, 'Sanitized financial evidence chain is discontinuous');
          }
        } else if (latestIsSanitized) {
          throw new HttpError(409, 'Sanitized financial evidence chain is discontinuous');
        }
      } else if (latest && (event.previousHash ?? null) !== latest.client_integrity_hash) {
        throw new HttpError(409, 'Financial evidence client chain is discontinuous');
      }

      const previousServerHash = latest?.server_integrity_hash ?? null;
      const chainStatus = sanitizedChain
        ? event.previousHash
          ? 'sanitized_v1_verified'
          : event.localId === 1 && !latest
            ? 'sanitized_v1_root_verified'
            : 'sanitized_v1_partial_anchor'
        : latest
          ? 'linked_client_hash_unverified'
          : event.localId === 1 && (event.previousHash ?? null) === null
            ? 'root_client_hash_unverified'
            : 'partial_chain_anchor';
      const canonical = {
        uuid: event.uuid,
        eventType: event.eventType,
        sourceType: event.sourceType,
        sourceId: event.sourceId ?? null,
        occurredAtUtc: event.occurredAtUtc,
        revenueMinor: event.revenueMinor,
        cashInMinor: event.cashInMinor,
        cashOutMinor: event.cashOutMinor,
        cogsMinor: event.cogsMinor,
        operatingExpenseMinor: event.operatingExpenseMinor,
        taxCollectedMinor: event.taxCollectedMinor,
        receivableDeltaMinor: event.receivableDeltaMinor,
        payableDeltaMinor: event.payableDeltaMinor,
        customerDepositDeltaMinor: event.customerDepositDeltaMinor,
        inventoryDeltaMilliunits: event.inventoryDeltaMilliunits,
        clientPreviousHash: event.previousHash ?? null,
        clientIntegrityHash: event.integrityHash,
        serverPreviousHash: previousServerHash,
        chainStatus,
      };
      const serverIntegrityHash = createHash('sha256').update(JSON.stringify(canonical)).digest('hex');
      const id = globalThis.crypto.randomUUID();
      inserts.push({
        id,
        event,
        previousServerHash,
        serverIntegrityHash,
        chainStatus,
      });
      latest = {
        id,
        device_id: input.deviceId,
        local_id: event.localId,
        uuid: event.uuid,
        event_type: event.eventType,
        source_type: event.sourceType,
        source_id: event.sourceId ?? null,
        occurred_at_utc: event.occurredAtUtc,
        revenue_minor: event.revenueMinor,
        cash_in_minor: event.cashInMinor,
        cash_out_minor: event.cashOutMinor,
        cogs_minor: event.cogsMinor,
        operating_expense_minor: event.operatingExpenseMinor,
        tax_collected_minor: event.taxCollectedMinor,
        receivable_delta_minor: event.receivableDeltaMinor,
        payable_delta_minor: event.payableDeltaMinor,
        customer_deposit_delta_minor: event.customerDepositDeltaMinor,
        inventory_delta_milliunits: event.inventoryDeltaMilliunits,
        client_previous_hash: event.previousHash ?? null,
        client_integrity_hash: event.integrityHash,
        server_previous_hash: previousServerHash,
        server_integrity_hash: serverIntegrityHash,
        chain_status: chainStatus,
      };
      synced.push({
        localId: event.localId,
        remoteId: id,
        serverIntegrityHash,
      });
    }

    if (inserts.length > 0) {
      const results = await db.batch(
        inserts.map(({ id, event, previousServerHash, serverIntegrityHash, chainStatus }) =>
          db
            .prepare(
              `
        INSERT INTO financial_evidence_events (
          id, tenant_id, device_id, local_id, uuid, event_type, source_type,
          source_id, occurred_at_utc, revenue_minor, cash_in_minor, cash_out_minor,
          cogs_minor, operating_expense_minor, tax_collected_minor,
          receivable_delta_minor, payable_delta_minor, customer_deposit_delta_minor,
          inventory_delta_milliunits, client_previous_hash, client_integrity_hash,
          server_previous_hash, server_integrity_hash, chain_status, received_at
        )
        SELECT ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?
        WHERE NOT EXISTS (
          SELECT 1 FROM financial_evidence_events
          WHERE tenant_id = ? AND device_id = ? AND local_id = ?
        )
        ON CONFLICT (tenant_id, device_id, local_id) DO NOTHING
      `,
            )
            .bind(
              id,
              tenantId,
              input.deviceId,
              event.localId,
              event.uuid,
              event.eventType,
              event.sourceType,
              event.sourceId ?? null,
              event.occurredAtUtc,
              event.revenueMinor,
              event.cashInMinor,
              event.cashOutMinor,
              event.cogsMinor,
              event.operatingExpenseMinor,
              event.taxCollectedMinor,
              event.receivableDeltaMinor,
              event.payableDeltaMinor,
              event.customerDepositDeltaMinor,
              event.inventoryDeltaMilliunits,
              event.previousHash ?? null,
              event.integrityHash,
              previousServerHash,
              serverIntegrityHash,
              chainStatus,
              new Date().toISOString(),
              tenantId,
              input.deviceId,
              event.localId,
            ),
        ),
      );
      if (results.some((result) => result.meta.changes !== 1)) {
        throw new HttpError(409, 'Financial evidence changed concurrently; retry the sync');
      }
    }

    return res.json({ synced });
  }),
);

export default router;
