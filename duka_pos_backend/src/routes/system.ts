import { Router, Request } from 'express';
import { getD1DatabaseBinding, prisma } from '../lib/prisma';
import { asyncHandler } from '../lib/http';
import { parseBody, settingsSchema } from '../lib/validation';
import { taxReportingActivated } from '../services/tax_reporting';
import { payHeroConfigurationStatus } from '../services/payhero';
import { z } from 'zod';

const router = Router();
const userDirectoryPageSize = 25;

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null;
}

router.get('/access', (_req, res) => res.json({ systemAdmin: true }));

router.get('/payhero/configuration', asyncHandler(async (_req, res) => {
  res.json(await payHeroConfigurationStatus());
}));

router.get('/users', asyncHandler(async (_req: Request, res) => {
  const users = [];
  let cursor: { id: string } | undefined;
  while (true) {
    const page = await prisma.profile.findMany({
      ...(cursor ? { cursor, skip: 1 } : {}),
      select: {
        id: true,
        name: true,
        role: true,
        active: true,
        createdAt: true,
        photoUrl: true,
        deletedAt: true,
        userId: true,
        user: { select: { id: true } },
        tenant: { select: { id: true, shopName: true, createdAt: true, deletedAt: true } },
      },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      take: userDirectoryPageSize,
    });
    users.push(...page.map((profile) => ({
      id: profile.id,
      name: profile.name,
      role: profile.role,
      active: profile.active,
      createdAt: profile.createdAt,
      photoUrl: profile.photoUrl,
      deletedAt: profile.deletedAt,
      hasLoginAccount: Boolean(profile.user?.id),
      tenant: profile.tenant,
    })));
    if (page.length < userDirectoryPageSize) break;
    cursor = { id: page[page.length - 1].id };
  }
  res.json({ users });
}));

router.patch('/users/:profileId', asyncHandler(async (req: Request, res) => {
  const input = z.object({ active: z.boolean().optional(), role: z.enum(['admin', 'manager', 'cashier']).optional() })
    .strict().refine((v) => v.active !== undefined || v.role !== undefined).parse(req.body);
  const profileId = req.params.profileId as string;
  const profile = await prisma.profile.findUnique({ where: { id: profileId } });
  if (!profile || profile.deletedAt) return res.status(404).json({ error: 'User not found' });
  if (input.role === 'admin' && profile.role !== 'admin' && !profile.userId) {
    return res.status(409).json({ error: 'An owner role requires a registered login account' });
  }
  const ownerNeedsReplacement = profile.role === 'admin' &&
    (input.active === false || (input.role !== undefined && input.role !== 'admin'));
  const now = new Date().toISOString();
  const db = getD1DatabaseBinding();
  const results = await db.batch([
    db.prepare(`
      UPDATE profiles
      SET active = COALESCE(?, active),
          role = COALESCE(?, role),
          refresh_token_hash = CASE WHEN ? = 1 THEN NULL ELSE refresh_token_hash END,
          refresh_token_previous_hash = CASE WHEN ? = 1 THEN NULL ELSE refresh_token_previous_hash END,
          refresh_token_expires_at = CASE WHEN ? = 1 THEN NULL ELSE refresh_token_expires_at END,
          refresh_token_tier = CASE WHEN ? = 1 THEN NULL ELSE refresh_token_tier END,
          refresh_token_rotated_at = CASE WHEN ? = 1 THEN NULL ELSE refresh_token_rotated_at END
      WHERE id = ? AND deleted_at IS NULL
        AND (
          ? = 0
          OR EXISTS (
            SELECT 1 FROM profiles owner
            WHERE owner.tenant_id = profiles.tenant_id
              AND owner.id <> profiles.id
              AND owner.role = 'admin'
              AND owner.user_id IS NOT NULL
              AND owner.active = 1
              AND owner.deleted_at IS NULL
          )
        )
      RETURNING id, tenant_id, role, active
    `).bind(
      input.active ?? null,
      input.role ?? null,
      input.active === false ? 1 : 0,
      input.active === false ? 1 : 0,
      input.active === false ? 1 : 0,
      input.active === false ? 1 : 0,
      input.active === false ? 1 : 0,
      profileId,
      ownerNeedsReplacement ? 1 : 0,
    ),
    db.prepare(`
      INSERT INTO admin_audit_logs (
        id, admin_id, action, target_type, target_id, tenant_id, "at"
      )
      SELECT ?, ?, 'update_system_user', 'profile', ?, ?, ?
      WHERE changes() = 1
    `).bind(
      globalThis.crypto.randomUUID(),
      req.auth?.sub ?? 'unknown',
      profileId,
      profile.tenantId,
      now,
    ),
    db.prepare(`
      UPDATE auth_sessions
      SET revoked_at = ?,
          revoked_reason = 'profile_suspended',
          refresh_token_hash = NULL,
          previous_token_hash = NULL,
          updated_at = ?
      WHERE profile_id = ?
        AND revoked_at IS NULL
        AND ? = 1
    `).bind(
      now,
      now,
      profileId,
      input.active === false ? 1 : 0,
    ),
  ]);
  if ((results[0]?.meta.changes ?? 0) !== 1) {
    if (ownerNeedsReplacement) {
      return res.status(409).json({ error: 'A tenant must keep at least one active owner account' });
    }
    return res.status(404).json({ error: 'User not found' });
  }
  const updated: unknown = results[0]?.results?.[0];
  if (
    !isRecord(updated) ||
    typeof updated.id !== 'string' ||
    typeof updated.tenant_id !== 'string' ||
    typeof updated.role !== 'string' ||
    (typeof updated.active !== 'boolean' && typeof updated.active !== 'number')
  ) {
    throw new Error('Updated system user was not returned by D1');
  }
  return res.json({
    user: {
      id: updated.id,
      tenantId: updated.tenant_id,
      role: updated.role,
      active: updated.active === true || updated.active === 1,
    },
  });
}));

