import {
  createCloudflareEmailTransport,
  type SecurityAlertEmail,
} from '../lib/email_sender.js';
import { getD1DatabaseBinding } from '../lib/prisma.js';

const digestIntervalMs = 15 * 60 * 1000;
const urgentCooldownMs = 15 * 60 * 1000;
const maxEventsPerEmail = 500;
const urgentEventTypes = [
  'admin_login_failure',
  'admin_login_locked',
  'admin_pin_change_failure',
  'auth_refresh_reuse_detected',
  'admin_account_created',
  'admin_account_updated',
  'admin_account_revoked',
  'admin_account_reactivated',
  'admin_account_deleted',
  'admin_pin_changed',
  'device.revoke',
] as const;
const dispatchLeaseMs = 2 * 60 * 1000;

type AlertStream = 'digest' | 'urgent';
type AlertState = {
  stream: AlertStream;
  cursor_created_at: string;
  cursor_event_id: string;
  last_sent_at: string | null;
};
type SecurityEvent = {
  id: string;
  event_type: string;
  outcome: string;
  created_at: string;
};
type EventPage = { events: SecurityEvent[]; hasMore: boolean };
type EventCursor = { createdAt: string; id: string };

let missingRecipientWarningShown = false;
let unavailableTransportWarningShown = false;

function isValidEmail(value: string): boolean {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value);
}

function securityPageUrl(): string | undefined {
  const origin = process.env.ADMIN_APP_ORIGIN;
  if (!origin) return undefined;
  try {
    const url = new URL(origin);
    if (url.protocol !== 'https:' || url.username || url.password) return undefined;
    return new URL('/security', url.origin).toString();
  } catch {
    return undefined;
  }
}

async function readState(stream: AlertStream, now: Date): Promise<AlertState> {
  const db = getD1DatabaseBinding();
  await db.prepare(`
    INSERT OR IGNORE INTO security_alert_delivery_state
      (stream, cursor_created_at, cursor_event_id, last_sent_at)
    VALUES (?, ?, '', NULL)
  `).bind(stream, now.toISOString()).run();
  const state = await db.prepare(`
    SELECT stream, cursor_created_at, cursor_event_id, last_sent_at
    FROM security_alert_delivery_state
    WHERE stream = ?
  `).bind(stream).first<AlertState>();
  if (!state) throw new Error(`Security alert state is missing for ${stream}`);
  return state;
}

async function readNewEvents(
  state: AlertState,
  now: Date,
  urgentOnly: boolean,
): Promise<EventPage> {
  const db = getD1DatabaseBinding();
  const urgentFilter = urgentOnly
    ? `AND event_type IN (${urgentEventTypes.map(() => '?').join(', ')})`
    : '';
  const query = db.prepare(`
    SELECT id, event_type, outcome, created_at
    FROM auth_audit_events
    WHERE (
      julianday(created_at) > julianday(?)
      OR (julianday(created_at) = julianday(?) AND id > ?)
    )
      AND julianday(created_at) <= julianday(?)
      ${urgentFilter}
    ORDER BY julianday(created_at) ASC, id ASC
    LIMIT ?
  `);
  const bindings: unknown[] = [
    state.cursor_created_at,
    state.cursor_created_at,
    state.cursor_event_id,
    now.toISOString(),
    ...(urgentOnly ? urgentEventTypes : []),
    maxEventsPerEmail + 1,
  ];
  const result = await query.bind(...bindings).all<SecurityEvent>();
  const rows = result.results ?? [];
  return {
    events: rows.slice(0, maxEventsPerEmail),
    hasMore: rows.length > maxEventsPerEmail,
  };
}

async function saveState(
  stream: AlertStream,
  cursor: EventCursor,
  lastSentAt: string | null,
): Promise<void> {
  await getD1DatabaseBinding().prepare(`
    UPDATE security_alert_delivery_state
    SET cursor_created_at = ?, cursor_event_id = ?, last_sent_at = ?
    WHERE stream = ?
  `).bind(cursor.createdAt, cursor.id, lastSentAt, stream).run();
}

async function acquireDispatchLease(now: Date): Promise<string | null> {
  const token = globalThis.crypto.randomUUID();
  const result = await getD1DatabaseBinding().prepare(`
    UPDATE security_alert_delivery_state
    SET lease_token = ?, lease_until = ?
    WHERE stream = 'digest'
      AND (lease_until IS NULL OR julianday(lease_until) <= julianday(?))
  `).bind(
    token,
    new Date(now.getTime() + dispatchLeaseMs).toISOString(),
    now.toISOString(),
  ).run();
  return result.meta?.changes === 1 ? token : null;
}

async function releaseDispatchLease(token: string): Promise<void> {
  await getD1DatabaseBinding().prepare(`
    UPDATE security_alert_delivery_state
    SET lease_token = NULL, lease_until = NULL
    WHERE stream = 'digest' AND lease_token = ?
  `).bind(token).run();
}

function pageCursor(page: EventPage, now: Date): EventCursor {
  const last = page.events[page.events.length - 1];
  return last
    ? { createdAt: last.created_at, id: last.id }
    : { createdAt: now.toISOString(), id: '' };
}

