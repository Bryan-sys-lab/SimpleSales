/**
 * Telemetry routes.
 *
 * Mounted at /api/telemetry, protected by the OIDC auth middleware mounted at
 * /api in index.ts. Every read/write is scoped to the caller's tenant
 * (req.user.tenantId).
 */
import { Request, Response, Router } from 'express';
import crypto from 'node:crypto';
import { asyncHandler } from '../lib/http';
import { parseBody } from '../lib/validation';
import { ingestTelemetrySchema, telemetryQuerySchema, churnSnapshotSchema, ingestSupportSchema } from '../lib/validation';
import { getD1DatabaseBinding, prisma } from '../lib/prisma';
import { broadcastAll } from '../services/live_broker';
import { broadcastAdmin } from '../services/admin_live_broker';
import {
  OWNER_SYNC_FAILURE_EVENT,
  OWNER_SYNC_SUCCESS_EVENT,
} from '../lib/owner_sync_health';

const router = Router();

function safeReplayRoute(raw: string | null | undefined): string | null {
  if (!raw) return null;
  const pathname = raw.split(/[?#]/, 1)[0];
  return pathname.split('/').map((segment) => {
    if (!segment) return segment;
    if (segment.includes('@') || /^\+?\d{6,}$/.test(segment) || /^[0-9a-f]{8}-[0-9a-f-]{27,}$/i.test(segment) || segment.length > 48) return ':id';
    return segment;
  }).join('/').slice(0, 200);
}

// ---------------------------------------------------------------------------
// POST /api/telemetry/events — ingest a batch of device telemetry events
// ---------------------------------------------------------------------------

router.post(
  '/events',
  asyncHandler(async (req: Request, res: Response) => {
    const { events } = parseBody(ingestTelemetrySchema, req.body);
    const tenantId = req.user!.tenantId;
    const defaultAt = new Date();
    const data = events.map((event: any) => ({
      clientEventId: event.clientEventId ?? null,
      tenantId,
      deviceId: event.deviceId ? crypto.createHash('sha256').update(`${tenantId}\0${event.deviceId}`).digest('hex') : null,
      sessionJti: req.auth?.jti ?? null,
      name: event.name,
      at: event.at ? new Date(event.at) : defaultAt,
      route: safeReplayRoute(event.route),
      // Details may contain free text on older clients. Keep the admin replay
      // limited to names and routes, never user-entered content.
      detail: null,
    }));
    const clientEventIds = [...new Set(data.flatMap((event) => event.clientEventId ? [event.clientEventId] : []))];
    const existingEvents = clientEventIds.length > 0
      ? await prisma.telemetryEvent.findMany({
        where: { clientEventId: { in: clientEventIds } },
        select: { clientEventId: true },
      })
      : [];
    const existingIds = new Set(existingEvents.map((event) => event.clientEventId));
    const seenIds = new Set<string>();
    const newEvents = data.filter((event) => {
      if (!event.clientEventId) return true;
      if (existingIds.has(event.clientEventId) || seenIds.has(event.clientEventId)) return false;
      seenIds.add(event.clientEventId);
      return true;
    });
    const result = newEvents.length > 0
      ? await prisma.telemetryEvent.createMany({ data: newEvents })
      : { count: 0 };
    if (result.count > 0) {
      const receivedAt = new Date().toISOString();
      await broadcastAdmin({
        type: 'telemetry_event_ingested',
        requiredPermission: 'sessions:read',
        tenantId,
        events: newEvents.map((event) => ({
          id: `live:${crypto.randomUUID()}`,
          tenantId: event.tenantId,
          tenant: null,
          sessionJti: event.sessionJti,
          deviceId: event.deviceId,
          name: event.name,
          at: event.at.toISOString(),
          route: event.route,
          createdAt: receivedAt,
        })),
        at: receivedAt,
      });
      if (newEvents.some((event) =>
        event.name === OWNER_SYNC_SUCCESS_EVENT || event.name === OWNER_SYNC_FAILURE_EVENT,
      )) {
        await broadcastAdmin({
          type: 'admin_data_changed',
          resources: ['sync-health'],
          requiredPermissions: ['analytics:read'],
          at: receivedAt,
        });
      }
    }
    return res.status(201).json({ ingested: result.count });
  })
);

// ---------------------------------------------------------------------------
// GET /api/telemetry/events — list telemetry events for the caller's tenant
// ---------------------------------------------------------------------------

router.get(
  '/events',
  asyncHandler(async (req: Request, res: Response) => {
    const { from, to, name, deviceId, limit } = parseBody(telemetryQuerySchema, req.query);
    const tenantId = req.user!.tenantId;

    const dateFilter: Record<string, unknown> = {};
    if (from) dateFilter.gte = from;
    if (to) dateFilter.lte = to;

    const where: Record<string, unknown> = { tenantId };
    if (Object.keys(dateFilter).length > 0) where.at = dateFilter;
    if (name) where.name = name;
    if (deviceId) where.deviceId = deviceId;

    const found = await prisma.telemetryEvent.findMany({
      where,
      orderBy: { at: 'desc' },
      take: limit,
    });
    return res.json({ events: found, count: found.length });
  })
);

// ---------------------------------------------------------------------------
// POST /api/telemetry/churn — upsert a churn snapshot for the caller's tenant
// ---------------------------------------------------------------------------

router.post(
  '/churn',
  asyncHandler(async (req: Request, res: Response) => {
    const { deviceId, date, streakDays, daysSinceLastActive, totalSessions, risk, score } = parseBody(
      churnSnapshotSchema,
      req.body,
    );
    const tenantId = req.user!.tenantId;
    const snapshotDate = new Date(date);

    const existing = await prisma.churnSnapshot.findFirst({
      where: { tenantId, deviceId, date: snapshotDate },
    });

    if (existing) {
      await prisma.churnSnapshot.update({
        where: { id: existing.id },
        data: {
          streakDays,
          daysSinceLastActive,
          totalSessions,
          risk,
          score,
          computedAt: new Date(),
        },
      });
    } else {
      await prisma.churnSnapshot.create({
        data: {
          tenantId,
          deviceId,
          date: snapshotDate,
          streakDays,
          daysSinceLastActive,
          totalSessions,
          risk,
          score,
        },
      });
    }

    return res.json({ upserted: true });
  })
);


// ---------------------------------------------------------------------------
// POST /api/telemetry/support — ingest a batch of support tickets / requests
// ---------------------------------------------------------------------------

router.post(
  '/support',
  asyncHandler(async (req: Request, res: Response) => {
    const { items } = parseBody(ingestSupportSchema, req.body);
    const tenantId = req.user!.tenantId;
    const db = getD1DatabaseBinding();
    const acceptedIds: string[] = [];
    const statements = items.map((item) => {
      const clientTicketId = item.clientTicketId ?? crypto.randomUUID();
      const id = crypto.createHash('sha256')
        .update(`${tenantId}\0${clientTicketId}`)
        .digest('hex');
      const createdAt = item.createdAt
        ? new Date(item.createdAt).toISOString()
        : new Date().toISOString();
      acceptedIds.push(clientTicketId);
      return db.prepare(`
        INSERT INTO support_tickets (
          id, tenant_id, device_id, type, title, description, status, created_at, updated_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
          status = excluded.status,
          updated_at = excluded.updated_at
      `).bind(
        id,
        tenantId,
        item.deviceId ?? null,
        item.type,
        item.title,
        item.description,
        item.status,
        createdAt,
        new Date().toISOString(),
      );
    });
    const results = await db.batch(statements);
    const ingested = results.reduce(
      (total, result) => total + (result.meta.changes ?? 0),
      0,
    );
    if (items.some((item) => item.type === 'request' &&
        item.title.toLowerCase().includes('subscription'))) {
      broadcastAll({
        type: 'subscription_quote_requested',
        tenantId,
        at: new Date().toISOString(),
      });
      await broadcastAdmin({
        type: 'subscription_quote_requested',
        tenantId,
        at: new Date().toISOString(),
      });
    }
    return res.status(201).json({ ingested, acceptedIds });
  })
);

export default router;

