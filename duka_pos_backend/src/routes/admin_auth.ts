import { Request, Response, Router } from 'express';
import crypto from 'node:crypto';
import { simpleRateLimit } from '../lib/simple_rate_limit';
import { z } from 'zod';
import { asyncHandler } from '../lib/http';
import { getD1DatabaseBinding, prisma } from '../lib/prisma';
import { prepareAdminAudit } from '../lib/admin_audit_d1';
import { parseBody } from '../lib/validation';
import { issueAccessToken } from '../lib/jwt';
import { systemAdminMiddleware } from '../middleware/auth';
import { log } from '../lib/observability';
import { revokeAccessToken } from '../lib/access_token_revocation';
import { issueAdminWebSocketTicket } from '../services/admin_ws_tickets';
import { recordAuthAuditEvent } from '../lib/auth_audit';
import { hashPassword, verifyPassword } from '../lib/password';
import {
  adminPackagePermissions,
  adminPackages,
  effectiveAdminPermissions,
  adminPermissionOptions,
  normalizeAdminPackages,
} from '../lib/admin_access_catalog';

const router = Router();
router.use((_req, res, next) => {
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('Pragma', 'no-cache');
  next();
});

function adminLoginKey(req: Request): string {
  const body = req.body as { email?: unknown };
  const email = typeof body?.email === 'string' ? body.email.trim().toLowerCase() : '';
  const address = req.get('cf-connecting-ip')?.trim() || req.ip || req.socket?.remoteAddress || 'unknown';
  return `${address}:${email}`;
}

const loginLimiter = simpleRateLimit('admin:login', { windowMs: 15 * 60 * 1000, limit: 8, standardHeaders: 'draft-7', legacyHeaders: false, keyGenerator: adminLoginKey, sharedStore: true });
const loginIpLimiter = simpleRateLimit('admin:login-ip', { windowMs: 15 * 60 * 1000, limit: 60, standardHeaders: 'draft-7', legacyHeaders: false, sharedStore: true });
const refreshLimiter = simpleRateLimit('admin:refresh', { windowMs: 15 * 60 * 1000, limit: 30, standardHeaders: 'draft-7', legacyHeaders: false, sharedStore: true });
const pinChangeLimiter = simpleRateLimit('admin:pin-change', { windowMs: 15 * 60 * 1000, limit: 8, standardHeaders: 'draft-7', legacyHeaders: false, sharedStore: true });
const permissionOptions = adminPermissionOptions;
const packageId = z.string().refine((value) => adminPackages.some((item) => item.id === value));
const loginSchema = z.object({
  email: z.string().trim().toLowerCase().email(),
  pin: z.string().regex(/^\d{6}$/).optional(),
  masterToken: z.string().min(24).max(512).optional(),
  rememberMe: z.boolean().default(false),
}).strict().superRefine((value, context) => {
  if ((value.pin === undefined) === (value.masterToken === undefined)) {
    context.addIssue({ code: 'custom', message: 'Provide either a six-digit PIN or the system administrator key' });
  }
});
const changePinSchema = z.object({
  currentPin: z.string().regex(/^\d{6}$/),
  newPin: z.string().regex(/^\d{6}$/),
}).strict().refine((value) => value.currentPin !== value.newPin, {
  path: ['newPin'],
  message: 'Choose a PIN different from your current PIN',
});
const accountCreateSchema = z.object({
  email: z.string().trim().toLowerCase().email(),
  phone: z.string().trim().max(30).optional(),
  pin: z.string().regex(/^\d{6}$/),
  department: z.string().trim().min(2).max(80),
  role: z.enum(['worker', 'manager', 'department_head', 'executive']).default('worker'),
  packages: z.array(packageId).max(adminPackages.length).default([]),
  permissions: z.array(z.enum(permissionOptions)).max(permissionOptions.length),
  canRecruit: z.boolean().default(false),
  canMintKeys: z.boolean().default(false),
  canAssignTasks: z.boolean().default(false),
  expiresInDays: z.number().int().min(1).max(365).default(30),
}).strict();
const accountUpdateSchema = z.object({
  pin: z.string().regex(/^\d{6}$/).optional(),
  role: z.enum(['worker', 'manager', 'department_head', 'executive']).optional(),
  packages: z.array(packageId).max(adminPackages.length).optional(),
  permissions: z.array(z.enum(permissionOptions)).max(permissionOptions.length).optional(),
  canRecruit: z.boolean().optional(), canMintKeys: z.boolean().optional(), canAssignTasks: z.boolean().optional(),
  expiresInDays: z.number().int().min(1).max(365).optional(),
  reactivate: z.boolean().optional(),
  revokedAt: z.null().optional(),
}).strict().refine((value) => Object.keys(value).length > 0);
const accountListQuerySchema = z.object({
  limit: z.coerce.number().int().positive().max(500).default(100),
  cursor: z.string().trim().min(1).max(120).optional(),
}).strict();

function constantTimeEqual(a: string, b: string): boolean {
  const left = crypto.createHash('sha256').update(a).digest();
  const right = crypto.createHash('sha256').update(b).digest();
  return crypto.timingSafeEqual(left, right);
}

