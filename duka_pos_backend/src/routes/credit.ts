import { Router } from 'express';
import { asyncHandler, HttpError, requireUser } from '../lib/http';
import { parseBody, creditSyncSchema } from '../lib/validation';
import { getD1DatabaseBinding, prisma } from '../lib/prisma';
import { requireRole } from '../middleware/auth';

type CustomerRow = { id: string; local_uuid: string };
type CreditEntryRow = {
  id: string;
  local_uuid: string;
  customer_id: string;
  entry_type: string;
  amount_minor: number;
  sale_local_id: number | null;
  return_local_id: number | null;
  payment_method: string | null;
  reference: string | null;
  staff_name: string;
  note: string | null;
  due_date: string | null;
  created_at: string;
};
type CreditAllocationEntryRow = {
  id: string;
  local_uuid: string;
  entry_type: string;
  amount_minor: number;
};
type CreditAllocationRow = {
  payment_entry_id: string;
  charge_entry_id: string;
  amount_minor: number;
};

const BIND_BATCH_SIZE = 400;
const router = Router();

router.post('/sync', requireRole('admin', 'manager', 'cashier'), asyncHandler(async (req, res) => {
  const { customers, entries, allocations } = parseBody(creditSyncSchema, req.body);
  const tenantId = requireUser(req).tenantId;
  const db = getD1DatabaseBinding();
  const customerUuids = new Set<string>();
  const entryUuids = new Set<string>();
  const allocationKeys = new Set<string>();
  for (const customer of customers) {
    if (customerUuids.has(customer.localUuid)) {
      throw new HttpError(400, 'Duplicate customer in credit batch');
    }
    customerUuids.add(customer.localUuid);
  }
  for (const entry of entries) {
    if (entryUuids.has(entry.localUuid)) {
      throw new HttpError(400, 'Duplicate credit entry in batch');
    }
    entryUuids.add(entry.localUuid);
  }
  for (const allocation of allocations) {
    const key = `${allocation.paymentLocalUuid}:${allocation.chargeLocalUuid}`;
    if (allocation.paymentLocalUuid === allocation.chargeLocalUuid || allocationKeys.has(key)) {
      throw new HttpError(400, 'Duplicate or invalid credit allocation in batch');
    }
    allocationKeys.add(key);
  }

  const affectedCustomerUuids = [...new Set([
    ...customers.map((customer) => customer.localUuid),
    ...entries.map((entry) => entry.customerUuid),
  ])];
  const customerRows: CustomerRow[] = [];
  for (let offset = 0; offset < affectedCustomerUuids.length; offset += BIND_BATCH_SIZE) {
    const batch = affectedCustomerUuids.slice(offset, offset + BIND_BATCH_SIZE);
    const placeholders = batch.map(() => '?').join(', ');
    const result = await db.prepare(`
      SELECT id, local_uuid
      FROM customers
      WHERE tenant_id = ? AND local_uuid IN (${placeholders})
    `).bind(tenantId, ...batch).all<CustomerRow>();
    customerRows.push(...(result.results ?? []));
  }
  const customerIdByUuid = new Map(customerRows.map((row) => [row.local_uuid, row.id]));
  for (const customer of customers) {
    if (!customerIdByUuid.has(customer.localUuid)) {
      customerIdByUuid.set(customer.localUuid, globalThis.crypto.randomUUID());
    }
  }
  for (const entry of entries) {
    if (!customerIdByUuid.has(entry.customerUuid)) {
      throw new HttpError(409, 'Credit entry references an unavailable customer');
    }
  }

  const existingEntries: CreditEntryRow[] = [];
  const entryUuidsList = entries.map((entry) => entry.localUuid);
  for (let offset = 0; offset < entryUuidsList.length; offset += BIND_BATCH_SIZE) {
    const batch = entryUuidsList.slice(offset, offset + BIND_BATCH_SIZE);
    const placeholders = batch.map(() => '?').join(', ');
    const result = await db.prepare(`
      SELECT id, local_uuid, customer_id, entry_type, amount_minor, sale_local_id,
             return_local_id, payment_method, reference, staff_name, note,
             due_date, created_at
      FROM credit_ledger
      WHERE tenant_id = ? AND local_uuid IN (${placeholders})
    `).bind(tenantId, ...batch).all<CreditEntryRow>();
    existingEntries.push(...(result.results ?? []));
  }
  const existingByUuid = new Map(existingEntries.map((row) => [row.local_uuid, row]));
  const newEntries: typeof entries = [];
  for (const entry of entries) {
    const existing = existingByUuid.get(entry.localUuid);
    if (!existing) {
      newEntries.push(entry);
      continue;
    }
    const exactRetry = existing.customer_id === customerIdByUuid.get(entry.customerUuid)
      && existing.entry_type === entry.entryType
      && existing.amount_minor === entry.amountMinor
      && existing.sale_local_id === (entry.saleLocalId ?? null)
      && existing.return_local_id === (entry.returnLocalId ?? null)
      && existing.payment_method === (entry.paymentMethod ?? null)
      && existing.reference === (entry.reference ?? null)
      && existing.staff_name === entry.staffName
      && existing.note === (entry.note ?? null)
      && existing.due_date === (entry.dueDate ?? null)
      && new Date(existing.created_at).toISOString() === new Date(entry.createdAt).toISOString();
    if (!exactRetry) {
      throw new HttpError(409, 'A credit ledger entry cannot be replaced');
    }
  }

  const allocationUuids = [...new Set(allocations.flatMap((allocation) => [
    allocation.paymentLocalUuid,
    allocation.chargeLocalUuid,
  ]))];
  const allocationEntries: CreditAllocationEntryRow[] = [];
  for (let offset = 0; offset < allocationUuids.length; offset += BIND_BATCH_SIZE) {
    const batch = allocationUuids.slice(offset, offset + BIND_BATCH_SIZE);
    const placeholders = batch.map(() => '?').join(', ');
    const result = await db.prepare(`
      SELECT id, local_uuid, entry_type, amount_minor
      FROM credit_ledger
      WHERE tenant_id = ? AND local_uuid IN (${placeholders})
    `).bind(tenantId, ...batch).all<CreditAllocationEntryRow>();
    allocationEntries.push(...(result.results ?? []));
  }
  const allocationEntryByUuid = new Map(
    allocationEntries.map((entry) => [entry.local_uuid, entry]),
  );
  const allocationEntryIds = new Set<string>();
  for (const allocation of allocations) {
    const payment = allocationEntryByUuid.get(allocation.paymentLocalUuid);
    const charge = allocationEntryByUuid.get(allocation.chargeLocalUuid);
    if (!payment || !charge) {
      throw new HttpError(409, 'Credit allocation references an unavailable ledger entry');
    }
    if (payment.entry_type !== 'payment' || payment.amount_minor >= 0
      || charge.entry_type !== 'charge' || charge.amount_minor <= 0) {
      throw new HttpError(400, 'Credit allocations must link a payment to a charge');
    }
    allocationEntryIds.add(payment.id);
    allocationEntryIds.add(charge.id);
  }

  const existingAllocations: CreditAllocationRow[] = [];
  const allocationIds = [...allocationEntryIds];
  for (let offset = 0; offset < allocationIds.length; offset += BIND_BATCH_SIZE) {
    const batch = allocationIds.slice(offset, offset + BIND_BATCH_SIZE);
    const placeholders = batch.map(() => '?').join(', ');
    const result = await db.prepare(`
      SELECT payment_entry_id, charge_entry_id, amount_minor
      FROM credit_ledger_allocations
      WHERE tenant_id = ?
        AND (payment_entry_id IN (${placeholders})
          OR charge_entry_id IN (${placeholders}))
    `).bind(tenantId, ...batch, ...batch).all<CreditAllocationRow>();
    existingAllocations.push(...(result.results ?? []));
  }
  const existingAllocationByPair = new Map(
    existingAllocations.map((allocation) => [
      `${allocation.payment_entry_id}:${allocation.charge_entry_id}`,
      allocation,
    ]),
  );
  const allocatedByPayment = new Map<string, number>();
  const allocatedByCharge = new Map<string, number>();
  for (const allocation of existingAllocations) {
    allocatedByPayment.set(
      allocation.payment_entry_id,
      (allocatedByPayment.get(allocation.payment_entry_id) ?? 0) + allocation.amount_minor,
    );
    allocatedByCharge.set(
      allocation.charge_entry_id,
      (allocatedByCharge.get(allocation.charge_entry_id) ?? 0) + allocation.amount_minor,
    );
  }
  const newAllocations: typeof allocations = [];
  for (const allocation of allocations) {
    const payment = allocationEntryByUuid.get(allocation.paymentLocalUuid)!;
    const charge = allocationEntryByUuid.get(allocation.chargeLocalUuid)!;
    const existing = existingAllocationByPair.get(`${payment.id}:${charge.id}`);
    if (existing) {
      if (existing.amount_minor !== allocation.amountMinor) {
        throw new HttpError(409, 'A credit allocation cannot be replaced');
      }
      continue;
    }
    const paymentAllocated = (allocatedByPayment.get(payment.id) ?? 0) + allocation.amountMinor;
    const chargeAllocated = (allocatedByCharge.get(charge.id) ?? 0) + allocation.amountMinor;
    if (paymentAllocated > -payment.amount_minor || chargeAllocated > charge.amount_minor) {
      throw new HttpError(400, 'Credit allocations exceed the payment or charge amount');
    }
    allocatedByPayment.set(payment.id, paymentAllocated);
    allocatedByCharge.set(charge.id, chargeAllocated);
    newAllocations.push(allocation);
  }

  const now = new Date().toISOString();
  const statements = [];
  for (const input of customers) {
    const createdAt = new Date(input.createdAt).toISOString();
    statements.push(db.prepare(`
      INSERT INTO customers (
        id, tenant_id, local_uuid, name, phone, tin, notes, credit_limit_minor,
        balance_minor, active, created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 0, ?, ?, ?)
      ON CONFLICT (tenant_id, local_uuid) DO UPDATE SET
        name = excluded.name,
        phone = excluded.phone,
        tin = excluded.tin,
        notes = excluded.notes,
        credit_limit_minor = excluded.credit_limit_minor,
        active = excluded.active,
        updated_at = excluded.updated_at
    `).bind(
      customerIdByUuid.get(input.localUuid),
      tenantId,
      input.localUuid,
      input.name,
      input.phone ?? null,
      input.tin ?? null,
      input.notes ?? null,
      input.creditLimitMinor ?? null,
      input.active ? 1 : 0,
      createdAt,
      now,
    ));
  }

  const entryResultIndexes: number[] = [];
  for (const input of newEntries) {
    entryResultIndexes.push(statements.length);
    statements.push(db.prepare(`
      INSERT INTO credit_ledger (
        id, tenant_id, local_uuid, customer_id, entry_type, amount_minor,
        sale_local_id, return_local_id, payment_method, reference, staff_name,
        note, due_date, created_at
      )
      SELECT ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?
      WHERE NOT EXISTS (
        SELECT 1 FROM credit_ledger WHERE tenant_id = ? AND local_uuid = ?
      )
      ON CONFLICT (tenant_id, local_uuid) DO NOTHING
    `).bind(
      globalThis.crypto.randomUUID(),
      tenantId,
      input.localUuid,
      customerIdByUuid.get(input.customerUuid),
      input.entryType,
      input.amountMinor,
      input.saleLocalId ?? null,
      input.returnLocalId ?? null,
      input.paymentMethod ?? null,
      input.reference ?? null,
      input.staffName,
      input.note ?? null,
      input.dueDate ?? null,
      new Date(input.createdAt).toISOString(),
      tenantId,
      input.localUuid,
    ));
  }

  const allocationResultIndexes: number[] = [];
  for (const input of newAllocations) {
    const payment = allocationEntryByUuid.get(input.paymentLocalUuid)!;
    const charge = allocationEntryByUuid.get(input.chargeLocalUuid)!;
    allocationResultIndexes.push(statements.length);
    statements.push(db.prepare(`
      INSERT INTO credit_ledger_allocations (
        id, tenant_id, payment_entry_id, charge_entry_id, amount_minor, created_at
      )
      SELECT ?, ?, ?, ?, ?, ?
      WHERE NOT EXISTS (
        SELECT 1
        FROM credit_ledger_allocations
        WHERE tenant_id = ? AND payment_entry_id = ? AND charge_entry_id = ?
      )
      ON CONFLICT (tenant_id, payment_entry_id, charge_entry_id) DO NOTHING
    `).bind(
      globalThis.crypto.randomUUID(),
      tenantId,
      payment.id,
      charge.id,
      input.amountMinor,
      now,
      tenantId,
      payment.id,
      charge.id,
    ));
  }

  if (affectedCustomerUuids.length > 0) {
    const placeholders = affectedCustomerUuids.map(() => '?').join(', ');
    statements.push(db.prepare(`
      UPDATE customers
      SET balance_minor = (
        SELECT COALESCE(SUM(amount_minor), 0)
        FROM credit_ledger
        WHERE credit_ledger.tenant_id = customers.tenant_id
          AND credit_ledger.customer_id = customers.id
      )
      WHERE tenant_id = ? AND local_uuid IN (${placeholders})
    `).bind(tenantId, ...affectedCustomerUuids));
  }

  if (statements.length > 0) {
    const results = await db.batch(statements);
    if (entryResultIndexes.some((index) => results[index].meta.changes !== 1)) {
      throw new HttpError(409, 'Credit ledger changed concurrently; retry the sync');
    }
    if (allocationResultIndexes.some((index) => results[index].meta.changes !== 1)) {
      throw new HttpError(409, 'Credit allocation changed concurrently; retry the sync');
    }
  }

  return res.json({
    syncedCustomers: customers.length,
    syncedEntries: entries.length,
    syncedAllocations: allocations.length,
    balanceSource: 'received_credit_ledger',
  });
}));

