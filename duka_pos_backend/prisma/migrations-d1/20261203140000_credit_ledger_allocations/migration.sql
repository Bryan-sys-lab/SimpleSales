CREATE TABLE "credit_ledger_allocations" (
  "id" TEXT NOT NULL PRIMARY KEY,
  "tenant_id" TEXT NOT NULL,
  "payment_entry_id" TEXT NOT NULL,
  "charge_entry_id" TEXT NOT NULL,
  "amount_minor" INTEGER NOT NULL CHECK ("amount_minor" > 0),
  "created_at" TEXT NOT NULL,
  CONSTRAINT "credit_ledger_allocations_tenant_payment_charge_key"
    UNIQUE ("tenant_id", "payment_entry_id", "charge_entry_id"),
  FOREIGN KEY ("tenant_id") REFERENCES "tenants"("id") ON DELETE CASCADE,
  FOREIGN KEY ("payment_entry_id") REFERENCES "credit_ledger"("id") ON DELETE CASCADE,
  FOREIGN KEY ("charge_entry_id") REFERENCES "credit_ledger"("id") ON DELETE CASCADE
);

CREATE INDEX "credit_ledger_allocations_tenant_payment_idx"
  ON "credit_ledger_allocations"("tenant_id", "payment_entry_id");
CREATE INDEX "credit_ledger_allocations_tenant_charge_idx"
  ON "credit_ledger_allocations"("tenant_id", "charge_entry_id");

CREATE TRIGGER IF NOT EXISTS "credit_ledger_allocations_immutable_update"
BEFORE UPDATE ON "credit_ledger_allocations"
BEGIN
  SELECT RAISE(ABORT, 'credit ledger allocations are immutable');
END;

CREATE TRIGGER IF NOT EXISTS "credit_ledger_allocations_valid_insert"
BEFORE INSERT ON "credit_ledger_allocations"
BEGIN
  SELECT CASE WHEN NOT EXISTS (
    SELECT 1
    FROM "credit_ledger" payment
    JOIN "credit_ledger" charge
      ON charge."id" = NEW."charge_entry_id"
    WHERE payment."id" = NEW."payment_entry_id"
      AND payment."tenant_id" = NEW."tenant_id"
      AND charge."tenant_id" = NEW."tenant_id"
      AND payment."entry_type" = 'payment'
      AND payment."amount_minor" < 0
      AND charge."entry_type" = 'charge'
      AND charge."amount_minor" > 0
  ) THEN RAISE(ABORT, 'credit allocation entries are invalid') END;

  SELECT CASE WHEN (
    SELECT COALESCE(SUM("amount_minor"), 0)
    FROM "credit_ledger_allocations"
    WHERE "tenant_id" = NEW."tenant_id"
      AND "payment_entry_id" = NEW."payment_entry_id"
  ) + NEW."amount_minor" > -(
    SELECT "amount_minor"
    FROM "credit_ledger"
    WHERE "id" = NEW."payment_entry_id"
  ) THEN RAISE(ABORT, 'credit allocations exceed payment amount') END;

  SELECT CASE WHEN (
    SELECT COALESCE(SUM("amount_minor"), 0)
    FROM "credit_ledger_allocations"
    WHERE "tenant_id" = NEW."tenant_id"
      AND "charge_entry_id" = NEW."charge_entry_id"
  ) + NEW."amount_minor" > (
    SELECT "amount_minor"
    FROM "credit_ledger"
    WHERE "id" = NEW."charge_entry_id"
  ) THEN RAISE(ABORT, 'credit allocations exceed charge amount') END;
END;