function isPackageSubset(target: readonly string[], allowed: readonly string[]): boolean {
  return target.every((packageId) => allowed.includes(packageId));
}

async function isWithinAdminScope(
  target: { parentKeyId: string | null; department: string; packages: unknown },
  access: NonNullable<Request['adminAccess']> | undefined,
): Promise<boolean> {
  if (access?.isSuperAdmin) return true;
  if (!access?.keyId) return false;
  if (!isPackageSubset(normalizeAdminPackages(target.packages, target.department), access.packages ?? [])) return false;
  let parentId = target.parentKeyId;
  for (let depth = 0; depth < 5 && parentId; depth += 1) {
    if (parentId === access.keyId) return true;
    const parent = await prisma.adminKey.findUnique({ where: { id: parentId }, select: { parentKeyId: true, department: true, packages: true } });
    if (!parent || !isPackageSubset(normalizeAdminPackages(parent.packages, parent.department), access.packages ?? [])) return false;
    parentId = parent.parentKeyId;
  }
  return false;
}

const ADMIN_LOCKOUT_MAX_ATTEMPTS = 5;
const ADMIN_LOCKOUT_MS = 15 * 60 * 1000;
const DUMMY_ADMIN_PASSWORD_HASH = '$2a$12$' + 'a'.repeat(53);

type AdminLockoutState = { count: number; lockedUntil: number };

async function readAdminLockout(email: string): Promise<AdminLockoutState | null> {
  const key = `admin_lockout:${email.toLowerCase()}`;
  try {
    const row = await prisma.systemSettings.findUnique({ where: { key } });
    if (!row?.value) return null;
    const parsed = JSON.parse(row.value) as Partial<AdminLockoutState>;
    if (typeof parsed.count !== 'number' || typeof parsed.lockedUntil !== 'number') return null;
    return { count: parsed.count, lockedUntil: parsed.lockedUntil };
  } catch {
    return null;
  }
}

async function writeAdminLockout(email: string, state: AdminLockoutState): Promise<void> {
  const key = `admin_lockout:${email.toLowerCase()}`;
  const value = JSON.stringify(state);
  try {
    await prisma.systemSettings.upsert({
      where: { key },
      update: { value },
      create: { key, value, description: 'Durable admin login lockout state' },
    });
  } catch {
    // Best-effort: lockout enforcement still benefits from in-request checks and AdminKey DB lockout.
  }
}

async function clearAdminLockout(email: string): Promise<void> {
  const key = `admin_lockout:${email.toLowerCase()}`;
  try {
    await prisma.systemSettings.deleteMany({ where: { key } });
  } catch {
    // Best-effort.
  }
}

