import { getD1DatabaseBinding } from './prisma';

export async function revokeAccessToken(jti: string, expiresAt: number): Promise<void> {
  if (!/^[A-Za-z0-9._-]{1,128}$/.test(jti) || !Number.isSafeInteger(expiresAt) || expiresAt <= 0) {
    throw new Error('Invalid access-token revocation record');
  }
  await getD1DatabaseBinding().prepare(`
    INSERT INTO "revoked_access_tokens" ("token_jti", "expires_at")
    VALUES (?, ?)
    ON CONFLICT("token_jti") DO UPDATE SET "expires_at" = excluded."expires_at"
  `).bind(jti, new Date(expiresAt * 1000).toISOString()).run();
}

export async function isAccessTokenRevoked(jti: string): Promise<boolean> {
  const now = new Date().toISOString();
  const row = await getD1DatabaseBinding().prepare(`
    SELECT 1 AS "revoked"
    FROM "revoked_access_tokens"
    WHERE "token_jti" = ? AND "expires_at" > ?
    LIMIT 1
  `).bind(jti, now).first<{ revoked: number }>();
  return row !== null;
}

export async function pruneExpiredAccessTokenRevocations(now = new Date()): Promise<number> {
  const result = await getD1DatabaseBinding().prepare(`
    DELETE FROM "revoked_access_tokens" WHERE "expires_at" <= ?
  `).bind(now.toISOString()).run();
  return result.meta.changes;
}
