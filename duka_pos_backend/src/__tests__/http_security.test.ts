import express from 'express';
import supertest from 'supertest';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { errorHandler } from '../lib/http';
import { requestContext, safeErrorType } from '../lib/observability';

describe('HTTP security logging', () => {
  afterEach(() => vi.restoreAllMocks());

  it('only exposes a constrained exception type in operational logs', () => {
    const unsafe = new Error('database password=secret-value');
    unsafe.name = 'Secret-Type: token';

    expect(safeErrorType(unsafe)).toBe('Error');
    expect(safeErrorType('secret-value')).toBe('UnknownError');
  });

  it('replaces unsafe request IDs and does not log raw error messages', async () => {
    const errorLog = vi.spyOn(console, 'error').mockImplementation(() => undefined);
    vi.spyOn(console, 'log').mockImplementation(() => undefined);
    const app = express();
    app.use(requestContext);
    app.get('/failure', (_req, _res, next) => {
      next(new Error('database password=secret-value'));
    });
    app.use(errorHandler);

    const response = await supertest(app)
      .get('/failure')
      .set('x-request-id', 'unsafe request id');

    expect(response.status).toBe(500);
    expect(response.headers['x-request-id']).toMatch(/^[0-9a-f-]{36}$/i);
    expect(errorLog).toHaveBeenCalledOnce();
    expect(errorLog.mock.calls[0][0]).not.toContain('secret-value');
    expect(JSON.parse(errorLog.mock.calls[0][0])).toMatchObject({
      event: 'http.error',
      errorType: 'Error',
      status: 500,
    });
  });
});
