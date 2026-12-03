import { describe, expect, it } from 'vitest';
import { adminLiveInvalidationFor } from '../services/admin_live_invalidation';

describe('admin live invalidation mapping', () => {
  it('publishes scoped invalidations for billing and membership writes without changing their routes', () => {
    const billing = adminLiveInvalidationFor('PATCH', '/api/admin/billing/provider');
    const membership = adminLiveInvalidationFor('POST', '/api/admin/membership/requests/request-1/offers');

    expect(billing?.resources).toEqual(['billing', 'financials', 'audit']);
    expect(billing?.requiredPermissions).toEqual(['configuration:read', 'analytics:read', 'audit:read']);
    expect(membership?.resources).toEqual(['membership', 'audit']);
    expect(membership?.requiredPermissions).toEqual(['membership:read', 'audit:read']);
  });

  it('does not publish for reads, unrelated routes, or explicit event broadcasts', () => {
    expect(adminLiveInvalidationFor('GET', '/api/admin/billing/provider')).toBeNull();
    expect(adminLiveInvalidationFor('POST', '/api/unmapped/write')).toBeNull();
    expect(adminLiveInvalidationFor('POST', '/api/telemetry/events')).toBeNull();
  });

  it('refreshes user and sales views after app profile and evidence writes', () => {
    expect(adminLiveInvalidationFor('POST', '/api/profile/photo/confirm')?.resources).toEqual([
      'users', 'tenants',
    ]);
    expect(adminLiveInvalidationFor('POST', '/api/evidence/sync')?.resources).toEqual([
      'sales', 'operational-ledger', 'financials', 'dashboard',
    ]);
    expect(adminLiveInvalidationFor('POST', '/api/sale-evidence/confirm')?.resources).toEqual(['sales']);
  });

  it('refreshes admin account views after account mutations', () => {
    const invalidation = adminLiveInvalidationFor('PATCH', '/api/admin/auth/accounts/admin-1');

    expect(invalidation?.resources).toEqual(['admins', 'audit']);
    expect(invalidation?.requiredPermissions).toEqual(['keys:read', 'audit:read']);
  });

  it('refreshes the support view after app support submissions', () => {
    const invalidation = adminLiveInvalidationFor('POST', '/api/telemetry/support');

    expect(invalidation?.resources).toEqual(['support']);
    expect(invalidation?.requiredPermissions).toEqual(['support:read']);
  });

  it('refreshes commercial intelligence after contribution and consent writes', () => {
    const contribution = adminLiveInvalidationFor(
      'POST',
      '/api/tenant/commercial-contributions/batches',
    );
    const consent = adminLiveInvalidationFor('PUT', '/api/tenant/commercial-consent');

    expect(contribution?.resources).toEqual([
      'commercial-ledger',
      'commercial-policy',
      'commercial-quality',
    ]);
    expect(consent?.resources).toEqual(contribution?.resources);
    expect(contribution?.requiredPermissions).toEqual(['commercial:read']);
  });

  it('refreshes security activity after client-reported sign-in events arrive', () => {
    expect(adminLiveInvalidationFor(
      'POST',
      '/api/tenant/security-events',
    )).toEqual({
      resources: ['audit'],
      requiredPermissions: ['audit:read'],
    });
  });

  it('refreshes operational records after app ledger uploads', () => {
    const shifts = adminLiveInvalidationFor('POST', '/api/shifts/sync');
    const evidence = adminLiveInvalidationFor('POST', '/api/evidence/sync');
    const operationalPaths = [
      '/api/returns',
      '/api/purchases',
      '/api/supplier-payments',
      '/api/stock-movements/sync',
      '/api/till-movements/sync',
      '/api/drawer-events/sync',
      '/api/reorder',
      '/api/shot-cups/sync',
      '/api/credit/sync',
    ];

    expect(shifts?.resources).toContain('operational-ledger');
    expect(evidence?.resources).toContain('operational-ledger');
    expect(evidence?.requiredPermissions).toContain('analytics:read');
    for (const path of operationalPaths) {
      expect(adminLiveInvalidationFor('POST', path)?.resources).toContain('operational-ledger');
    }
  });

  it('refreshes authenticated session visibility after login and session changes', () => {
    expect(adminLiveInvalidationFor('POST', '/api/auth/logout')?.resources).toEqual([
      'sessions', 'audit',
    ]);
    expect(adminLiveInvalidationFor('POST', '/api/tenant/staff/authenticate')?.resources).toEqual([
      'sessions', 'audit',
    ]);
    expect(adminLiveInvalidationFor('POST', '/api/tenant/devices/device-1/revoke')?.resources).toEqual([
      'sessions',
    ]);
  });

  it('refreshes safe backup metadata after backup writes', () => {
    expect(adminLiveInvalidationFor('POST', '/api/backups/full')?.resources).toEqual([
      'tenants', 'dashboard',
    ]);
  });
});
