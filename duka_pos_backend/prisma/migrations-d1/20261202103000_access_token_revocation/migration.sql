CREATE TABLE IF NOT EXISTS "revoked_access_tokens" (
  "token_jti" TEXT NOT NULL PRIMARY KEY,
  "expires_at" DATETIME NOT NULL,
  "created_at" DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS "revoked_access_tokens_expires_at_idx"
  ON "revoked_access_tokens"("expires_at");
