CREATE TABLE "supplier_payables" (
  "id" TEXT NOT NULL PRIMARY KEY,
  "tenant_id" TEXT NOT NULL,
  "device_id" TEXT NOT NULL,
  "receipt_local_id" INTEGER NOT NULL,
  "supplier_uuid" TEXT NOT NULL,
  "supplier_name" TEXT NOT NULL,
  "invoice_ref" TEXT,
  "amount_minor" INTEGER NOT NULL CHECK ("amount_minor" > 0),
  "due_date" TEXT,
  "created_at" TEXT NOT NULL,
  CONSTRAINT "supplier_payables_tenant_device_receipt_key"
    UNIQUE ("tenant_id", "device_id", "receipt_local_id"),
  FOREIGN KEY ("tenant_id") REFERENCES "tenants"("id") ON DELETE CASCADE
);

CREATE INDEX "supplier_payables_tenant_supplier_due_idx"
  ON "supplier_payables"("tenant_id", "supplier_uuid", "due_date");

CREATE TABLE "supplier_payments" (
  "id" TEXT NOT NULL PRIMARY KEY,
  "tenant_id" TEXT NOT NULL,
  "device_id" TEXT NOT NULL,
  "local_id" INTEGER NOT NULL,
  "supplier_uuid" TEXT NOT NULL,
  "payable_id" TEXT NOT NULL,
  "amount_minor" INTEGER NOT NULL CHECK ("amount_minor" > 0),
  "payment_method" TEXT NOT NULL CHECK ("payment_method" IN ('cash', 'mpesa', 'bank_transfer')),
  "reference" TEXT,
  "staff_name" TEXT NOT NULL,
  "created_at" TEXT NOT NULL,
  CONSTRAINT "supplier_payments_tenant_device_local_key"
    UNIQUE ("tenant_id", "device_id", "local_id"),
  FOREIGN KEY ("tenant_id") REFERENCES "tenants"("id") ON DELETE CASCADE,
  FOREIGN KEY ("payable_id") REFERENCES "supplier_payables"("id") ON DELETE CASCADE
);

CREATE INDEX "supplier_payments_tenant_supplier_created_idx"
  ON "supplier_payments"("tenant_id", "supplier_uuid", "created_at");
CREATE INDEX "supplier_payments_tenant_payable_idx"
  ON "supplier_payments"("tenant_id", "payable_id");

CREATE TRIGGER IF NOT EXISTS "supplier_payables_immutable_update"
BEFORE UPDATE ON "supplier_payables"
BEGIN
  SELECT RAISE(ABORT, 'supplier payable invoices are immutable');
END;

CREATE TRIGGER IF NOT EXISTS "supplier_payments_immutable_update"
BEFORE UPDATE ON "supplier_payments"
BEGIN
  SELECT RAISE(ABORT, 'supplier payments are immutable');
END;

CREATE TRIGGER IF NOT EXISTS "supplier_payments_valid_insert"
BEFORE INSERT ON "supplier_payments"
BEGIN
  SELECT CASE WHEN NOT EXISTS (
    SELECT 1
    FROM "supplier_payables" payable
    WHERE payable."id" = NEW."payable_id"
      AND payable."tenant_id" = NEW."tenant_id"
      AND payable."supplier_uuid" = NEW."supplier_uuid"
  ) THEN RAISE(ABORT, 'supplier payment references an invalid payable') END;

  SELECT CASE WHEN (
    SELECT COALESCE(SUM("amount_minor"), 0)
    FROM "supplier_payments"
    WHERE "tenant_id" = NEW."tenant_id"
      AND "payable_id" = NEW."payable_id"
  ) + NEW."amount_minor" > (
    SELECT "amount_minor"
    FROM "supplier_payables"
    WHERE "id" = NEW."payable_id"
  ) THEN RAISE(ABORT, 'supplier payments exceed payable amount') END;
END;
