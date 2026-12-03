CREATE TABLE IF NOT EXISTS "financial_evidence_events" (
  "id" TEXT NOT NULL PRIMARY KEY,
  "tenant_id" TEXT NOT NULL,
  "device_id" TEXT NOT NULL,
  "local_id" INTEGER NOT NULL CHECK ("local_id" > 0),
  "uuid" TEXT NOT NULL,
  "event_type" TEXT NOT NULL,
  "source_type" TEXT NOT NULL,
  "source_id" INTEGER,
  "occurred_at_utc" TEXT NOT NULL,
  "revenue_minor" INTEGER NOT NULL,
  "cash_in_minor" INTEGER NOT NULL,
  "cash_out_minor" INTEGER NOT NULL,
  "cogs_minor" INTEGER NOT NULL,
  "operating_expense_minor" INTEGER NOT NULL,
  "tax_collected_minor" INTEGER NOT NULL,
  "receivable_delta_minor" INTEGER NOT NULL,
  "payable_delta_minor" INTEGER NOT NULL,
  "customer_deposit_delta_minor" INTEGER NOT NULL,
  "inventory_delta_milliunits" INTEGER NOT NULL,
  "client_previous_hash" TEXT
    CHECK ("client_previous_hash" IS NULL OR (
      length("client_previous_hash") = 64 AND "client_previous_hash" NOT GLOB '*[^0-9a-f]*'
    )),
  "client_integrity_hash" TEXT NOT NULL
    CHECK (length("client_integrity_hash") = 64 AND "client_integrity_hash" NOT GLOB '*[^0-9a-f]*'),
  "server_previous_hash" TEXT
    CHECK ("server_previous_hash" IS NULL OR (
      length("server_previous_hash") = 64 AND "server_previous_hash" NOT GLOB '*[^0-9a-f]*'
    )),
  "server_integrity_hash" TEXT NOT NULL
    CHECK (length("server_integrity_hash") = 64 AND "server_integrity_hash" NOT GLOB '*[^0-9a-f]*'),
  "chain_status" TEXT NOT NULL
    CHECK ("chain_status" IN ('root_client_hash_unverified', 'partial_chain_anchor', 'linked_client_hash_unverified')),
  "received_at" DATETIME NOT NULL,
  CONSTRAINT "financial_evidence_events_tenant_id_fkey"
    FOREIGN KEY ("tenant_id") REFERENCES "tenants" ("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "financial_evidence_events_tenant_device_local_key"
    UNIQUE ("tenant_id", "device_id", "local_id"),
  CONSTRAINT "financial_evidence_events_tenant_uuid_key"
    UNIQUE ("tenant_id", "uuid")
);

CREATE INDEX IF NOT EXISTS "financial_evidence_events_tenant_device_local_idx"
  ON "financial_evidence_events"("tenant_id", "device_id", "local_id");
CREATE INDEX IF NOT EXISTS "financial_evidence_events_tenant_occurred_idx"
  ON "financial_evidence_events"("tenant_id", "occurred_at_utc");

CREATE TRIGGER IF NOT EXISTS "financial_evidence_events_append_only_update"
BEFORE UPDATE ON "financial_evidence_events"
BEGIN
  SELECT RAISE(ABORT, 'financial evidence events are append-only');
END;

CREATE TRIGGER IF NOT EXISTS "financial_evidence_events_server_chain_guard"
BEFORE INSERT ON "financial_evidence_events"
WHEN EXISTS (
  SELECT 1
  FROM "financial_evidence_events"
  WHERE "tenant_id" = NEW."tenant_id" AND "device_id" = NEW."device_id"
)
AND NEW."server_previous_hash" IS NOT (
  SELECT "server_integrity_hash"
  FROM "financial_evidence_events"
  WHERE "tenant_id" = NEW."tenant_id" AND "device_id" = NEW."device_id"
  ORDER BY "local_id" DESC
  LIMIT 1
)
BEGIN
  SELECT RAISE(ABORT, 'financial evidence server chain is discontinuous');
END;
