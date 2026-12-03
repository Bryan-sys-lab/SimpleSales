ALTER TABLE "credit_ledger" ADD COLUMN "due_date" TEXT;

CREATE INDEX "credit_ledger_tenant_due_date_idx"
  ON "credit_ledger"("tenant_id", "due_date");
