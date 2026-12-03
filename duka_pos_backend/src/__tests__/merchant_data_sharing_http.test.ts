import express from 'express';
import supertest from 'supertest';
import { afterEach, describe, expect, it, vi } from 'vitest';

describe('merchant data-sharing deployment gate', () => {
  afterEach(() => {
    vi.unstubAllEnvs();
    vi.resetModules();
  });

  it('rejects direct grant creation when recipient access is disabled', async () => {
    vi.stubEnv('MERCHANT_DATA_SHARING_ENABLED', 'false');
    vi.resetModules();
    const { default: dataSharingRoutes } = await import('../routes/tenant_data_sharing');
    const app = express();
    app.use(express.json());
    app.use('/tenant/data-sharing', dataSharingRoutes);

    const response = await supertest(app)
      .post('/tenant/data-sharing/grants')
      .send({});

    expect(response.status).toBe(423);
    expect(response.body.error).toContain('disabled by deployment policy');
  });
});
