/**
 * Authentication middleware for Duka POS backend.
 *
 * Verifies self-hosted JWT access tokens (HS256), loads the caller's
 * profiles from the database, and attaches `{ id, tenantId, role, name }`
 * to `req.user`. Device-tier tokens are restricted to catalogue/report
 * routes.
 */
import express from 'express';
import { prisma } from '../lib/prisma';
import { verifyAccessToken } from '../lib/jwt';
import { resolveActiveStaffSession } from '../lib/staff_session';
import { tenantEntitlement } from '../lib/entitlements';
import { effectiveAdminPermissions, normalizeAdminPackages } from '../lib/admin_access_catalog';
import { isAccessTokenRevoked } from '../lib/access_token_revocation';
import { getAuthJwtSecrets } from '../lib/auth_secret';

declare global {
  namespace Express {
    interface Request {
      auth?: {
        sub: string;
        email?: string;
        email_verified?: boolean;
        token_use?: string;
        remembered?: boolean;
        jti?: string;
        exp?: number;
        [key: string]: unknown;
      };
      user?: {
        id: string;
        tenantId: string;
        role: string;
        name: string;
      };
      requestId?: string;
      adminAccess?: {
        isSuperAdmin: boolean;
        permissions: string[];
        packages: string[];
        department: string;
        canRecruit: boolean;
        canMintKeys: boolean;
        canAssignTasks: boolean;
        keyId: string | null;
      };
    }
  }
}

getAuthJwtSecrets();

// ---------------------------------------------------------------------------
// Auth middleware: verify JWT, load profiles, attach req.user
// ---------------------------------------------------------------------------