router.post('/login', loginIpLimiter, loginLimiter, asyncHandler(async (req: Request, res: Response) => {
  const input = parseBody(loginSchema, req.body);
  const failureKey = (input.email || '').toLowerCase();
  const failureState = await readAdminLockout(failureKey);
  if (failureState && failureState.lockedUntil > Date.now()) {
    await recordAuthAuditEvent({ eventType: 'admin_login_locked', actorType: 'admin', outcome: 'failure', reason: 'account_locked', email: input.email, ip: req.ip, requestId: req.requestId, userAgent: req.header('user-agent') || undefined });
    return res.status(429).json({ error: 'Account locked. Try again later.', code: 'ADMIN_LOCKED' });
  }
  const superEmail = (process.env.SYSTEM_ADMIN_EMAIL ?? 'brian@nerva.co.ke').trim().toLowerCase();
  const masterToken = process.env.SYSTEM_ADMIN_TOKEN;
  const registerFailure = async () => {
    const prev = await readAdminLockout(failureKey);
    const count = (prev?.count ?? 0) + 1;
    await writeAdminLockout(failureKey, {
      count,
      lockedUntil: count >= ADMIN_LOCKOUT_MAX_ATTEMPTS ? Date.now() + ADMIN_LOCKOUT_MS : 0,
    });
  };

  if (input.masterToken !== undefined) {
    if (input.email === superEmail && masterToken && constantTimeEqual(input.masterToken, masterToken)) {
      await clearAdminLockout(failureKey);
      const { token, expiresIn } = issueAccessToken({
        userId: 'super-admin',
        email: superEmail,
        emailVerified: true,
        tier: 'admin',
        rememberMe: input.rememberMe,
      });
      log('info', 'admin.auth.login', { subject: 'super-admin' });
      await recordAuthAuditEvent({ eventType: 'admin_login_success', actorType: 'super_admin', outcome: 'success', email: superEmail, ip: req.ip, requestId: req.requestId, userAgent: req.header('user-agent') || undefined });
      res.setHeader('cache-control', 'no-store');
      return res.json({ access_token: token, token_type: 'Bearer', expires_in: expiresIn, email: superEmail, role: 'super_admin' });
    }
    await registerFailure();
    await recordAuthAuditEvent({ eventType: 'admin_login_failure', actorType: 'super_admin', outcome: 'failure', reason: 'invalid_credentials', email: input.email, ip: req.ip, requestId: req.requestId, userAgent: req.header('user-agent') || undefined });
    return res.status(401).json({ error: 'Invalid administrator credentials' });
  }

  const accounts = await prisma.adminKey.findMany({
    where: { email: input.email },
    select: { id: true, email: true, passwordHash: true, revokedAt: true, expiresAt: true },
  });
  const account = accounts.length === 1 ? accounts[0] : null;
  const pinValid = await verifyPassword(input.pin ?? '', account?.passwordHash ?? DUMMY_ADMIN_PASSWORD_HASH);
  if (!account || !pinValid) {
    await registerFailure();
    await recordAuthAuditEvent({ eventType: 'admin_login_failure', actorType: 'admin', outcome: 'failure', reason: 'invalid_credentials', email: input.email, ip: req.ip, requestId: req.requestId, userAgent: req.header('user-agent') || undefined });
    return res.status(401).json({ error: 'Invalid administrator credentials' });
  }

  const now = new Date();
  if (account.revokedAt || account.expiresAt <= now) {
    await recordAuthAuditEvent({ eventType: 'admin_login_failure', actorType: 'admin', actorId: `admin:${account.id}`, outcome: 'failure', reason: 'admin_access_not_active', email: input.email, ip: req.ip, requestId: req.requestId, userAgent: req.header('user-agent') || undefined });
    return res.status(403).json({ error: 'Administrator access is no longer active', code: 'ADMIN_ACCESS_REQUIRED' });
  }
  const activated = await prisma.adminKey.updateMany({
    where: { id: account.id, revokedAt: null, expiresAt: { gt: now } },
    data: { usedAt: now },
  });
  if (activated.count !== 1) {
    await recordAuthAuditEvent({ eventType: 'admin_login_failure', actorType: 'admin', actorId: `admin:${account.id}`, outcome: 'failure', reason: 'admin_access_not_active', email: input.email, ip: req.ip, requestId: req.requestId, userAgent: req.header('user-agent') || undefined });
    return res.status(403).json({ error: 'Administrator access is no longer active', code: 'ADMIN_ACCESS_REQUIRED' });
  }

  await clearAdminLockout(failureKey);
  const { token, expiresIn } = issueAccessToken({
    userId: `admin:${account.id}`,
    email: account.email,
    emailVerified: true,
    tier: 'admin',
    rememberMe: input.rememberMe,
  });
  log('info', 'admin.auth.login', { subject: `admin:${account.id}` });
  await recordAuthAuditEvent({ eventType: 'admin_login_success', actorType: 'admin', actorId: `admin:${account.id}`, outcome: 'success', email: account.email, ip: req.ip, requestId: req.requestId, userAgent: req.header('user-agent') || undefined });
  res.setHeader('cache-control', 'no-store');
  return res.json({ status: 'logged_in', access_token: token, token_type: 'Bearer', expires_in: expiresIn, email: account.email, role: 'department_admin' });
}));

router.post('/refresh', refreshLimiter, systemAdminMiddleware, asyncHandler(async (req: Request, res: Response) => {
  const auth = req.auth;
  if (!auth || auth.token_use !== 'admin' || typeof auth.sub !== 'string' || typeof auth.email !== 'string') {
    return res.status(401).json({ error: 'Active administrator session required' });
  }
  if (typeof auth.jti !== 'string' || typeof auth.exp !== 'number') {
    return res.status(401).json({ error: 'Active administrator session required' });
  }
  await revokeAccessToken(auth.jti, auth.exp);
  const { token, expiresIn } = issueAccessToken({
    userId: auth.sub,
    email: auth.email,
    emailVerified: auth.email_verified === true,
    tier: 'admin',
    rememberMe: auth.remembered === true,
  });
  await recordAuthAuditEvent({ eventType: 'admin_refresh_success', actorType: 'admin', actorId: auth.sub, outcome: 'success', email: auth.email, ip: req.ip, requestId: req.requestId, userAgent: req.header('user-agent') || undefined });
  res.setHeader('cache-control', 'no-store');
  return res.json({ access_token: token, token_type: 'Bearer', expires_in: expiresIn });
}));

router.post('/logout', systemAdminMiddleware, asyncHandler(async (req: Request, res: Response) => {
  const auth = req.auth;
  if (!auth || typeof auth.jti !== 'string' || typeof auth.exp !== 'number') {
    return res.status(401).json({ error: 'Active administrator session required' });
  }
  await revokeAccessToken(auth.jti, auth.exp);
  await recordAuthAuditEvent({
    eventType: 'admin_logout',
    actorType: auth.sub === 'super-admin' ? 'super_admin' : 'admin',
    actorId: auth.sub,
    outcome: 'success',
    email: typeof auth.email === 'string' ? auth.email : undefined,
    ip: req.ip,
    requestId: req.requestId,
    userAgent: req.header('user-agent') || undefined,
  });
  return res.json({ status: 'logged_out' });
}));