router.get('/analytics', asyncHandler(async (_req: Request, res) => {
  const [tenants, activeUsers, sales, products, salesByTenant] = await Promise.all([
    prisma.tenant.count({ where: { deletedAt: null } }),
    prisma.profile.count({ where: { active: true, deletedAt: null } }),
    prisma.sale.aggregate({ _count: { _all: true }, _sum: { total: true, profit: true } }),
    prisma.product.count({ where: { active: true } }),
    prisma.sale.groupBy({ by: ['tenantId', 'paymentMethod'], _count: { _all: true }, _sum: { total: true, profit: true } }),
  ]);
  const totalSales = Number(sales._sum.total ?? 0);
  const totalProfit = Number(sales._sum.profit ?? 0);
  const byTenant: Record<string, { salesCount: number; totalSales: number; totalProfit: number; byPaymentMethod: Record<string, number> }> = {};
  for (const sale of salesByTenant) {
    const row = byTenant[sale.tenantId] ??= { salesCount: 0, totalSales: 0, totalProfit: 0, byPaymentMethod: {} };
    row.salesCount += sale._count._all; row.totalSales += Number(sale._sum.total ?? 0); row.totalProfit += Number(sale._sum.profit ?? 0);
    const method = sale.paymentMethod || 'cash';
    row.byPaymentMethod[method] = (row.byPaymentMethod[method] ?? 0) + Number(sale._sum.total ?? 0);
  }
  res.json({ tenants, activeUsers, activeProducts: products, salesCount: sales._count._all, totalSales, totalProfit, byTenant });
}));

router.patch('/tenants/:tenantId/settings', asyncHandler(async (req: Request, res) => {
  const input = parseBody(settingsSchema, req.body);
  const tenantId = req.params.tenantId as string;
  if (input.etimsEnabled === true && !taxReportingActivated()) {
    return res.status(409).json({
      error: 'Tax reporting is not activated yet',
      provider: 'risiti',
      kra_activated: false,
    });
  }
  const updated = await prisma.tenant.updateMany({ where: { id: tenantId, deletedAt: null }, data: {
    ...(input.mpesaEnabled !== undefined && { mpesaEnabled: input.mpesaEnabled }),
    ...(input.etimsEnabled !== undefined && { etimsEnabled: input.etimsEnabled }),
  } });
  if (updated.count === 0) return res.status(404).json({ error: 'Tenant not found' });
  const tenant = await prisma.tenant.findUnique({
    where: { id: tenantId },
    select: { id: true, mpesaEnabled: true, etimsEnabled: true, deletedAt: true },
  });
  if (!tenant || tenant.deletedAt) return res.status(404).json({ error: 'Tenant not found' });
  await prisma.adminAuditLog.create({ data: { adminId: (req as any).auth?.sub ?? 'unknown', action: 'update_tenant_settings', targetType: 'tenant', targetId: tenantId, tenantId } });
  res.json({ id: tenant.id, mpesaEnabled: tenant.mpesaEnabled, etimsEnabled: tenant.etimsEnabled });
}));