export const authMiddleware = async (req: express.Request, res: express.Response, next: express.NextFunction): Promise<any> => {
  // `authMiddleware` is mounted once at `/api` and some route modules also
  // apply it locally. `req.path` therefore changes from
  // `/tenant/staff/authenticate` to `/staff/authenticate` on the second pass;
  // use the normalized original URL so the bootstrap exception remains
  // equally narrow at both layers.
  const normalizedOriginalPath = req.originalUrl
    .split('?')[0]
    .replace(/^\/api(?=\/)/, '');
  // Admin auth is a separate credential domain from shop profiles.
  if (normalizedOriginalPath === '/admin/auth/login') return next();
  // Public paths.
  if (req.method === 'GET' && req.path.startsWith('/etims/verify/')) return next();
  if (req.method === 'GET' && req.path.startsWith('/receipt-links/')) return next();
  if (req.method === 'GET' && req.path.startsWith('/health')) return next();
  if (req.method === 'GET' && req.path.startsWith('/ready')) return next();

  // Staff PIN authentication is the bootstrap path for a fresh till. It
  // cannot require the app bearer token that staff are trying to obtain; the
  // selected tenant ID scopes the request and the staff route verifies the
  // username/PIN against that tenant. Keep the exception narrow.
  if (
    req.method === 'POST' &&
    normalizedOriginalPath === '/tenant/staff/authenticate' &&
    Boolean(req.header('x-tenant-id')?.trim())
  ) {
    return next();
  }

  const authorization = req.header('authorization');
  const token = authorization?.match(/^Bearer\s+(.+)$/i)?.[1]?.trim();
  if (!token) {
    const err: any = new Error('Missing bearer token');
    err.status = 401;
    return next(err);
  }
  if (
    req.method === 'POST' &&
    (normalizedOriginalPath === '/tenant/staff/self-pin' ||
      normalizedOriginalPath === '/tenant/security-events')
  ) {
    const tenantId = req.header('x-tenant-id');
    const activeStaff = tenantId ? await resolveActiveStaffSession(token, tenantId, prisma) : null;
    if (!activeStaff) {
      const err: any = new Error('Invalid or expired staff session');
      err.status = 401;
      return next(err);
    }
    const { claims: staffClaims } = activeStaff;
    const profile = await prisma.profile.findFirst({
      where: { id: staffClaims.profileId, tenantId: staffClaims.tenantId, active: true, deletedAt: null },
      select: { id: true, tenantId: true, role: true, name: true, pinCredentialVersion: true },
    });
    if (!profile) {
      const err: any = new Error('Invalid or expired staff session');
      err.status = 401;
      return next(err);
    }
    if (typeof staffClaims.pin_cv === 'number' && staffClaims.pin_cv !== (profile.pinCredentialVersion ?? 0)) {
      const err: any = new Error('Staff session revoked');
      err.status = 401;
      return next(err);
    }
    req.auth = {
      sub: staffClaims.sub,
      token_use: 'staff',
      jti: staffClaims.jti,
      deviceId: staffClaims.deviceId,
    };
    req.user = { id: profile.id, tenantId: profile.tenantId, role: profile.role, name: profile.name };
    return next();
  }
  const claims = verifyAccessToken(token);
  if (!claims) {
    const err: any = new Error('Invalid or expired token');
    err.status = 401;
    return next(err);
  }
  if (await isAccessTokenRevoked(claims.jti)) {
    const err: any = new Error('Invalid or expired token');
    err.status = 401;
    return next(err);
  }
  req.auth = {
    sub: claims.sub,
    email: claims.email,
    email_verified: claims.email_verified,
    token_use: claims.token_use,
    jti: claims.jti,
    exp: claims.exp,
  };

  if (claims.token_use === 'admin') {
    if (normalizedOriginalPath.startsWith('/admin/') || normalizedOriginalPath.startsWith('/system/')) {
      return res.status(404).json({
        error: 'Administrator route not found',
        code: 'ADMIN_ROUTE_NOT_FOUND',
        requestId: req.requestId,
      });
    }
    return res.status(403).json({
      error: 'Administrator sessions cannot access shop profile routes',
      code: 'ADMIN_TOKEN_SCOPE',
      requestId: req.requestId,
    });
  }

  // Account deletion is authenticated by the signed subject, not by an
  // active shop profile: users must still be able to erase an account whose
  // profile has already been suspended.
  if (req.method === 'DELETE' && normalizedOriginalPath === '/auth/account') {
    return next();
  }

  const voucherBillingPath = normalizedOriginalPath === '/auth/voucher/redeem' ||
    normalizedOriginalPath === '/auth/voucher/claim';

  // These account-bootstrap routes enforce their own profile eligibility
  // rules, so a first-time user can reach them without an existing profile.
  // Existing suspended/deleted users are rejected by the route handlers.
  if (req.method === 'POST' && normalizedOriginalPath === '/tenant/provision') return next();
  if (req.method === 'GET' && normalizedOriginalPath === '/tenant/shops') return next();

  if (req.method === 'POST' && req.path === '/tenant/provision') return next();
  if (req.method === 'GET' && req.path === '/tenant/shops') return next();

  // Device tokens (issued to verified tills, including the owner's own device
  // during setup) retain full app access. Entitlement and role checks below
  // still apply. Restricting them by prefix previously blocked owners from
  // configuring their shop.

  try {
    const profiles = await prisma.profile.findMany({
      where: {
        userId: claims.sub,
        active: true,
        deletedAt: null,
        tenant: { deletedAt: null },
      },
      include: { tenant: true },
      orderBy: { createdAt: 'asc' },
    });
    if (profiles.length === 0) {
      const [historicalProfile, user] = await Promise.all([
        prisma.profile.findFirst({
          where: { userId: claims.sub },
          select: { id: true },
        }),
        prisma.user.findUnique({
          where: { id: claims.sub },
          select: { id: true },
        }),
      ]);
      const revoked = historicalProfile !== null || user === null;
      return res.status(403).json({
        error: revoked ? 'Account access has been revoked' : 'No active profile found',
        code: revoked ? 'ACCOUNT_ACCESS_REVOKED' : 'PROFILE_REQUIRED',
        requestId: req.requestId,
      });
    }
    const requestedTenantId = req.header('x-tenant-id');
    const profile = requestedTenantId
      ? profiles.find((c) => c.tenantId === requestedTenantId)
      : profiles.length === 1 ? profiles[0] : undefined;
    if (requestedTenantId && !profile) {
      const historicalProfile = await prisma.profile.findFirst({
        where: { userId: claims.sub, tenantId: requestedTenantId },
        select: { id: true },
      });
      if (historicalProfile) {
        return res.status(403).json({
          error: 'Shop profile access has been revoked',
          code: 'PROFILE_ACCESS_REVOKED',
          requestId: req.requestId,
        });
      }
      return res.status(403).json({ error: 'Tenant not accessible', code: 'TENANT_FORBIDDEN', requestId: req.requestId });
    }
    if (!profile) {
      return res.status(409).json({
        error: 'Tenant selection required',
        code: 'TENANT_SELECTION_REQUIRED',
        tenants: profiles.map((c) => ({ id: c.tenantId, shopName: c.tenant.shopName })),
        requestId: req.requestId,
      });
    }
    req.user = {
      id: profile.id,
      tenantId: profile.tenantId,
      role: profile.role,
      name: profile.name,
    };
    // Billing endpoints remain reachable while access is blocked so an owner
    // can redeem a voucher or inspect the negotiated shop terms.
    const billingExemption = voucherBillingPath ||
      (req.method === 'GET' && normalizedOriginalPath === '/backups/full') ||
      normalizedOriginalPath === '/tenant/subscription' ||
      normalizedOriginalPath.startsWith('/tenant/subscription/') ||
      normalizedOriginalPath.startsWith('/tenant/membership') ||
      normalizedOriginalPath === '/tenant/security-events' ||
      normalizedOriginalPath === '/telemetry/support' ||
      normalizedOriginalPath === '/tenant/staff/sync';
    if (!billingExemption) {
      const entitlement = await tenantEntitlement(profile.tenantId);
      if (!entitlement.allowed) {
        return res.status(402).json({
          error: 'An active subscription or voucher is required',
          code: 'SUBSCRIPTION_REQUIRED',
          entitlement,
          requestId: req.requestId,
        });
      }
    }
    next();
  } catch (error) {
    next(error);
  }
};


