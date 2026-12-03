CREATE TRIGGER IF NOT EXISTS "credit_ledger_append_only_update"
BEFORE UPDATE ON "credit_ledger"
BEGIN
  SELECT RAISE(ABORT, 'credit ledger entries are append-only');
END;