router.get('/session', systemAdminMiddleware, (req, res) => res.json({
  email: req.auth?.email,
  role: req.adminAccess?.isSuperAdmin ? 'super_admin' : 'department_admin',
  department: req.adminAccess?.department,
  packages: req.adminAccess?.isSuperAdmin ? adminPackages.map((item) => item.id) : req.adminAccess?.packages ?? [],
  permissions: req.adminAccess?.isSuperAdmin ? permissionOptions : req.adminAccess?.permissions ?? [],
  canRecruit: req.adminAccess?.canRecruit ?? false,
  canMintKeys: req.adminAccess?.canMintKeys ?? false,
  canAssignTasks: req.adminAccess?.canAssignTasks ?? false,
}));

router.post('/change-pin', pinChangeLimiter, systemAdminMiddleware, asyncHandler(async (req: Request, res: Response) => {
  const input = parseBody(changePinSchema, req.body);
  const access = req.adminAccess;
  const subject = req.auth?.sub;
  const email = req.auth?.email;
  if (!access || access.isSuperAdmin || !access.keyId || !subject || !email) {
    return res.status(403).json({ error: 'PIN changes are available only to signed-in department administrators' });
  }

  const account = await prisma.adminKey.findUnique({
    where: { id: access.keyId },
    select: { id: true, email: true, passwordHash: true, revokedAt: true, expiresAt: true },
  });
  const now = new Date();
  if (!account || account.email !== email || account.revokedAt || account.expiresAt <= now) {
    return res.status(403).json({ error: 'Administrator access is no longer active' });
  }

  const currentPinMatches = await verifyPassword(
    input.currentPin,
    account.passwordHash ?? DUMMY_ADMIN_PASSWORD_HASH,
  );
  if (!account.passwordHash || !currentPinMatches) {
    await recordAuthAuditEvent({
      eventType: 'admin_pin_change_failure',
      actorType: 'admin',
      actorId: subject,
      outcome: 'failure',
      reason: 'invalid_current_pin',
      email,
      ip: req.ip,
      requestId: req.requestId,
      userAgent: req.header('user-agent') || undefined,
    });
    return res.status(401).json({ error: 'Current PIN is incorrect', code: 'INVALID_CURRENT_PIN' });
  }

  const passwordHash = await hashPassword(input.newPin);
  const db = getD1DatabaseBinding();
  const results = await db.batch([
    db.prepare(`
      UPDATE admin_keys SET password_hash = ?
      WHERE id = ? AND password_hash = ? AND revoked_at IS NULL AND expires_at > ?
    `).bind(passwordHash, account.id, account.passwordHash, now.toISOString()),
    prepareAdminAudit({
      adminId: subject,
      action: 'admin_pin_changed',
      targetType: 'admin_account',
      targetId: account.id,
      onlyAfterSuccessfulWrite: true,
    }, db),
  ]);
  if ((results[0]?.meta.changes ?? 0) !== 1) {
    return res.status(409).json({ error: 'Administrator PIN changed elsewhere; sign in again' });
  }
  if ((results[1]?.meta.changes ?? 0) !== 1) {
    throw new Error('Administrator PIN change could not be audited');
  }

  log('info', 'admin.auth.pin_changed', { subject });
  await recordAuthAuditEvent({
    eventType: 'admin_pin_changed',
    actorType: 'admin',
    actorId: subject,
    outcome: 'success',
    email,
    ip: req.ip,
    requestId: req.requestId,
    userAgent: req.header('user-agent') || undefined,
  });
  res.setHeader('cache-control', 'no-store');
  return res.json({ changed: true });
}));

router.post('/ws-ticket', systemAdminMiddleware, asyncHandler(async (req: Request, res: Response) => {
  const isSuperAdmin = req.adminAccess?.isSuperAdmin ?? false;
  const permissions = isSuperAdmin
    ? [...permissionOptions]
    : req.adminAccess?.permissions ?? [];
  const ticket = issueAdminWebSocketTicket({ isSuperAdmin, permissions });
  await recordAuthAuditEvent({ eventType: 'admin_ws_ticket_issued', actorType: 'admin', actorId: typeof req.auth?.sub === 'string' ? req.auth.sub : undefined, outcome: 'success', email: typeof req.auth?.email === 'string' ? req.auth.email : undefined, ip: req.ip, requestId: req.requestId, userAgent: req.header('user-agent') || undefined });
  return res.json({ ticket, expiresIn: 30, isSuperAdmin, permissions });
}));

router.get('/access-catalog', systemAdminMiddleware, (req, res) => {
  const access = req.adminAccess;
  return res.json({
    packages: adminPackages,
    permissions: permissionOptions,
    assignablePackageIds: access?.isSuperAdmin ? adminPackages.map((item) => item.id) : access?.packages ?? [],
    assignablePermissions: access?.isSuperAdmin ? permissionOptions : access?.permissions ?? [],
  });
});

