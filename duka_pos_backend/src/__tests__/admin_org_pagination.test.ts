import express from 'express';
import supertest from 'supertest';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { errorHandler } from '../lib/http';

const mocks = vi.hoisted(() => ({
  prisma: {
    adminTask: { findMany: vi.fn() },
    adminKey: { findMany: vi.fn() },
  },
  database: { prepare: vi.fn(), batch: vi.fn() },
  access: {
    isSuperAdmin: true,
    keyId: null,
    department: 'system',
  },
}));

vi.mock('../lib/prisma', () => ({
  prisma: mocks.prisma,
  getD1DatabaseBinding: () => mocks.database,
}));
vi.mock('../lib/admin_audit_d1', () => ({
  prepareAdminAudit: vi.fn(),
}));
vi.mock('../middleware/auth', () => ({
  systemAdminMiddleware: (req: express.Request, _res: unknown, next: () => void) => {
    req.adminAccess = mocks.access;
    next();
  },
}));

describe('admin organization list pagination', () => {
  let app: express.Express;

  beforeAll(async () => {
    const { default: adminOrgRoutes } = await import('../routes/admin_org');
    app = express();
    app.use(express.json());
    app.use('/admin/org', adminOrgRoutes);
    app.use(errorHandler);
  });

  beforeEach(() => {
    vi.clearAllMocks();
    mocks.access = { isSuperAdmin: true, keyId: null, department: 'system' };
  });

  it('paginates team tasks in deterministic order', async () => {
    const tasks = ['task-1', 'task-2'].map((id) => ({
      id,
      title: 'Reconcile stock',
      description: null,
      department: 'Operations',
      status: 'assigned',
      createdBy: 'admin-1',
      assigneeKeyId: 'admin-2',
      dueAt: null,
      createdAt: new Date('2026-11-28T12:00:00.000Z'),
      updatedAt: new Date('2026-11-28T12:00:00.000Z'),
      assignee: { id: 'admin-2', department: 'Operations', role: 'worker', parentKeyId: null },
    }));
    mocks.prisma.adminTask.findMany.mockResolvedValueOnce(tasks).mockResolvedValueOnce([tasks[1]]);

    const firstPage = await supertest(app).get('/admin/org/tasks?limit=1');

    expect(firstPage.status).toBe(200);
    expect(firstPage.body.tasks.map((task: { id: string }) => task.id)).toEqual(['task-1']);
    expect(firstPage.body.nextCursor).toBe('task-1');
    expect(mocks.prisma.adminTask.findMany).toHaveBeenNthCalledWith(1, expect.objectContaining({
      where: {},
      orderBy: [{ status: 'asc' }, { createdAt: 'desc' }, { id: 'desc' }],
      take: 2,
    }));

    const secondPage = await supertest(app).get('/admin/org/tasks?limit=1&cursor=task-1');

    expect(secondPage.status).toBe(200);
    expect(secondPage.body.tasks.map((task: { id: string }) => task.id)).toEqual(['task-2']);
    expect(secondPage.body.nextCursor).toBeNull();
    expect(mocks.prisma.adminTask.findMany).toHaveBeenNthCalledWith(2, expect.objectContaining({
      cursor: { id: 'task-1' },
      skip: 1,
      take: 2,
    }));
  });

  it('paginates direct reports without changing their scope', async () => {
    const reports = ['report-1', 'report-2'].map((id) => ({
      id,
      department: 'Operations',
      role: 'worker',
      permissions: ['tasks:read'],
      canRecruit: false,
      canMintKeys: false,
      canAssignTasks: false,
      createdBy: 'admin-1',
      createdAt: new Date('2026-11-28T12:00:00.000Z'),
      usedAt: null,
      expiresAt: new Date('2026-12-28T12:00:00.000Z'),
      revokedAt: null,
      parentKeyId: 'admin-1',
    }));
    mocks.access = { isSuperAdmin: false, keyId: 'admin-1', department: 'Operations' };
    mocks.prisma.adminKey.findMany.mockResolvedValueOnce(reports).mockResolvedValueOnce([reports[1]]);

    const firstPage = await supertest(app).get('/admin/org/reports?limit=1');

    expect(firstPage.status).toBe(200);
    expect(firstPage.body.reports.map((report: { id: string }) => report.id)).toEqual(['report-1']);
    expect(firstPage.body.nextCursor).toBe('report-1');
    expect(mocks.prisma.adminKey.findMany).toHaveBeenNthCalledWith(1, expect.objectContaining({
      where: { department: 'Operations', parentKeyId: 'admin-1' },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      take: 2,
    }));

    const secondPage = await supertest(app).get('/admin/org/reports?limit=1&cursor=report-1');

    expect(secondPage.status).toBe(200);
    expect(secondPage.body.reports.map((report: { id: string }) => report.id)).toEqual(['report-2']);
    expect(secondPage.body.nextCursor).toBeNull();
    expect(mocks.prisma.adminKey.findMany).toHaveBeenNthCalledWith(2, expect.objectContaining({
      where: { department: 'Operations', parentKeyId: 'admin-1' },
      cursor: { id: 'report-1' },
      skip: 1,
      take: 2,
    }));
  });
});
