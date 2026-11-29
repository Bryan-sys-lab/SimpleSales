ALTER TABLE "commercial_contributions"
ADD COLUMN "scope_metrics" JSONB NOT NULL DEFAULT '{}';