router.get('/accounts', systemAdminMiddleware, asyncHandler(async (req, res) => {
  const { limit, cursor } = parseBody(accountListQuerySchema, req.query);
  const access = req.adminAccess;
  let ids: string[] | undefined;
  if (!access?.isSuperAdmin && access?.keyId) {
    let frontier = [access.keyId];
    ids = [];
    for (let depth = 0; depth < 4 && frontier.length; depth += 1) {
      const children = await prisma.adminKey.findMany({ where: { parentKeyId: { in: frontier } }, select: { id: true, department: true, packages: true } });
      frontier = children
        .filter((child) => isPackageSubset(normalizeAdminPackages(child.packages, child.department), access.packages ?? []))
        .map((child) => child.id);
      ids.push(...frontier);
    }
  }
  const found = ids && !ids.length ? [] : await prisma.adminKey.findMany({
    where: ids ? { id: { in: ids } } : {},
    select: { id: true, passwordHash: true, department: true, role: true, packages: true, permissions: true, canRecruit: true, canMintKeys: true, canAssignTasks: true, parentKeyId: true, parent: { select: { id: true, department: true, role: true } }, createdBy: true, createdAt: true, usedAt: true, expiresAt: true, revokedAt: true },
    orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
    ...(cursor ? { cursor: { id: cursor }, skip: 1 } : {}),
    take: limit + 1,
  });
  const hasMore = found.length > limit;
  const accounts = hasMore ? found.slice(0, limit) : found;
  res.json({ accounts: accounts.map((account) => {
    const packages = normalizeAdminPackages(account.packages, account.department);
    const storedPermissions = Array.isArray(account.permissions) ? account.permissions.filter((permission): permission is string => typeof permission === 'string') : [];
    return {
      id: account.id,
      department: account.department,
      role: account.role,
      packages,
      permissions: effectiveAdminPermissions(packages, storedPermissions),
      canRecruit: account.canRecruit,
      canMintKeys: account.canMintKeys,
      canAssignTasks: account.canAssignTasks,
      parentKeyId: account.parentKeyId,
      parent: account.parent,
      createdBy: account.createdBy,
      createdAt: account.createdAt,
      usedAt: account.usedAt,
      expiresAt: account.expiresAt,
      revokedAt: account.revokedAt,
      hasPin: Boolean(account.passwordHash),
    };
  }), nextCursor: hasMore ? accounts[accounts.length - 1]?.id ?? null : null });
}));

router.post('/accounts', systemAdminMiddleware, asyncHandler(async (req: Request, res: Response) => {
  const input = parseBody(accountCreateSchema, req.body);
  const access = req.adminAccess;
  const existing = await prisma.adminKey.findFirst({ where: { email: input.email }, select: { id: true } });
  if (existing) return res.status(409).json({ error: 'An administrator account already exists for this email' });
  const packages = normalizeAdminPackages(input.packages, input.department);
  const permissions = [...new Set([...adminPackagePermissions(packages), ...input.permissions])];
  if (!access?.isSuperAdmin) {
    const roleRank: Record<string, number> = { worker: 0, manager: 1, department_head: 2, executive: 3 };
    const caller = await prisma.adminKey.findUnique({ where: { id: access?.keyId ?? '' }, select: { role: true } });
    if (!access?.canMintKeys || !access?.canRecruit || input.department !== access.department ||
        roleRank[input.role] >= roleRank[caller?.role ?? 'worker'] ||
        !isPackageSubset(packages, access.packages ?? []) ||
        input.canMintKeys && !access.canMintKeys || input.canRecruit && !access.canRecruit ||
        input.canAssignTasks && !access.canAssignTasks || permissions.some((p: string) => !access.permissions.includes(p))) {
      return res.status(403).json({ error: 'Requested account exceeds your department permissions' });
    }
  }
  const passwordHash = await hashPassword(input.pin);
  const expiresAt = new Date(Date.now() + input.expiresInDays * 86400000);
  const accountId = crypto.randomUUID();
  const db = getD1DatabaseBinding();
  const results = await db.batch([
    db.prepare(`
      INSERT INTO admin_keys (
        id, email, phone, password_hash, created_by, created_at, expires_at,
        department, role, packages, permissions, can_recruit, can_mint_keys,
        can_assign_tasks, parent_key_id
      )
      SELECT ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?
      WHERE NOT EXISTS (SELECT 1 FROM admin_keys WHERE email = ?)
    `).bind(
      accountId,
      input.email,
      input.phone ?? '',
      passwordHash,
      req.auth?.sub ?? 'unknown',
      new Date().toISOString(),
      expiresAt.toISOString(),
      input.department,
      input.role,
      JSON.stringify(packages),
      JSON.stringify(permissions),
      input.canRecruit ? 1 : 0,
      input.canMintKeys ? 1 : 0,
      input.canAssignTasks ? 1 : 0,
      access?.keyId ?? null,
      input.email,
    ),
    prepareAdminAudit({
      adminId: req.auth?.sub ?? 'unknown',
      action: 'admin_account_created',
      targetType: 'admin_account',
      targetId: accountId,
      onlyAfterSuccessfulWrite: true,
    }, db),
  ]);
  if ((results[0]?.meta.changes ?? 0) === 0) {
    return res.status(409).json({ error: 'An administrator account already exists for this email' });
  }
  if ((results[0]?.meta.changes ?? 0) !== 1 ||
      (results[1]?.meta.changes ?? 0) !== 1) {
    throw new Error('Administrator account could not be created');
  }
  const account = {
    id: accountId,
    department: input.department,
    role: input.role,
    packages,
    permissions,
    canRecruit: input.canRecruit,
    canMintKeys: input.canMintKeys,
    canAssignTasks: input.canAssignTasks,
  };
  log('info', 'admin.account.created', { accountId: account.id, createdBy: req.auth?.sub, department: account.department });
  await recordAuthAuditEvent({ eventType: 'admin_account_created', actorType: 'admin', actorId: req.auth?.sub ?? undefined, outcome: 'success', email: input.email, ip: req.ip, requestId: req.requestId, userAgent: req.header('user-agent') || undefined });
  res.status(201).json({ hasPin: true, ...account, expiresAt });
}));

