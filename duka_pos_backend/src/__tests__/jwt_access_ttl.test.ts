import { describe, expect, it } from 'vitest';

process.env.AUTH_JWT_SECRET = 'test-secret-at-least-32-bytes-long-xxxxxxxx';

describe('app access token lifetime', () => {
  it('issues regular app access tokens with a 12-hour lifetime', async () => {
    const { issueAccessToken, verifyAccessToken } = await import('../lib/jwt');
    const issued = issueAccessToken({
      userId: 'user-1',
      email: 'owner@example.test',
      emailVerified: true,
      tier: 'access',
    });

    expect(issued.expiresIn).toBe(12 * 60 * 60);
    const claims = verifyAccessToken(issued.token);
    if (!claims) throw new Error('Issued access token did not verify');
    expect(claims.exp - claims.iat).toBe(12 * 60 * 60);
  });
});