export const requireOwner = (req: express.Request, res: express.Response, next: express.NextFunction) => {
  if (req.user?.role !== 'admin') {
    return res.status(403).json({ error: 'Shop admin access required', requestId: req.requestId });
  }
  next();
};

export const requireRole = (...roles: string[]) => (req: express.Request, res: express.Response, next: express.NextFunction) => {
  if (!req.user || !roles.includes(req.user.role))
    return res.status(403).json({ error: 'Insufficient permissions', requestId: req.requestId });
  next();
};

export const systemAdminMiddleware = async (req: express.Request, res: express.Response, next: express.NextFunction) => {
  const allowed = (process.env.SYSTEM_ADMIN_SUBJECTS ?? '').split(',').map((v) => v.trim()).filter(Boolean);
  const authorization = req.header('authorization');
  const token = authorization?.match(/^Bearer\s+(.+)$/i)?.[1]?.trim();
  if (!token) return res.status(401).json({ error: 'Missing bearer token', requestId: req.requestId });
  const claims = verifyAccessToken(token);
  if (!claims || claims.token_use !== 'admin') return res.status(401).json({ error: 'Invalid or expired administrator token', requestId: req.requestId });
  if (await isAccessTokenRevoked(claims.jti)) {
    return res.status(401).json({ error: 'Invalid or expired administrator token', requestId: req.requestId });
  }
  let permissions: string[] = [];
  let packages: string[] = [];
  let keyId: string | null = null;
  let department = 'system';
  let canRecruit = true;
  let canMintKeys = true;
  let canAssignTasks = true;
  const isSuperAdmin = claims.sub === 'super-admin' || allowed.includes(claims.sub);
  if (!isSuperAdmin && claims.sub.startsWith('admin:')) {
    keyId = claims.sub.slice('admin:'.length);
    const key = await prisma.adminKey.findUnique({ where: { id: keyId } });
    if (!key || key.revokedAt || key.expiresAt < new Date()) {
      return res.status(403).json({ error: 'System administrator access required', requestId: req.requestId });
    }
    if (claims.email !== key.email) return res.status(403).json({ error: 'Administrator identity mismatch', requestId: req.requestId });
    department = key.department;
    packages = normalizeAdminPackages(key.packages, key.department);
    const storedPermissions = Array.isArray(key.permissions) ? key.permissions.filter((p): p is string => typeof p === 'string') : [];
    permissions = effectiveAdminPermissions(packages, storedPermissions);
    canRecruit = key.canRecruit;
    canMintKeys = key.canMintKeys;
    canAssignTasks = key.canAssignTasks;
  } else if (!isSuperAdmin && !allowed.includes(claims.sub)) {
    return res.status(403).json({ error: 'System administrator access required', requestId: req.requestId });
  }
  req.adminAccess = { isSuperAdmin, permissions, packages, department, canRecruit, canMintKeys, canAssignTasks, keyId };
  req.auth = {
    sub: claims.sub,
    email: claims.email,
    email_verified: claims.email_verified,
    token_use: claims.token_use,
    remembered: claims.remembered,
    jti: claims.jti,
    exp: claims.exp,
  };
  if (isSuperAdmin) return next();

  const method = req.method.toUpperCase();
  const path = req.originalUrl.split('?')[0].replace(/^\/api/, '');
  const selfServiceProfilePath =
    ((method === 'GET' || method === 'PATCH') && path === '/admin/profile') ||
    (method === 'POST' && (
      path === '/admin/profile/photo/upload-url' ||
      path === '/admin/profile/photo/confirm'
    )) ||
    (method === 'DELETE' && path === '/admin/profile/photo');
  // The signed-in caller may read their own access descriptor so the UI can
  // hide screens and controls they cannot use.
  if (
    selfServiceProfilePath ||
    (method === 'GET' && path === '/admin/auth/session') ||
    (method === 'POST' && path === '/admin/auth/refresh') ||
    (method === 'POST' && path === '/admin/auth/logout') ||
    (method === 'POST' && path === '/admin/auth/ws-ticket') ||
    (method === 'POST' && path === '/admin/auth/change-pin')
  ) return next();
  const permission = adminPermissionFor(method, path);
  if (!permission || !permissions.includes(permission)) return res.status(403).json({ error: 'Administrator permission required', permission, requestId: req.requestId });
  if (method === 'POST' && /\/accounts$/.test(path) && !canMintKeys) return res.status(403).json({ error: 'Creating administrator accounts is not permitted', requestId: req.requestId });
  if (/\/org\/tasks\/?$/.test(path) && method === 'POST' && !canAssignTasks) return res.status(403).json({ error: 'Task assignment is not permitted', requestId: req.requestId });
  if ((method === 'POST' || method === 'PATCH') && /\/users(?:\/|$)/.test(path) && !canRecruit) return res.status(403).json({ error: 'Recruiting is not permitted', requestId: req.requestId });
  return next();
};

