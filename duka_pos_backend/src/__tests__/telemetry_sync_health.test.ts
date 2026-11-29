import express from 'express';
import supertest from 'supertest';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';

const mocks = vi.hoisted(() => ({
  prisma: {
    telemetryEvent: {
      findMany: vi.fn(),
      createMany: vi.fn(),
    },
  },
  broadcastAdmin: vi.fn(),
}));

vi.mock('../lib/prisma', () => ({
  prisma: mocks.prisma,
  getD1DatabaseBinding: vi.fn(),
}));
vi.mock('../services/admin_live_broker', () => ({
  broadcastAdmin: mocks.broadcastAdmin,
}));
vi.mock('../services/live_broker', () => ({
  broadcastAll: vi.fn(),
}));

describe('sync-health telemetry ingestion', () => {
  let app: express.Express;

  beforeAll(async () => {
    const { default: telemetryRoutes } = await import('../routes/telemetry');
    app = express();
    app.use(express.json());
    app.use((req, _res, next) => {
      Object.assign(req, { user: { tenantId: 'tenant-1' } });
      next();
    });
    app.use('/telemetry', telemetryRoutes);
  });

  beforeEach(() => {
    vi.clearAllMocks();
    mocks.prisma.telemetryEvent.findMany.mockResolvedValue([]);
    mocks.prisma.telemetryEvent.createMany.mockResolvedValue({ count: 1 });
    mocks.broadcastAdmin.mockResolvedValue(undefined);
  });

  it('broadcasts only a scoped invalidation for an uploaded sync outcome', async () => {
    const response = await supertest(app)
      .post('/telemetry/events')
      .send({
        events: [{
          clientEventId: 'sync-event-1',
          deviceId: 'raw-device-id',
          name: 'owner_sync_failure',
          at: '2026-11-29T10:00:00.000Z',
          route: '/sync/sales',
          detail: 'private error text must never be persisted',
        }],
      });

    expect(response.status).toBe(201);
    expect(mocks.prisma.telemetryEvent.createMany).toHaveBeenCalledWith({
      data: [expect.objectContaining({
        name: 'owner_sync_failure',
        route: '/sync/sales',
        detail: null,
        deviceId: expect.not.stringContaining('raw-device-id'),
      })],
    });
    expect(mocks.broadcastAdmin).toHaveBeenCalledWith(expect.objectContaining({
      type: 'admin_data_changed',
      resources: ['sync-health'],
      requiredPermissions: ['analytics:read'],
    }));
    expect(JSON.stringify(mocks.broadcastAdmin.mock.calls)).not.toContain('private error text');
  });

  it('does not publish sync-health invalidations for ordinary app events', async () => {
    const response = await supertest(app)
      .post('/telemetry/events')
      .send({
        events: [{
          clientEventId: 'app-event-1',
          name: 'app_open',
          at: '2026-11-29T10:00:00.000Z',
        }],
      });

    expect(response.status).toBe(201);
    expect(mocks.broadcastAdmin).toHaveBeenCalledOnce();
    expect(mocks.broadcastAdmin).toHaveBeenCalledWith(expect.objectContaining({
      type: 'telemetry_event_ingested',
    }));
  });
});
