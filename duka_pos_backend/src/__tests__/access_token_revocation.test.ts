import { beforeEach, describe, expect, it, vi } from 'vitest';

const mocks = vi.hoisted(() => ({
  bind: vi.fn(),
  first: vi.fn(),
  run: vi.fn(),
  prepare: vi.fn(),
}));

vi.mock('../lib/prisma', () => ({
  getD1DatabaseBinding: () => ({ prepare: mocks.prepare }),
}));

import {
  isAccessTokenRevoked,
  pruneExpiredAccessTokenRevocations,
  revokeAccessToken,
} from '../lib/access_token_revocation';

describe('access token revocation storage', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    mocks.prepare.mockReturnValue({ bind: mocks.bind });
    mocks.bind.mockReturnValue({ first: mocks.first, run: mocks.run });
    mocks.first.mockResolvedValue(null);
    mocks.run.mockResolvedValue({ success: true, meta: { changes: 3 } });
  });

  it('stores a token identifier through a bound parameter and its expiry', async () => {
    await revokeAccessToken('token-jti', 1_800_000_000);

    expect(mocks.prepare).toHaveBeenCalledWith(expect.stringContaining('INSERT INTO "revoked_access_tokens"'));
    expect(mocks.bind).toHaveBeenCalledWith('token-jti', new Date(1_800_000_000 * 1000).toISOString());
    expect(mocks.run).toHaveBeenCalledOnce();
  });

  it('checks only the supplied token identifier and active expiry', async () => {
    mocks.first.mockResolvedValue({ revoked: 1 });

    await expect(isAccessTokenRevoked('token-jti')).resolves.toBe(true);

    expect(mocks.prepare).toHaveBeenCalledWith(expect.stringContaining('"expires_at" > ?'));
    expect(mocks.bind).toHaveBeenCalledWith('token-jti', expect.any(String));
    expect(mocks.first).toHaveBeenCalledOnce();
  });

  it('rejects invalid revocation values and prunes expired records', async () => {
    await expect(revokeAccessToken('token;jti', 1_800_000_000)).rejects.toThrow('Invalid access-token');

    await expect(pruneExpiredAccessTokenRevocations(new Date('2026-12-02T00:00:00.000Z'))).resolves.toBe(3);
    expect(mocks.prepare).toHaveBeenLastCalledWith(expect.stringContaining('DELETE FROM "revoked_access_tokens"'));
    expect(mocks.bind).toHaveBeenLastCalledWith('2026-12-02T00:00:00.000Z');
  });
});