router.delete('/users/:profileId', asyncHandler(async (req: Request, res) => {
  const profileId = req.params.profileId as string;
  const profile = await prisma.profile.findUnique({ where: { id: profileId } });
  if (!profile || profile.deletedAt) return res.status(404).json({ error: 'User not found' });
  const now = new Date().toISOString();
  const userAuditId = globalThis.crypto.randomUUID();
  const tenantAuditId = globalThis.crypto.randomUUID();
  const db = getD1DatabaseBinding();
  const results = await db.batch([
    db.prepare(`
      UPDATE profiles
      SET active = 0,
          deleted_at = ?,
          refresh_token_hash = NULL,
          refresh_token_previous_hash = NULL,
          refresh_token_expires_at = NULL,
          refresh_token_tier = NULL,
          refresh_token_rotated_at = NULL
      WHERE id = ? AND deleted_at IS NULL
        AND (
          role <> 'admin'
          OR EXISTS (
            SELECT 1 FROM profiles owner
            WHERE owner.tenant_id = profiles.tenant_id
              AND owner.id <> profiles.id
              AND owner.role = 'admin'
              AND owner.user_id IS NOT NULL
              AND owner.active = 1
              AND owner.deleted_at IS NULL
          )
          OR NOT EXISTS (
            SELECT 1 FROM profiles other
            WHERE other.tenant_id = profiles.tenant_id
              AND other.id <> profiles.id
              AND other.deleted_at IS NULL
          )
        )
      RETURNING id, tenant_id
    `).bind(now, profileId),
    db.prepare(`
      INSERT INTO admin_audit_logs (
        id, admin_id, action, target_type, target_id, tenant_id, "at"
      )
      SELECT ?, ?, 'delete_system_user', 'profile', ?, ?, ?
      WHERE changes() = 1
    `).bind(
      userAuditId,
      req.auth?.sub ?? 'unknown',
      profileId,
      profile.tenantId,
      now,
    ),
    db.prepare(`
      UPDATE tenants
      SET deleted_at = ?
      WHERE id = ?
        AND deleted_at IS NULL
        AND NOT EXISTS (
          SELECT 1 FROM profiles
          WHERE tenant_id = ? AND deleted_at IS NULL
        )
        AND EXISTS (
          SELECT 1 FROM admin_audit_logs WHERE id = ?
        )
    `).bind(now, profile.tenantId, profile.tenantId, userAuditId),
    db.prepare(`
      INSERT INTO admin_audit_logs (
        id, admin_id, action, target_type, target_id, tenant_id, "at"
      )
      SELECT ?, ?, 'delete_tenant', 'tenant', ?, ?, ?
      WHERE changes() = 1
    `).bind(
      tenantAuditId,
      req.auth?.sub ?? 'unknown',
      profile.tenantId,
      profile.tenantId,
      now,
    ),
    db.prepare(`
      UPDATE auth_sessions
      SET revoked_at = ?,
          revoked_reason = CASE
            WHEN EXISTS (SELECT 1 FROM admin_audit_logs WHERE id = ?) THEN 'tenant_archived'
            ELSE 'system_user_deleted'
          END,
          refresh_token_hash = NULL,
          previous_token_hash = NULL,
          updated_at = ?
      WHERE revoked_at IS NULL
        AND EXISTS (SELECT 1 FROM admin_audit_logs WHERE id = ?)
        AND (
          profile_id = ?
          OR (
            tenant_id = ?
            AND EXISTS (SELECT 1 FROM admin_audit_logs WHERE id = ?)
          )
        )
    `).bind(now, tenantAuditId, now, userAuditId, profileId, profile.tenantId, tenantAuditId),
  ]);
  if ((results[0]?.meta.changes ?? 0) !== 1) {
    if (profile.role === 'admin') {
      return res.status(409).json({
        error: 'A tenant must keep an active owner account while other profiles remain',
      });
    }
    return res.status(404).json({ error: 'User not found' });
  }
  return res.json({
    deleted: true,
    profile_id: profileId,
    tenant_archived: (results[2]?.meta.changes ?? 0) === 1,
  });
}));

