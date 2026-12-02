import express from 'express';
import supertest from 'supertest';
import { beforeEach, describe, expect, it, vi } from 'vitest';

const mocks = vi.hoisted(() => ({
  counters: new Map<string, { windowStart: number; count: number }>(),
}));

vi.mock('../lib/prisma', () => ({
  getD1DatabaseBinding: () => ({
    prepare: (sql: string) => ({
      bind: (...values: unknown[]) => ({
        first: async () => {
          if (!sql.includes('RETURNING request_count')) return null;
          const [keyHash, windowStart] = values as [string, number, number];
          const current = mocks.counters.get(keyHash);
          const next = {
            windowStart,
            count: current?.windowStart === windowStart ? current.count + 1 : 1,
          };
          mocks.counters.set(keyHash, next);
          return { request_count: next.count };
        },
        run: async () => {
          if (sql.includes('SET request_count = MAX')) {
            const [keyHash, windowStart] = values as [string, number];
            const current = mocks.counters.get(keyHash);
            if (current?.windowStart === windowStart) current.count = Math.max(0, current.count - 1);
          }
          return { meta: { changes: 1 } };
        },
      }),
    }),
  }),
}));

import { _resetSimpleRateLimitStoresForTests, simpleRateLimit } from '../lib/simple_rate_limit';

describe('shared rate limiting', () => {
  beforeEach(() => {
    mocks.counters.clear();
    _resetSimpleRateLimitStoresForTests();
    process.env.AUTH_JWT_SECRET = 'test-secret-at-least-32-bytes-long-xxxxxxxx';
  });

  it('enforces a shared counter across limiter instances without storing the raw key', async () => {
    const app = express();
    app.get('/first', simpleRateLimit('login', {
      windowMs: 60_000,
      limit: 1,
      keyGenerator: () => 'user@example.test',
      sharedStore: true,
    }), (_req, res) => res.sendStatus(204));
    app.get('/second', simpleRateLimit('login', {
      windowMs: 60_000,
      limit: 1,
      keyGenerator: () => 'user@example.test',
      sharedStore: true,
    }), (_req, res) => res.sendStatus(204));

    await supertest(app).get('/first').expect(204);
    _resetSimpleRateLimitStoresForTests();
    const blocked = await supertest(app).get('/second').expect(429);

    expect(blocked.body.code).toBe('RATE_LIMITED');
    expect([...mocks.counters.keys()]).toHaveLength(1);
    expect([...mocks.counters.keys()][0]).not.toContain('user@example.test');
  });

  it('resets the shared counter at the next fixed window', async () => {
    const app = express();
    app.get('/login', simpleRateLimit('windowed-login', {
      windowMs: 60_000,
      limit: 1,
      keyGenerator: () => 'same-client',
      sharedStore: true,
    }), (_req, res) => res.sendStatus(204));

    await supertest(app).get('/login').expect(204);
    await supertest(app).get('/login').expect(429);

    const priorDateNow = Date.now;
    vi.spyOn(Date, 'now').mockReturnValue(priorDateNow() + 60_000);
    await supertest(app).get('/login').expect(204);
    vi.restoreAllMocks();
  });
});
