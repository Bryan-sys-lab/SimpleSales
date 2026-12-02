import { afterEach, describe, expect, it, vi } from 'vitest';
import { getAuthJwtSecret, getAuthJwtSecrets } from '../lib/auth_secret';

afterEach(() => {
  vi.unstubAllEnvs();
});

describe('JWT signing secret configuration', () => {
  it('requires at least 32 UTF-8 bytes for the current secret', () => {
    vi.stubEnv('AUTH_JWT_SECRET', 'x'.repeat(31));

    expect(() => getAuthJwtSecret()).toThrow('at least 32 bytes');
  });

  it('accepts a current secret with at least 32 bytes', () => {
    const secret = 'x'.repeat(32);
    vi.stubEnv('AUTH_JWT_SECRET', secret);
    vi.stubEnv('AUTH_JWT_SECRET_PREVIOUS', '');

    expect(getAuthJwtSecret()).toBe(secret);
    expect(getAuthJwtSecrets()).toEqual([secret]);
  });

  it('rejects a weak previous secret instead of accepting weakly signed tokens', () => {
    vi.stubEnv('AUTH_JWT_SECRET', 'x'.repeat(32));
    vi.stubEnv('AUTH_JWT_SECRET_PREVIOUS', 'weak');

    expect(() => getAuthJwtSecrets()).toThrow('AUTH_JWT_SECRET_PREVIOUS');
  });
});