router.patch('/accounts/:id', systemAdminMiddleware, asyncHandler(async (req: Request, res: Response) => {
  const input = parseBody(accountUpdateSchema, req.body);
  const access = req.adminAccess;
  const target = await prisma.adminKey.findUnique({ where: { id: req.params.id as string } });
  if (!target) return res.status(404).json({ error: 'Administrator account not found' });
  if (!access) return res.status(403).json({ error: 'Administrator access is unavailable' });
  if (!access.isSuperAdmin) {
    const caller = await prisma.adminKey.findUnique({ where: { id: access?.keyId ?? '' }, select: { role: true } });
    const rank: Record<string, number> = { worker: 0, manager: 1, department_head: 2, executive: 3 };
    const nextRole = input.role ?? target.role;
    const existingPackages = normalizeAdminPackages(target.packages, target.department);
    const nextPackages = input.packages ? normalizeAdminPackages(input.packages, target.department) : existingPackages;
    const existingPermissions = Array.isArray(target.permissions) ? target.permissions.filter((p): p is string => typeof p === 'string') : [];
    const existingPackagePermissions = new Set<string>(adminPackagePermissions(existingPackages));
    const existingAdditionalPermissions = existingPermissions.filter((permission) => !existingPackagePermissions.has(permission));
    const nextPermissions = [...new Set([
      ...adminPackagePermissions(nextPackages),
      ...(input.permissions ?? existingAdditionalPermissions),
    ])];
    if (!await isWithinAdminScope(target, access) || target.parentKeyId === null ||
        rank[nextRole] >= rank[caller?.role ?? 'worker'] ||
        !isPackageSubset(nextPackages, access.packages ?? []) ||
        input.canMintKeys === true && !access.canMintKeys ||
        input.canRecruit === true && !access.canRecruit ||
        input.canAssignTasks === true && !access.canAssignTasks ||
        nextPermissions.some((permission) => !access.permissions.includes(permission))) {
      return res.status(403).json({ error: 'Requested access exceeds your department permissions' });
    }
  }
  const changes: string[] = [];
  const bindings: unknown[] = [];
  const existingPackages = normalizeAdminPackages(target.packages, target.department);
  const nextPackages = input.packages ? normalizeAdminPackages(input.packages, target.department) : existingPackages;
  const existingPermissions = Array.isArray(target.permissions) ? target.permissions.filter((p): p is string => typeof p === 'string') : [];
  const existingPackagePermissions = new Set<string>(adminPackagePermissions(existingPackages));
  const existingAdditionalPermissions = existingPermissions.filter((permission) => !existingPackagePermissions.has(permission));
  const nextPermissions = [...new Set([
    ...adminPackagePermissions(nextPackages),
    ...(input.permissions ?? existingAdditionalPermissions),
  ])];
  if (input.packages !== undefined) { changes.push('packages = ?'); bindings.push(JSON.stringify(nextPackages)); }
  if (input.role !== undefined) { changes.push('role = ?'); bindings.push(input.role); }
  if (input.permissions !== undefined || input.packages !== undefined) { changes.push('permissions = ?'); bindings.push(JSON.stringify(nextPermissions)); }
  if (input.canRecruit !== undefined) { changes.push('can_recruit = ?'); bindings.push(input.canRecruit ? 1 : 0); }
  if (input.canMintKeys !== undefined) { changes.push('can_mint_keys = ?'); bindings.push(input.canMintKeys ? 1 : 0); }
  if (input.canAssignTasks !== undefined) { changes.push('can_assign_tasks = ?'); bindings.push(input.canAssignTasks ? 1 : 0); }
  if (input.pin !== undefined) { changes.push('password_hash = ?'); bindings.push(await hashPassword(input.pin)); }
  if (input.expiresInDays !== undefined) {
    changes.push('expires_at = ?');
    bindings.push(new Date(Date.now() + input.expiresInDays * 86400000).toISOString());
  }
  if (input.reactivate || input.revokedAt === null) {
    changes.push('revoked_at = ?');
    bindings.push(null);
  }
  const db = getD1DatabaseBinding();
  const statements: Array<ReturnType<typeof db.prepare>> = [];
  if (changes.length) {
    statements.push(db.prepare(`UPDATE admin_keys SET ${changes.join(', ')} WHERE id = ?`).bind(...bindings, target.id));
  }
  const results = await db.batch([
    ...statements,
    prepareAdminAudit({
      adminId: req.auth?.sub ?? 'unknown',
      action: 'admin_access_updated',
      targetType: 'admin_account',
      targetId: target.id,
      onlyAfterSuccessfulWrite: true,
    }, db),
  ]);
  if (!statements.length || (results[statements.length - 1]?.meta.changes ?? 0) !== 1) throw new Error('Administrator account could not be updated');
  const updated = await prisma.adminKey.findUnique({ where: { id: target.id }, select: { id: true, email: true, department: true, role: true, packages: true, permissions: true, canRecruit: true, canMintKeys: true, canAssignTasks: true, expiresAt: true, revokedAt: true } });
  if (!updated) throw new Error('Updated administrator account could not be reloaded');
  log('info', 'admin.account.permissions_updated', { accountId: updated.id, updatedBy: req.auth?.sub });
  await recordAuthAuditEvent({ eventType: 'admin_account_updated', actorType: 'admin', actorId: req.auth?.sub ?? undefined, outcome: 'success', email: updated.email, ip: req.ip, requestId: req.requestId, userAgent: req.header('user-agent') || undefined });
  const updatedPackages = normalizeAdminPackages(updated.packages, updated.department);
  const updatedPermissions = Array.isArray(updated.permissions) ? updated.permissions.filter((permission): permission is string => typeof permission === 'string') : [];
  res.json({ account: {
    id: updated.id,
    department: updated.department,
    role: updated.role,
    packages: updatedPackages,
    permissions: effectiveAdminPermissions(updatedPackages, updatedPermissions),
    canRecruit: updated.canRecruit,
    canMintKeys: updated.canMintKeys,
    canAssignTasks: updated.canAssignTasks,
    expiresAt: updated.expiresAt,
    revokedAt: updated.revokedAt,
  } });
}));