export function adminPermissionFor(method: string, path: string): string | null {
  if (/\/auth\/(?:session|logout)$/.test(path)) return 'system:read';
  if (/\/auth\/access-catalog$/.test(path)) return method === 'GET' ? 'keys:read' : 'keys:manage';
  if (/\/org\/reports(?:\/|$)/.test(path)) return 'tasks:read';
  if (/\/accounts(?:\/|$)/.test(path)) return method === 'GET' ? 'keys:read' : 'keys:manage';
  if (/\/org\/tasks(?:\/|$)/.test(path)) return method === 'POST' ? 'tasks:manage' : 'tasks:read';
  if (/\/users(?:\/|$)/.test(path)) return method === 'GET' ? 'users:read' : 'users:manage';
  if (/\/tenants(?:\/|$)/.test(path)) return method === 'GET' ? 'tenants:read' : 'tenants:manage';
  if (/\/telemetry(?:\/|$)/.test(path)) return method === 'GET' ? 'sessions:read' : 'sessions:manage';
  if (/\/sessions(?:\/|$)/.test(path)) return method === 'GET' ? 'sessions:read' : 'sessions:manage';
  if (/\/diagnostics(?:\/|$)/.test(path)) return method === 'GET' ? 'diagnostics:read' : 'diagnostics:manage';
  if (/\/observability\/sync-health(?:\/|$)/.test(path)) return method === 'GET' ? 'analytics:read' : 'system:read';
  if (/\/admin\/dashboard(?:\/|$)/.test(path)) return method === 'GET' ? 'analytics:read' : 'system:read';
  if (/\/commercial\/(?:ledger|aggregate-preview|quality)/.test(path)) return method === 'GET' ? 'commercial:read' : 'commercial:manage';
  if (/\/commercial\//.test(path)) return method === 'GET' ? 'commercial:read' : 'commercial:manage';
  if (/\/data-sharing\//.test(path)) return method === 'GET' ? 'commercial:read' : 'commercial:manage';
  if (/\/audit/.test(path)) return 'audit:read';
  if (/\/analytics|\/churn|\/financials|\/sales|\/products|\/expenses|\/laybys|\/exchanges|\/tax-compliance|\/operational-ledger/.test(path)) return 'analytics:read';
  if (/\/billing\/provider(?:\/|$)/.test(path)) return method === 'GET' ? 'configuration:read' : 'configuration:manage';
  if (/\/billing(?:\/|$)/.test(path)) return method === 'GET' ? 'configuration:read' : 'billing:manage';
  if (/\/tax-rules|\/commercial-policy|\/announcement/.test(path)) return method === 'GET' ? 'configuration:read' : 'configuration:manage';
  if (/\/support/.test(path)) return method === 'GET' ? 'support:read' : 'support:manage';
  if (/\/membership/.test(path)) return method === 'GET' ? 'membership:read' : 'membership:manage';
  return 'system:read';
}
