import { beforeEach, describe, expect, it, vi } from 'vitest';

const mocks = vi.hoisted(() => ({
  profile: { findFirst: vi.fn() },
}));

vi.mock('../lib/prisma', () => ({ prisma: mocks }));

import { hasActiveTenantMembership } from '../services/live_auth';

describe('live tenant authorization', () => {
  beforeEach(() => vi.clearAllMocks());

  it('only authorizes active profiles belonging to a live tenant', async () => {
    mocks.profile.findFirst.mockResolvedValue({ id: 'profile-1' });

    await expect(hasActiveTenantMembership('user-1', 'tenant-1')).resolves.toBe(true);
    expect(mocks.profile.findFirst).toHaveBeenCalledWith({
      where: {
        userId: 'user-1',
        tenantId: 'tenant-1',
        active: true,
        deletedAt: null,
        tenant: { deletedAt: null },
      },
      select: { id: true },
    });
  });

  it('rejects a user without an active tenant profile', async () => {
    mocks.profile.findFirst.mockResolvedValue(null);

    await expect(hasActiveTenantMembership('user-1', 'other-tenant')).resolves.toBe(false);
  });
});
