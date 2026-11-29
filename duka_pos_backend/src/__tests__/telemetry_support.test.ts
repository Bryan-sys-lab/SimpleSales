import express from 'express';
import crypto from 'node:crypto';
import supertest from 'supertest';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { errorHandler } from '../lib/http';

const mocks = vi.hoisted(() => ({
  database: {
    prepare: vi.fn(),
    batch: vi.fn(),
  },
  broadcastAll: vi.fn(),
  broadcastAdmin: vi.fn(),
}));

vi.mock('../lib/prisma', () => ({
  prisma: {},
  getD1DatabaseBinding: () => mocks.database,
}));
vi.mock('../services/live_broker', () => ({
  broadcastAll: mocks.broadcastAll,
}));
vi.mock('../services/admin_live_broker', () => ({
  broadcastAdmin: mocks.broadcastAdmin,
}));

describe('support ticket ingestion', () => {
  let app: express.Express;

  beforeAll(async () => {
    const { default: telemetryRoutes } = await import('../routes/telemetry');
    app = express();
    app.use(express.json());
    app.use('/telemetry', (req, _res, next) => {
      Object.assign(req, {
        user: { id: 'user-1', tenantId: 'tenant-1', role: 'admin' },
      });
      next();
    }, telemetryRoutes);
    app.use(errorHandler);
  });

  beforeEach(() => {
    vi.clearAllMocks();
    const statement = { bind: vi.fn() };
    statement.bind.mockReturnValue(statement);
    mocks.database.prepare.mockReturnValue(statement);
    mocks.database.batch.mockResolvedValue([{ meta: { changes: 1 } }]);
  });

  it('uses the client UUID as an idempotency key and acknowledges it', async () => {
    const clientTicketId = '95e46ef9-29f0-4cc7-a35e-0c5d360ec84c';
    const response = await supertest(app)
      .post('/telemetry/support')
      .send({
        items: [{
          clientTicketId,
          type: 'ticket',
          title: 'Printer offline',
          description: 'The printer will not connect.',
          status: 'open',
          createdAt: '2026-11-30T12:00:00.000Z',
        }],
      });

    expect(response.status).toBe(201);
    expect(response.body).toEqual({ ingested: 1, acceptedIds: [clientTicketId] });
    expect(mocks.database.prepare.mock.calls[0]?.[0]).toContain('ON CONFLICT(id)');
    expect(mocks.database.prepare.mock.results[0]?.value.bind).toHaveBeenCalledWith(
      crypto.createHash('sha256').update(`tenant-1\0${clientTicketId}`).digest('hex'),
      'tenant-1',
      null,
      'ticket',
      'Printer offline',
      'The printer will not connect.',
      'open',
      '2026-11-30T12:00:00.000Z',
      expect.any(String),
    );
  });

  it('acknowledges a retry without reporting a second insert', async () => {
    const clientTicketId = '95e46ef9-29f0-4cc7-a35e-0c5d360ec84c';
    mocks.database.batch.mockResolvedValue([{ meta: { changes: 0 } }]);

    const response = await supertest(app)
      .post('/telemetry/support')
      .send({
        items: [{
          clientTicketId,
          type: 'request',
          title: 'Sales export',
          description: 'Export sales for a date range.',
          status: 'open',
        }],
      });

    expect(response.status).toBe(201);
    expect(response.body).toEqual({ ingested: 0, acceptedIds: [clientTicketId] });
  });
});
