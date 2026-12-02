import { beforeEach, describe, expect, it, vi } from 'vitest';

const mocks = vi.hoisted(() => ({
  states: new Map<string, {
    stream: string;
    cursor_created_at: string;
    cursor_event_id: string;
    last_sent_at: string | null;
  }>(),
  events: [] as Array<{
    id: string;
    event_type: string;
    outcome: string;
    created_at: string;
  }>,
  leaseHeld: false,
  send: vi.fn(),
}));

function statement(sql: string, values: unknown[] = []) {
  return {
    bind(...bound: unknown[]) {
      return statement(sql, bound);
    },
    async first() {
      if (sql.includes('FROM security_alert_delivery_state')) {
        return mocks.states.get(String(values[0])) ?? null;
      }
      return null;
    },
    async all() {
      if (!sql.includes('FROM auth_audit_events')) return { results: [] };
      const cursorAt = Date.parse(String(values[0]));
      const cursorId = String(values[2]);
      const now = Date.parse(String(values[3]));
      const urgentOnly = sql.includes('event_type IN');
      const urgentTypes = urgentOnly
        ? new Set(values.slice(4, -1).map(String))
        : null;
      const limit = Number(values[values.length - 1]);
      const rows = mocks.events
        .filter((event) => {
          const createdAt = Date.parse(event.created_at);
          const afterCursor = createdAt > cursorAt ||
            (createdAt === cursorAt && event.id > cursorId);
          return afterCursor && createdAt <= now &&
            (!urgentTypes || urgentTypes.has(event.event_type));
        })
        .sort((left, right) =>
          left.created_at.localeCompare(right.created_at) || left.id.localeCompare(right.id),
        )
        .slice(0, limit);
      return { results: rows };
    },
    async run() {
      if (sql.includes('SET lease_token = ?, lease_until = ?')) {
        if (mocks.leaseHeld) return { meta: { changes: 0 } };
        mocks.leaseHeld = true;
        return { meta: { changes: 1 } };
      }
      if (sql.includes('SET lease_token = NULL')) {
        mocks.leaseHeld = false;
        return { meta: { changes: 1 } };
      }
      if (sql.includes('INSERT OR IGNORE INTO security_alert_delivery_state')) {
        const stream = String(values[0]);
        if (!mocks.states.has(stream)) {
          mocks.states.set(stream, {
            stream,
            cursor_created_at: String(values[1]),
            cursor_event_id: '',
            last_sent_at: null,
          });
        }
        return { success: true };
      }
      if (sql.includes('UPDATE security_alert_delivery_state')) {
        const [createdAt, eventId, lastSentAt, stream] = values.map(String);
        const existing = mocks.states.get(stream);
        if (existing) {
          mocks.states.set(stream, {
            stream,
            cursor_created_at: createdAt,
            cursor_event_id: eventId,
            last_sent_at: lastSentAt === 'null' ? null : lastSentAt,
          });
        }
      }
      return { success: true };
    },
  };
}

vi.mock('../lib/prisma', () => ({
  getD1DatabaseBinding: () => ({
    prepare: (sql: string) => statement(sql),
  }),
}));

vi.mock('../lib/email_sender', () => ({
  createCloudflareEmailTransport: () => ({
    configured: true,
    send: mocks.send,
  }),
}));

import { dispatchSecurityAlerts } from '../services/security_alerts';

const start = '2026-12-02T08:00:00.000Z';

function setState(
  stream: string,
  lastSentAt: string | null,
  cursorCreatedAt = start,
) {
  mocks.states.set(stream, {
    stream,
    cursor_created_at: cursorCreatedAt,
    cursor_event_id: '',
    last_sent_at: lastSentAt,
  });
}

describe('security alert dispatch', () => {
  beforeEach(() => {
    mocks.states.clear();
    mocks.events = [];
    mocks.leaseHeld = false;
    mocks.send.mockReset().mockResolvedValue(undefined);
    process.env.SECURITY_ALERT_EMAIL = 'dev@nerva.co.ke';
    process.env.ADMIN_APP_ORIGIN = 'https://admin.example.test';
    setState('digest', '2026-12-02T07:40:00.000Z');
    setState('urgent', '2026-12-02T07:40:00.000Z');
  });

  it('sends one privacy-minimized digest when urgent and routine events are due', async () => {
    mocks.events.push(
      {
        id: 'auth-1',
        event_type: 'owner_login_failure',
        outcome: 'failure',
        created_at: '2026-12-02T08:01:00.000Z',
      },
      {
        id: 'auth-2',
        event_type: 'device.revoke',
        outcome: 'success',
        created_at: '2026-12-02T08:02:00.000Z',
      },
    );

    await dispatchSecurityAlerts(new Date('2026-12-02T08:16:00.000Z'));

    expect(mocks.send).toHaveBeenCalledOnce();
    expect(mocks.send).toHaveBeenCalledWith(expect.objectContaining({
      kind: 'security_alert',
      to: 'dev@nerva.co.ke',
      urgency: 'urgent',
      totalEvents: 2,
      adminUrl: 'https://admin.example.test/security',
      eventCounts: expect.arrayContaining([
        { eventType: 'owner_login_failure', outcome: 'failure', count: 1 },
        { eventType: 'device.revoke', outcome: 'success', count: 1 },
      ]),
    }));
    const email = mocks.send.mock.calls[0][0];
    expect(JSON.stringify(email)).not.toContain('ip');
    expect(JSON.stringify(email)).not.toContain('userAgent');
    expect(JSON.stringify(email)).not.toContain('tenantId');
  });

  it('bundles urgent events during the cooldown and sends them after it expires', async () => {
    setState('digest', '2026-12-02T08:05:00.000Z');
    setState('urgent', '2026-12-02T08:05:00.000Z');
    mocks.events.push({
      id: 'auth-3',
      event_type: 'admin_login_failure',
      outcome: 'failure',
      created_at: '2026-12-02T08:06:00.000Z',
    });

    await dispatchSecurityAlerts(new Date('2026-12-02T08:10:00.000Z'));
    expect(mocks.send).not.toHaveBeenCalled();
    expect(mocks.states.get('urgent')?.cursor_event_id).toBe('');

    await dispatchSecurityAlerts(new Date('2026-12-02T08:21:00.000Z'));
    expect(mocks.send).toHaveBeenCalledOnce();
    expect(mocks.send).toHaveBeenCalledWith(expect.objectContaining({
      urgency: 'urgent',
      totalEvents: 1,
    }));
  });

  it('does not advance the delivery cursor when the email provider fails', async () => {
    mocks.events.push({
      id: 'auth-4',
      event_type: 'admin_login_failure',
      outcome: 'failure',
      created_at: '2026-12-02T08:01:00.000Z',
    });
    mocks.send.mockRejectedValueOnce(new Error('provider unavailable'));

    await expect(
      dispatchSecurityAlerts(new Date('2026-12-02T08:16:00.000Z')),
    ).rejects.toThrow('provider unavailable');

    expect(mocks.states.get('digest')?.cursor_event_id).toBe('');
    expect(mocks.states.get('urgent')?.cursor_event_id).toBe('');
  });

  it('skips overlapping scheduled dispatches while a delivery lease is held', async () => {
    mocks.leaseHeld = true;

    await dispatchSecurityAlerts(new Date('2026-12-02T08:16:00.000Z'));

    expect(mocks.send).not.toHaveBeenCalled();
  });
});
