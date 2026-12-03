ALTER TABLE "sales" ADD COLUMN "discount_minor" INTEGER
  CHECK ("discount_minor" IS NULL OR "discount_minor" >= 0);
ALTER TABLE "sales" ADD COLUMN "payment_verified" INTEGER
  CHECK ("payment_verified" IS NULL OR "payment_verified" IN (0, 1));
ALTER TABLE "sales" ADD COLUMN "amount_tendered_minor" INTEGER
  CHECK ("amount_tendered_minor" IS NULL OR "amount_tendered_minor" >= 0);
ALTER TABLE "sales" ADD COLUMN "change_given_minor" INTEGER
  CHECK ("change_given_minor" IS NULL OR "change_given_minor" >= 0);

ALTER TABLE "sale_items" ADD COLUMN "list_unit_price_minor" INTEGER
  CHECK ("list_unit_price_minor" IS NULL OR "list_unit_price_minor" >= 0);
ALTER TABLE "sale_items" ADD COLUMN "discount_minor" INTEGER
  CHECK ("discount_minor" IS NULL OR "discount_minor" >= 0);
