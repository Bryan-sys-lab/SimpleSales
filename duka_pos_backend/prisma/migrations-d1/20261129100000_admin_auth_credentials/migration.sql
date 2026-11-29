ALTER TABLE "admin_keys" ADD COLUMN "password_hash" TEXT;

UPDATE "admin_keys"
SET "password_hash" = (
  SELECT "password_hash"
  FROM "users"
  WHERE "users"."email" = "admin_keys"."email"
  LIMIT 1
)
WHERE "password_hash" IS NULL
  AND (
    SELECT COUNT(*)
    FROM "users"
    WHERE "users"."email" = "admin_keys"."email"
  ) = 1;
