CREATE INDEX IF NOT EXISTS idx_commercial_contributions_retention
ON commercial_contributions(retention_state, accepted_at);
