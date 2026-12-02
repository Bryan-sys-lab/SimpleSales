CREATE TABLE IF NOT EXISTS security_rate_limit_state (
  key_hash TEXT PRIMARY KEY NOT NULL,
  window_start_ms INTEGER NOT NULL,
  request_count INTEGER NOT NULL CHECK (request_count >= 0),
  expires_at_ms INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_security_rate_limit_state_expiry
  ON security_rate_limit_state(expires_at_ms);
