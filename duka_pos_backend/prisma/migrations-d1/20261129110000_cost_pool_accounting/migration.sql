ALTER TABLE "cost_pools" ADD COLUMN "profit_minor" INTEGER NOT NULL DEFAULT 0;
ALTER TABLE "cost_pools" ADD COLUMN "written_off_minor" INTEGER NOT NULL DEFAULT 0;
ALTER TABLE "cost_pools" ADD COLUMN "remaining_quantity_microunits" INTEGER;

ALTER TABLE "sales" ADD COLUMN "pool_allocations_json" TEXT NOT NULL DEFAULT '[]';