router.delete('/tenants/:tenantId', asyncHandler(async (req: Request, res) => {
  const tenantId = req.params.tenantId as string;
  const now = new Date().toISOString();
  const auditId = globalThis.crypto.randomUUID();
  const db = getD1DatabaseBinding();
  const results = await db.batch([
    db.prepare(`
      UPDATE tenants
      SET deleted_at = ?
      WHERE id = ? AND deleted_at IS NULL
      RETURNING id
    `).bind(now, tenantId),
    db.prepare(`
      INSERT INTO admin_audit_logs (
        id, admin_id, action, target_type, target_id, tenant_id, "at"
      )
      SELECT ?, ?, 'delete_tenant', 'tenant', ?, ?, ?
      WHERE changes() = 1
    `).bind(
      auditId,
      req.auth?.sub ?? 'unknown',
      tenantId,
      tenantId,
      now,
    ),
    db.prepare(`
      UPDATE profiles
      SET active = 0,
          deleted_at = COALESCE(deleted_at, ?),
          refresh_token_hash = NULL,
          refresh_token_previous_hash = NULL,
          refresh_token_expires_at = NULL,
          refresh_token_tier = NULL,
          refresh_token_rotated_at = NULL
      WHERE tenant_id = ?
        AND EXISTS (SELECT 1 FROM admin_audit_logs WHERE id = ?)
    `).bind(now, tenantId, auditId),
    db.prepare(`
      UPDATE auth_sessions
      SET revoked_at = ?,
        revoked_reason = 'tenant_archived',
        refresh_token_hash = NULL,
        previous_token_hash = NULL,
        updated_at = ?
      WHERE revoked_at IS NULL
        AND (tenant_id = ? OR profile_id IN (
        SELECT id FROM profiles WHERE tenant_id = ?
        ))
        AND EXISTS (SELECT 1 FROM admin_audit_logs WHERE id = ?)
    `).bind(now, now, tenantId, tenantId, auditId),
  ]);
  if ((results[0]?.meta.changes ?? 0) !== 1) {
    return res.status(404).json({ error: 'Tenant not found' });
  }
  return res.json({
    deleted: true,
    archived: true,
    tenant_id: tenantId,
    profiles_deactivated: results[2]?.meta.changes ?? 0,
  });
}));

router.post('/users/:profileId/restore', asyncHandler(async (req: Request, res) => {
  const profileId = req.params.profileId as string;
  const profile = await prisma.profile.findUnique({ where: { id: profileId } });
  if (!profile || !profile.deletedAt) return res.status(404).json({ error: 'Archived user not found' });
  if (profile.role === 'admin' && !profile.userId) {
    return res.status(409).json({ error: 'The owner login account no longer exists; this profile cannot be restored' });
  }
  const now = new Date().toISOString();
  const db = getD1DatabaseBinding();
  const results = await db.batch([
    db.prepare(`
      UPDATE profiles
      SET active = 1,
          deleted_at = NULL,
          refresh_token_hash = NULL,
          refresh_token_previous_hash = NULL,
          refresh_token_expires_at = NULL,
          refresh_token_tier = NULL,
          refresh_token_rotated_at = NULL
      WHERE id = ?
        AND deleted_at IS NOT NULL
        AND (role <> 'admin' OR EXISTS (SELECT 1 FROM users WHERE id = profiles.user_id))
        AND EXISTS (SELECT 1 FROM tenants WHERE id = profiles.tenant_id AND deleted_at IS NULL)
      RETURNING id, tenant_id
    `).bind(profileId),
    db.prepare(`
      INSERT INTO admin_audit_logs (
        id, admin_id, action, target_type, target_id, tenant_id, "at"
      )
      SELECT ?, ?, 'restore_system_user', 'profile', ?, ?, ?
      WHERE changes() = 1
    `).bind(
      globalThis.crypto.randomUUID(),
      req.auth?.sub ?? 'unknown',
      profileId,
      profile.tenantId,
      now,
    ),
  ]);
  if ((results[0]?.meta.changes ?? 0) !== 1) {
    return res.status(409).json({
      error: 'Profile cannot be restored because its tenant is archived or its owner login account is unavailable',
    });
  }
  return res.json({ restored: true, profile_id: profileId });
}));

