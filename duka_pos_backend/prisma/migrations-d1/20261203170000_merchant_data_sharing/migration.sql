ALTER TABLE "partners"
  ADD COLUMN "data_access_purposes" TEXT NOT NULL DEFAULT '[]';

CREATE TABLE "merchant_data_share_grants" (
  "id" TEXT NOT NULL PRIMARY KEY,
  "request_id" TEXT NOT NULL,
  "request_hash" TEXT NOT NULL,
  "tenant_id" TEXT NOT NULL,
  "partner_id" TEXT NOT NULL,
  "actor_id" TEXT NOT NULL,
  "purpose" TEXT NOT NULL,
  "scopes" TEXT NOT NULL,
  "period_start" DATETIME NOT NULL,
  "period_end" DATETIME NOT NULL,
  "notice_version" TEXT NOT NULL,
  "notice_digest" TEXT NOT NULL,
  "verification_token" TEXT NOT NULL,
  "status" TEXT NOT NULL DEFAULT 'active',
  "created_at" DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "expires_at" DATETIME NOT NULL,
  "revoked_at" DATETIME,
  CONSTRAINT "merchant_data_share_grants_tenant_id_fkey"
    FOREIGN KEY ("tenant_id") REFERENCES "tenants" ("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "merchant_data_share_grants_partner_id_fkey"
    FOREIGN KEY ("partner_id") REFERENCES "partners" ("id") ON DELETE RESTRICT ON UPDATE CASCADE
);
CREATE UNIQUE INDEX "merchant_data_share_grants_tenant_request_key"
  ON "merchant_data_share_grants" ("tenant_id", "request_id");
CREATE UNIQUE INDEX "merchant_data_share_grants_verification_token_key"
  ON "merchant_data_share_grants" ("verification_token");
CREATE INDEX "merchant_data_share_grants_tenant_status_expiry_idx"
  ON "merchant_data_share_grants" ("tenant_id", "status", "expires_at");
CREATE INDEX "merchant_data_share_grants_partner_status_expiry_idx"
  ON "merchant_data_share_grants" ("partner_id", "status", "expires_at");

CREATE TABLE "merchant_evidence_packs" (
  "id" TEXT NOT NULL PRIMARY KEY,
  "grant_id" TEXT NOT NULL,
  "payload" TEXT NOT NULL,
  "content_hash" TEXT NOT NULL,
  "generated_at" DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "merchant_evidence_packs_grant_id_fkey"
    FOREIGN KEY ("grant_id") REFERENCES "merchant_data_share_grants" ("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE UNIQUE INDEX "merchant_evidence_packs_grant_id_key"
  ON "merchant_evidence_packs" ("grant_id");

CREATE TABLE "merchant_data_share_accesses" (
  "id" TEXT NOT NULL PRIMARY KEY,
  "grant_id" TEXT NOT NULL,
  "partner_id" TEXT NOT NULL,
  "credential_id" TEXT NOT NULL,
  "response_hash" TEXT NOT NULL,
  "accessed_at" DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "merchant_data_share_accesses_grant_id_fkey"
    FOREIGN KEY ("grant_id") REFERENCES "merchant_data_share_grants" ("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "merchant_data_share_accesses_partner_id_fkey"
    FOREIGN KEY ("partner_id") REFERENCES "partners" ("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE INDEX "merchant_data_share_accesses_partner_accessed_idx"
  ON "merchant_data_share_accesses" ("partner_id", "accessed_at");
CREATE INDEX "merchant_data_share_accesses_grant_accessed_idx"
  ON "merchant_data_share_accesses" ("grant_id", "accessed_at");
