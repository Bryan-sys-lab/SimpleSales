DROP TRIGGER IF EXISTS "supplier_payables_immutable_update";

ALTER TABLE "supplier_payables" ADD COLUMN "uuid" TEXT;

UPDATE "supplier_payables"
SET "uuid" = 'legacy-' || "tenant_id" || '-' || "device_id" || '-' || "receipt_local_id"
WHERE "uuid" IS NULL;

CREATE UNIQUE INDEX "supplier_payables_tenant_uuid_key"
  ON "supplier_payables"("tenant_id", "uuid");

CREATE TRIGGER "supplier_payables_immutable_update"
BEFORE UPDATE ON "supplier_payables"
BEGIN
  SELECT RAISE(ABORT, 'supplier payable invoices are immutable');
END;