router.post('/tenants/:tenantId/restore', asyncHandler(async (req: Request, res) => {
  const tenantId = req.params.tenantId as string;
  const tenant = await prisma.tenant.findUnique({ where: { id: tenantId }, select: { id: true, deletedAt: true } });
  if (!tenant) return res.status(404).json({ error: 'Tenant not found' });
  if (!tenant.deletedAt) return res.status(409).json({ error: 'Tenant is already active' });

  const now = new Date().toISOString();
  const db = getD1DatabaseBinding();
  const results = await db.batch([
    db.prepare(`
      UPDATE tenants
      SET deleted_at = NULL,
          updated_at = ?
      WHERE id = ?
        AND deleted_at IS NOT NULL
        AND EXISTS (
          SELECT 1
          FROM profiles owner
          JOIN users account ON account.id = owner.user_id
            OR (account.email = owner.email AND account.email_verified_at IS NOT NULL)
          WHERE owner.tenant_id = tenants.id
            AND owner.role = 'admin'
            AND owner.deleted_at IS NOT NULL
        )
      RETURNING id
    `).bind(now, tenantId),
    db.prepare(`
      UPDATE profiles
      SET user_id = (
            SELECT account.id
            FROM users account
            WHERE account.id = profiles.user_id
              OR (account.email = profiles.email AND account.email_verified_at IS NOT NULL)
            ORDER BY CASE WHEN account.id = profiles.user_id THEN 0 ELSE 1 END
            LIMIT 1
          ),
          active = 1,
          deleted_at = NULL,
          refresh_token_hash = NULL,
          refresh_token_previous_hash = NULL,
          refresh_token_expires_at = NULL,
          refresh_token_tier = NULL,
          refresh_token_rotated_at = NULL
      WHERE id = (
        SELECT owner.id
        FROM profiles owner
        WHERE owner.tenant_id = ?
          AND owner.role = 'admin'
          AND owner.deleted_at IS NOT NULL
          AND EXISTS (
            SELECT 1 FROM users account
            WHERE account.id = owner.user_id
              OR (account.email = owner.email AND account.email_verified_at IS NOT NULL)
          )
        ORDER BY owner.created_at ASC, owner.id ASC
        LIMIT 1
      )
        AND EXISTS (SELECT 1 FROM tenants WHERE id = ? AND deleted_at IS NULL)
      RETURNING id
    `).bind(tenantId, tenantId),
    db.prepare(`
      INSERT INTO admin_audit_logs (
        id, admin_id, action, target_type, target_id, tenant_id, "at"
      )
      SELECT ?, ?, 'restore_tenant', 'tenant', ?, ?, ?
      WHERE changes() = 1
    `).bind(
      globalThis.crypto.randomUUID(),
      req.auth?.sub ?? 'unknown',
      tenantId,
      tenantId,
      now,
    ),
  ]);
  if ((results[0]?.meta.changes ?? 0) !== 1 || (results[1]?.meta.changes ?? 0) !== 1) {
    return res.status(409).json({
      error: 'Tenant cannot be restored because its owner login account is unavailable',
    });
  }
  const owner: unknown = results[1]?.results?.[0];
  if (!isRecord(owner) || typeof owner.id !== 'string') {
    throw new Error('Restored tenant owner profile was not returned by D1');
  }
  return res.json({ restored: true, tenant_id: tenantId, owner_profile_id: owner.id });
}));

export default router;
