import { describe, expect, it } from 'vitest';
import jwt from 'jsonwebtoken';

process.env.AUTH_JWT_SECRET = 'test-secret-at-least-32-bytes-long-xxxxxxxx';

describe('app access token lifetime', () => {
  it('issues short-lived access tokens and bounds remembered admin sessions', async () => {
    const { issueAccessToken, verifyAccessToken } = await import('../lib/jwt');
    const issued = issueAccessToken({
      userId: 'user-1',
      email: 'owner@example.test',
      emailVerified: true,
      tier: 'access',
    });

    expect(issued.expiresIn).toBe(15 * 60);
    const claims = verifyAccessToken(issued.token);
    if (!claims) throw new Error('Issued access token did not verify');
    expect(claims.exp - claims.iat).toBe(15 * 60);
    expect(claims.jti).toMatch(/^[0-9a-f-]{36}$/i);

    const remembered = issueAccessToken({
      userId: 'admin-1',
      email: 'admin@example.test',
      emailVerified: true,
      tier: 'admin',
      rememberMe: true,
    });
    expect(remembered.expiresIn).toBe(7 * 24 * 60 * 60);
  });

  it('keeps already-issued longer access tokens valid until their signed expiry', async () => {
    const { verifyAccessToken } = await import('../lib/jwt');
    const token = jwt.sign({
      sub: 'user-1',
      email: 'owner@example.test',
      email_verified: true,
      token_use: 'access',
      jti: 'legacy-access-token',
    }, process.env.AUTH_JWT_SECRET!, { algorithm: 'HS256', expiresIn: 12 * 60 * 60 });

    expect(verifyAccessToken(token)).not.toBeNull();
  });

  it('issues seven-day staff sessions while accepting existing 30-day sessions', async () => {
    const { issueStaffSessionToken, verifyStaffSessionToken } = await import('../lib/jwt');
    const issued = issueStaffSessionToken({
      profileId: 'staff-1',
      tenantId: 'tenant-1',
      userId: 'staff:staff-1',
    });
    expect(issued.expiresIn).toBe(7 * 24 * 60 * 60);

    const legacy = jwt.sign({
      sub: 'staff:staff-1',
      tenantId: 'tenant-1',
      profileId: 'staff-1',
      token_use: 'staff',
      jti: 'legacy-staff-session',
    }, process.env.AUTH_JWT_SECRET!, { algorithm: 'HS256', expiresIn: 30 * 24 * 60 * 60 });
    expect(verifyStaffSessionToken(legacy)).not.toBeNull();
  });

  it('rejects signed access tokens without a safe token identifier', async () => {
    const { verifyAccessToken } = await import('../lib/jwt');
    const token = jwt.sign({
      sub: 'user-1',
      email: 'owner@example.test',
      email_verified: true,
      token_use: 'access',
      jti: 'unsafe;identifier',
    }, process.env.AUTH_JWT_SECRET!, { algorithm: 'HS256', expiresIn: 60 });

    expect(verifyAccessToken(token)).toBeNull();
  });
});