router.post('/accounts/:id/revoke', systemAdminMiddleware, asyncHandler(async (req: Request, res: Response) => {
  const access = req.adminAccess;
  const target = await prisma.adminKey.findUnique({ where: { id: req.params.id as string } });
  if (!target) return res.status(404).json({ error: 'Administrator account not found' });
  if (!await isWithinAdminScope(target, access)) return res.status(403).json({ error: 'Account is outside your management scope' });
  const descendants: string[] = [target.id];
  let frontier = [target.id];
  for (let depth = 0; depth < 4 && frontier.length; depth += 1) {
    const children = await prisma.adminKey.findMany({ where: { parentKeyId: { in: frontier } }, select: { id: true } });
    frontier = children.map((child) => child.id);
    descendants.push(...frontier);
  }
  const revokedAt = new Date();
  const db = getD1DatabaseBinding();
  await db.batch([
    db.prepare(`
      UPDATE admin_keys SET revoked_at = ?
      WHERE revoked_at IS NULL
        AND id IN (SELECT value FROM json_each(?))
    `).bind(revokedAt.toISOString(), JSON.stringify(descendants)),
    prepareAdminAudit({
      adminId: req.auth?.sub ?? 'unknown',
      action: 'admin_access_revoked',
      targetType: 'admin_account',
      targetId: target.id,
    }, db),
  ]);
  const account = { id: target.id, revokedAt };
  log('info', 'admin.account.revoked', { accountId: account.id, revokedBy: req.auth?.sub });
  await recordAuthAuditEvent({ eventType: 'admin_account_revoked', actorType: 'admin', actorId: req.auth?.sub ?? undefined, outcome: 'success', email: target.email, ip: req.ip, requestId: req.requestId, userAgent: req.header('user-agent') || undefined });
  res.json({ account });
}));

