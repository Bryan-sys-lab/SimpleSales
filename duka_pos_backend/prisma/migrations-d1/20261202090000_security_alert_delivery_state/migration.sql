CREATE INDEX IF NOT EXISTS idx_auth_audit_events_alert_cursor
  ON auth_audit_events(julianday(created_at), id);

CREATE TABLE IF NOT EXISTS security_alert_delivery_state (
  stream TEXT PRIMARY KEY NOT NULL CHECK (stream IN ('digest', 'urgent')),
  cursor_created_at TEXT NOT NULL,
  cursor_event_id TEXT NOT NULL DEFAULT '',
  last_sent_at TEXT,
  lease_until TEXT,
  lease_token TEXT
);

INSERT OR IGNORE INTO security_alert_delivery_state
  (stream, cursor_created_at, cursor_event_id, last_sent_at)
VALUES
  ('digest', strftime('%Y-%m-%dT%H:%M:%fZ', 'now'), '', NULL),
  ('urgent', strftime('%Y-%m-%dT%H:%M:%fZ', 'now'), '', NULL);
