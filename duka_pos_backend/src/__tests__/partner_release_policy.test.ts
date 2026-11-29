import express from 'express';
import supertest from 'supertest';
import { beforeAll, describe, expect, it, vi } from 'vitest';
import { errorHandler } from '../lib/http';

const mocks = vi.hoisted(() => ({
  prisma: {
    partnerCredential: { findUnique: vi.fn() },
    partnerGrant: { findFirst: vi.fn() },
    commercialContribution: { findMany: vi.fn() },
  },
}));

vi.mock('../lib/prisma', () => ({ prisma: mocks.prisma }));

describe('commercial partner release policy', () => {
  let app: express.Express;

  beforeAll(async () => {
    const { default: routes } = await import('../routes/partner');
    app = express();
    app.use(express.json());
    app.use('/partner', routes);
    app.use(errorHandler);
  });

  it('blocks partner data delivery before credential or source-row reads while release is disabled', async () => {
    const response = await supertest(app)
      .get('/partner/data-products/manufacturer_category_brand_demand?snapshotId=snapshot-1')
      .set('x-partner-key', 'credential');
    expect(response.status).toBe(423);
    expect(mocks.prisma.partnerCredential.findUnique).not.toHaveBeenCalled();
    expect(mocks.prisma.partnerGrant.findFirst).not.toHaveBeenCalled();
    expect(mocks.prisma.commercialContribution.findMany).not.toHaveBeenCalled();
  });
});
