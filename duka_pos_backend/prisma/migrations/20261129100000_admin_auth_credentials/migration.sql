ALTER TABLE "admin_keys" ADD COLUMN "password_hash" TEXT;

UPDATE "admin_keys"
SET "password_hash" = "users"."password_hash"
FROM "users"
WHERE "users"."email" = "admin_keys"."email"
  AND "admin_keys"."password_hash" IS NULL;