function eventCounts(events: SecurityEvent[]): SecurityAlertEmail['eventCounts'] {
  const counts = new Map<string, number>();
  for (const event of events) {
    const key = `${event.event_type}\u0000${event.outcome}`;
    counts.set(key, (counts.get(key) ?? 0) + 1);
  }
  return [...counts.entries()]
    .map(([key, count]) => {
      const [eventType, outcome] = key.split('\u0000');
      return { eventType, outcome, count };
    })
    .sort((left, right) =>
      right.count - left.count ||
      left.eventType.localeCompare(right.eventType) ||
      left.outcome.localeCompare(right.outcome),
    );
}

function mergeEvents(...pages: EventPage[]): SecurityEvent[] {
  const unique = new Map<string, SecurityEvent>();
  for (const page of pages) {
    for (const event of page.events) unique.set(event.id, event);
  }
  return [...unique.values()].sort((left, right) =>
    left.created_at.localeCompare(right.created_at) || left.id.localeCompare(right.id),
  );
}

function isIntervalOver(
  lastSentAt: string | null,
  intervalMs: number,
  now: Date,
): boolean {
  if (!lastSentAt) return true;
  const sentAt = Date.parse(lastSentAt);
  if (!Number.isFinite(sentAt)) {
    throw new Error('Stored security alert timestamp is invalid');
  }
  return now.getTime() - sentAt >= intervalMs;
}

export async function dispatchSecurityAlerts(now = new Date()): Promise<void> {
  const lease = await acquireDispatchLease(now);
  if (!lease) return;
  try {
    await dispatchSecurityAlertsWhileLeased(now);
  } finally {
    await releaseDispatchLease(lease);
  }
}

async function dispatchSecurityAlertsWhileLeased(now: Date): Promise<void> {
  const recipient = process.env.SECURITY_ALERT_EMAIL?.trim();
  if (!recipient || !isValidEmail(recipient)) {
    if (!missingRecipientWarningShown) {
      console.warn('[security-alerts] delivery disabled: SECURITY_ALERT_EMAIL is missing or invalid');
      missingRecipientWarningShown = true;
    }
    return;
  }

  const mailer = createCloudflareEmailTransport({
    accountId: process.env.CLOUDFLARE_ACCOUNT_ID ?? '',
    apiToken: process.env.CLOUDFLARE_API_TOKEN ?? '',
    from: process.env.CLOUDFLARE_EMAIL_FROM ?? 'security@nerva.co.ke',
    appName: process.env.APP_NAME ?? 'SimpleSales',
  });
  if (!mailer.configured) {
    if (!unavailableTransportWarningShown) {
      console.warn('[security-alerts] delivery disabled: email transport is not configured');
      unavailableTransportWarningShown = true;
    }
    return;
  }

  const digestState = await readState('digest', now);
  const urgentState = await readState('urgent', now);
  const digestDue = isIntervalOver(
    digestState.last_sent_at,
    digestIntervalMs,
    now,
  );
  const digestPage = digestDue
    ? await readNewEvents(digestState, now, false)
    : { events: [], hasMore: false };
  const urgentPage = await readNewEvents(urgentState, now, true);
  const urgentAllowed = urgentPage.events.length > 0 &&
    isIntervalOver(urgentState.last_sent_at, urgentCooldownMs, now);

  if (digestDue && digestPage.events.length === 0 && !urgentAllowed) {
    await saveState('digest', pageCursor(digestPage, now), now.toISOString());
    if (urgentPage.events.length === 0) {
      await saveState('urgent', pageCursor(urgentPage, now), urgentState.last_sent_at);
    }
    return;
  }

  if (digestDue && digestPage.events.length > 0) {
    const events = mergeEvents(digestPage, urgentPage);
    await mailer.send({
      kind: 'security_alert',
      to: recipient,
      urgency: urgentPage.events.length > 0 ? 'urgent' : 'digest',
      periodStart: digestState.cursor_created_at,
      periodEnd: now.toISOString(),
      totalEvents: events.length,
      eventCounts: eventCounts(events),
      hasMore: digestPage.hasMore || urgentPage.hasMore,
      adminUrl: securityPageUrl(),
    });
    await saveState('digest', pageCursor(digestPage, now), now.toISOString());
    if (urgentPage.events.length > 0) {
      await saveState('urgent', pageCursor(urgentPage, now), now.toISOString());
    } else {
      await saveState('urgent', pageCursor(urgentPage, now), urgentState.last_sent_at);
    }
    return;
  }

  if (urgentAllowed) {
    const allEventsPage = digestDue
      ? digestPage
      : await readNewEvents(digestState, now, false);
    const events = mergeEvents(allEventsPage, urgentPage);
    await mailer.send({
      kind: 'security_alert',
      to: recipient,
      urgency: 'urgent',
      periodStart: urgentState.cursor_created_at,
      periodEnd: now.toISOString(),
      totalEvents: events.length,
      eventCounts: eventCounts(events),
      hasMore: allEventsPage.hasMore || urgentPage.hasMore,
      adminUrl: securityPageUrl(),
    });
    await saveState('urgent', pageCursor(urgentPage, now), now.toISOString());
    await saveState('digest', pageCursor(allEventsPage, now), now.toISOString());
    return;
  }

  if (digestDue) {
    await saveState('digest', pageCursor(digestPage, now), now.toISOString());
  }
  if (urgentPage.events.length === 0) {
    await saveState('urgent', pageCursor(urgentPage, now), urgentState.last_sent_at);
  }
}