router.post(['/accounts/:id/reactivate', '/accounts/:id/restore', '/accounts/:id/unrevoke', '/accounts/:id/activate'], systemAdminMiddleware, asyncHandler(async (req: Request, res: Response) => {
  const access = req.adminAccess;
  const target = await prisma.adminKey.findUnique({ where: { id: req.params.id as string } });
  if (!target) return res.status(404).json({ error: 'Administrator account not found' });
  if (!access) return res.status(403).json({ error: 'Administrator access is unavailable' });
  if (!access.isSuperAdmin) {
    if (!(await isWithinAdminScope(target, access))) {
      return res.status(403).json({ error: 'Account is outside your management scope' });
    }
  }
  const db = getD1DatabaseBinding();
  const results = await db.batch([
    db.prepare(`UPDATE admin_keys SET revoked_at = NULL WHERE id = ?`).bind(target.id),
    prepareAdminAudit({
      adminId: req.auth?.sub ?? 'unknown',
      action: 'admin_access_reactivated',
      targetType: 'admin_account',
      targetId: target.id,
      onlyAfterSuccessfulWrite: true,
    }, db),
  ]);
  if ((results[0]?.meta.changes ?? 0) < 1) throw new Error('Administrator account could not be reactivated');
  const updated = await prisma.adminKey.findUnique({ where: { id: target.id }, select: { id: true, department: true, role: true, packages: true, permissions: true, canRecruit: true, canMintKeys: true, canAssignTasks: true, parentKeyId: true, parent: { select: { id: true, department: true, role: true } }, createdBy: true, createdAt: true, usedAt: true, expiresAt: true, revokedAt: true } });
  if (!updated) throw new Error('Reactivated administrator account could not be reloaded');
  log('info', 'admin.account.reactivated', { accountId: updated.id, reactivatedBy: req.auth?.sub });
  await recordAuthAuditEvent({ eventType: 'admin_account_reactivated', actorType: 'admin', actorId: req.auth?.sub ?? undefined, outcome: 'success', ip: req.ip, requestId: req.requestId, userAgent: req.header('user-agent') || undefined });
  const packages = normalizeAdminPackages(updated.packages, updated.department);
  const storedPermissions = Array.isArray(updated.permissions) ? updated.permissions.filter((permission): permission is string => typeof permission === 'string') : [];
  res.json({ account: { ...updated, packages, permissions: effectiveAdminPermissions(packages, storedPermissions), revokedAt: null } });
}));

router.post('/accounts/:id/action', systemAdminMiddleware, asyncHandler(async (req: Request, res: Response) => {
  const action = typeof req.body?.action === 'string' ? req.body.action : '';
  if (!['reactivate', 'restore', 'unrevoke', 'activate'].includes(action)) {
    return res.status(400).json({ error: 'Unsupported account action' });
  }
  const access = req.adminAccess;
  const target = await prisma.adminKey.findUnique({ where: { id: req.params.id as string } });
  if (!target) return res.status(404).json({ error: 'Administrator account not found' });
  if (!access) return res.status(403).json({ error: 'Administrator access is unavailable' });
  if (!access.isSuperAdmin && !(await isWithinAdminScope(target, access))) {
    return res.status(403).json({ error: 'Account is outside your management scope' });
  }
  const db = getD1DatabaseBinding();
  await db.batch([
    db.prepare(`UPDATE admin_keys SET revoked_at = NULL WHERE id = ?`).bind(target.id),
    prepareAdminAudit({ adminId: req.auth?.sub ?? 'unknown', action: 'admin_access_reactivated', targetType: 'admin_account', targetId: target.id, onlyAfterSuccessfulWrite: true }, db),
  ]);
  const updated = await prisma.adminKey.findUnique({ where: { id: target.id }, select: { id: true, department: true, role: true, packages: true, permissions: true, canRecruit: true, canMintKeys: true, canAssignTasks: true, parentKeyId: true, parent: { select: { id: true, department: true, role: true } }, createdBy: true, createdAt: true, usedAt: true, expiresAt: true, revokedAt: true } });
  if (!updated) throw new Error('Reactivated administrator account could not be reloaded');
  const packages = normalizeAdminPackages(updated.packages, updated.department);
  const storedPermissions = Array.isArray(updated.permissions) ? updated.permissions.filter((permission): permission is string => typeof permission === 'string') : [];
  res.json({ account: { ...updated, packages, permissions: effectiveAdminPermissions(packages, storedPermissions), revokedAt: null } });
}));

router.delete('/accounts/:id', systemAdminMiddleware, asyncHandler(async (req: Request, res: Response) => {
  const access = req.adminAccess;
  const target = await prisma.adminKey.findUnique({ where: { id: req.params.id as string } });
  if (!target) return res.status(404).json({ error: 'Administrator account not found' });
  if (!access) return res.status(403).json({ error: 'Administrator access is unavailable' });
  if (!access.isSuperAdmin) {
    if (!(await isWithinAdminScope(target, access))) {
      return res.status(403).json({ error: 'Account is outside your management scope' });
    }
  }
  const db = getD1DatabaseBinding();
  const results = await db.batch([
    db.prepare(`DELETE FROM admin_keys WHERE id = ?`).bind(target.id),
    prepareAdminAudit({
      adminId: req.auth?.sub ?? 'unknown',
      action: 'admin_access_deleted',
      targetType: 'admin_account',
      targetId: target.id,
      onlyAfterSuccessfulWrite: true,
    }, db),
  ]);
  if ((results[0]?.meta.changes ?? 0) !== 1) {
    return res.status(404).json({ error: 'Administrator account not found' });
  }
  log('info', 'admin.account.deleted', { accountId: target.id, deletedBy: req.auth?.sub });
  await recordAuthAuditEvent({ eventType: 'admin_account_deleted', actorType: 'admin', actorId: req.auth?.sub ?? undefined, outcome: 'success', email: target.email, ip: req.ip, requestId: req.requestId, userAgent: req.header('user-agent') || undefined });
  return res.json({ deleted: true, id: target.id, account_id: target.id });
}));

export default router;