// Returns the tenant's customer and append-only credit snapshot for another
// till. PINs and identity data are not part of this payload.
router.get('/sync', requireRole('admin', 'manager', 'cashier'), asyncHandler(async (req, res) => {
  const tenantId = requireUser(req).tenantId;
  const customerLimit = Math.min(Math.max(Number(req.query.customerLimit) || 200, 1), 200);
  const customerOffset = Math.max(Number(req.query.customerOffset) || 0, 0);
  const entryLimit = Math.min(Math.max(Number(req.query.entryLimit) || 500, 1), 500);
  const entryOffset = Math.max(Number(req.query.entryOffset) || 0, 0);
  const allocationLimit = Math.min(Math.max(Number(req.query.allocationLimit) || 500, 1), 500);
  const allocationOffset = Math.max(Number(req.query.allocationOffset) || 0, 0);
  const includeCustomers = req.query.includeCustomers !== 'false';
  const includeEntries = req.query.includeEntries !== 'false';
  const includeAllocations = req.query.includeAllocations !== 'false';
  const [customers, entries, customerRefs, allocations] = await Promise.all([
    includeCustomers
      ? prisma.customer.findMany({ where: { tenantId }, orderBy: [{ createdAt: 'asc' }, { id: 'asc' }], skip: customerOffset, take: customerLimit })
      : Promise.resolve([]),
    includeEntries
      ? prisma.creditLedger.findMany({ where: { tenantId }, orderBy: [{ createdAt: 'asc' }, { id: 'asc' }], skip: entryOffset, take: entryLimit })
      : Promise.resolve([]),
    prisma.customer.findMany({ where: { tenantId }, select: { id: true, localUuid: true } }),
    includeAllocations
      ? prisma.creditLedgerAllocation.findMany({
        where: { tenantId },
        include: {
          paymentEntry: { select: { localUuid: true } },
          chargeEntry: { select: { localUuid: true } },
        },
        orderBy: [{ createdAt: 'asc' }, { id: 'asc' }],
        skip: allocationOffset,
        take: allocationLimit,
      })
      : Promise.resolve([]),
  ]);
  const customerUuidById = new Map(
    customerRefs.map((customer) => [customer.id, customer.localUuid]),
  );
  const syncedEntries = entries.flatMap((entry) => {
    const customerUuid = customerUuidById.get(entry.customerId);
    if (!customerUuid) return [];
    return [{
      localUuid: entry.localUuid,
      customerUuid,
      entryType: entry.entryType,
      amountMinor: entry.amountMinor,
      saleLocalId: entry.saleLocalId,
      returnLocalId: entry.returnLocalId,
      paymentMethod: entry.paymentMethod,
      reference: entry.reference,
      staffName: entry.staffName,
      note: entry.note,
      dueDate: entry.dueDate,
      createdAt: entry.createdAt.toISOString(),
    }];
  });
  return res.json({
    customers: customers.map((customer) => ({
      localUuid: customer.localUuid,
      name: customer.name,
      phone: customer.phone,
      tin: customer.tin,
      notes: customer.notes,
      creditLimitMinor: customer.creditLimitMinor,
      balanceMinor: customer.balanceMinor,
      active: customer.active,
      createdAt: customer.createdAt.toISOString(),
    })),
    entries: syncedEntries,
    allocations: allocations.map((allocation) => ({
      paymentLocalUuid: allocation.paymentEntry.localUuid,
      chargeLocalUuid: allocation.chargeEntry.localUuid,
      amountMinor: allocation.amountMinor,
    })),
    balanceSource: 'received_credit_ledger',
    nextCustomerOffset: includeCustomers && customers.length === customerLimit ? customerOffset + customers.length : null,
    nextEntryOffset: includeEntries && entries.length === entryLimit ? entryOffset + entries.length : null,
    nextAllocationOffset: includeAllocations && allocations.length === allocationLimit
      ? allocationOffset + allocations.length
      : null,
  });
}));

export default router;
