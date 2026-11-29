ALTER TABLE "admin_keys" DROP COLUMN IF EXISTS "key_hash";
ALTER TABLE "admin_keys" DROP COLUMN IF EXISTS "pin_hash";
ALTER TABLE "admin_keys" DROP COLUMN IF EXISTS "failed_attempts";
ALTER TABLE "admin_keys" DROP COLUMN IF EXISTS "locked_until";
