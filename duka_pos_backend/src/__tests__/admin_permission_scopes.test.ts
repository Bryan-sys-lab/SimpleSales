import { describe, expect, it } from 'vitest';
import { adminPermissionFor } from '../middleware/auth';

describe('admin permission scopes', () => {
  it('allows billing managers to set terms and manage vouchers without provider configuration access', () => {
    expect(adminPermissionFor('PATCH', '/admin/billing/subscriptions/tenant-1')).toBe('billing:manage');
    expect(adminPermissionFor('POST', '/admin/billing/vouchers')).toBe('billing:manage');
    expect(adminPermissionFor('POST', '/admin/billing/vouchers/voucher-1/revoke')).toBe('billing:manage');
    expect(adminPermissionFor('GET', '/admin/billing/shop-options')).toBe('configuration:read');
    expect(adminPermissionFor('PATCH', '/admin/billing/provider')).toBe('configuration:manage');
  });

  it('scopes the operational ledger to analytics readers', () => {
    expect(adminPermissionFor('GET', '/admin/operational-ledger')).toBe('analytics:read');
  });

  it('scopes dashboard aggregates to analytics readers while tenant details remain restricted', () => {
    expect(adminPermissionFor('GET', '/admin/dashboard')).toBe('analytics:read');
    expect(adminPermissionFor('GET', '/admin/tenants')).toBe('tenants:read');
    expect(adminPermissionFor('GET', '/admin/observability/sync-health')).toBe('analytics:read');
  });

  it('scopes institution sharing reads and management to commercial permissions', () => {
    expect(adminPermissionFor('GET', '/admin/data-sharing/institutions')).toBe('commercial:read');
    expect(adminPermissionFor('GET', '/admin/data-sharing/grants')).toBe('commercial:read');
    expect(adminPermissionFor('POST', '/admin/data-sharing/institutions')).toBe('commercial:manage');
    expect(adminPermissionFor('POST', '/admin/data-sharing/institutions/partner-1/credentials')).toBe('commercial:manage');
    expect(adminPermissionFor('POST', '/admin/data-sharing/institutions/partner-1/revoke')).toBe('commercial:manage');
  });
});
