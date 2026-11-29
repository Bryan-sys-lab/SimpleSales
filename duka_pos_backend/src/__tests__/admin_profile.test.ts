import express from 'express';
import supertest from 'supertest';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { errorHandler } from '../lib/http';

const mocks = vi.hoisted(() => ({
  prisma: {
    systemSettings: { findUnique: vi.fn(), upsert: vi.fn() },
    adminKey: { findUnique: vi.fn() },
  },
  auth: { sub: 'admin:admin-1', email: 'admin@example.com' },
  adminAccess: {
    isSuperAdmin: false,
    keyId: 'admin-1' as string | null,
    department: 'Sales',
  },
  recordAuthAuditEvent: vi.fn(),
  getProfilePhotoUploadUrl: vi.fn(),
  getProfilePhotoDownloadUrl: vi.fn(),
  getProfilePhotoMetadata: vi.fn(),
  deleteProfilePhoto: vi.fn(),
  isR2Configured: vi.fn(),
}));

vi.mock('../lib/prisma', () => ({ prisma: mocks.prisma }));
vi.mock('../lib/auth_audit', () => ({
  recordAuthAuditEvent: mocks.recordAuthAuditEvent,
}));
vi.mock('../lib/r2', () => ({
  deleteProfilePhoto: mocks.deleteProfilePhoto,
  getProfilePhotoDownloadUrl: mocks.getProfilePhotoDownloadUrl,
  getProfilePhotoMetadata: mocks.getProfilePhotoMetadata,
  getProfilePhotoUploadUrl: mocks.getProfilePhotoUploadUrl,
  isR2Configured: mocks.isR2Configured,
}));
vi.mock('../middleware/auth', () => ({
  systemAdminMiddleware: (req: express.Request, _res: express.Response, next: () => void) => {
    req.auth = mocks.auth;
    (req as express.Request & { adminAccess: unknown }).adminAccess = mocks.adminAccess;
    next();
  },
}));

describe('admin self-service profile', () => {
  let app: express.Express;

  beforeAll(async () => {
    const { default: adminProfileRoutes } = await import('../routes/admin_profile');
    app = express();
    app.use(express.json());
    app.use('/api/admin/profile', adminProfileRoutes);
    app.use(errorHandler);
  });

  beforeEach(() => {
    vi.clearAllMocks();
    mocks.auth = { sub: 'admin:admin-1', email: 'admin@example.com' };
    mocks.adminAccess = {
      isSuperAdmin: false,
      keyId: 'admin-1',
      department: 'Sales',
    };
    mocks.prisma.systemSettings.findUnique.mockResolvedValue(null);
    mocks.prisma.systemSettings.upsert.mockResolvedValue({});
    mocks.prisma.adminKey.findUnique.mockResolvedValue({
      email: 'admin@example.com',
      phone: '+254700000000',
      department: 'Sales',
      role: 'manager',
    });
    mocks.recordAuthAuditEvent.mockResolvedValue(undefined);
    mocks.getProfilePhotoUploadUrl.mockResolvedValue({
      key: 'profile-photos/admin-admin_admin-1/1-avatar.png',
      uploadUrl: 'https://r2.example/upload',
      expiresIn: 300,
    });
    mocks.getProfilePhotoDownloadUrl.mockResolvedValue({
      downloadUrl: 'https://r2.example/avatar.png?signature=temporary',
      expiresIn: 3600,
    });
    mocks.getProfilePhotoMetadata.mockResolvedValue({
      size: 1024,
      contentType: 'image/png',
    });
    mocks.deleteProfilePhoto.mockResolvedValue(undefined);
    mocks.isR2Configured.mockReturnValue(true);
  });

  it('returns account details and an empty editable profile', async () => {
    const response = await supertest(app).get('/api/admin/profile');

    expect(response.status).toBe(200);
    expect(response.body.account).toMatchObject({
      email: null,
      phone: null,
      department: 'Sales',
      role: 'manager',
    });
    expect(response.body.profile).toEqual({
      displayName: null,
      jobTitle: null,
      bio: null,
      photoUrl: null,
    });
    expect(response.headers['cache-control']).toBe('no-store');
  });

  it('supports a system administrator profile without a department-admin key', async () => {
    mocks.auth = { sub: 'super-admin', email: 'root@example.com' };
    mocks.adminAccess = {
      isSuperAdmin: true,
      keyId: null,
      department: 'system',
    };

    const response = await supertest(app).get('/api/admin/profile');

    expect(response.status).toBe(200);
    expect(response.body.account).toMatchObject({
      email: null,
      department: 'system',
      role: 'super_admin',
      phone: null,
    });
    expect(mocks.prisma.adminKey.findUnique).not.toHaveBeenCalled();
  });

  it('persists editable fields under the signed-in administrator identity', async () => {
    const response = await supertest(app)
      .patch('/api/admin/profile')
      .send({ displayName: 'Ada Admin', jobTitle: 'Regional lead', bio: 'Sales operations.' });

    expect(response.status).toBe(200);
    const upsert = mocks.prisma.systemSettings.upsert.mock.calls[0][0];
    expect(upsert.where.key).toBe('admin_profile:admin:admin-1');
    expect(JSON.parse(upsert.create.value)).toEqual({
      displayName: 'Ada Admin',
      jobTitle: 'Regional lead',
      bio: 'Sales operations.',
      photoKey: null,
    });
    expect(mocks.recordAuthAuditEvent).toHaveBeenCalledWith(expect.objectContaining({
      eventType: 'admin_profile_updated',
      actorId: 'admin:admin-1',
      outcome: 'success',
    }));
  });

  it('creates an R2 upload URL within the administrator-specific photo prefix', async () => {
    const response = await supertest(app)
      .post('/api/admin/profile/photo/upload-url')
      .send({ fileName: 'avatar.png', contentType: 'image/png' });

    expect(response.status).toBe(200);
    expect(mocks.getProfilePhotoUploadUrl).toHaveBeenCalledWith({
      userId: 'admin-admin_admin-1',
      fileName: 'avatar.png',
      contentType: 'image/png',
    });
  });

  it('rejects another administrator photo key and does not persist it', async () => {
    const response = await supertest(app)
      .post('/api/admin/profile/photo/confirm')
      .send({ key: 'profile-photos/admin-admin_other/photo.png' });

    expect(response.status).toBe(400);
    expect(mocks.getProfilePhotoMetadata).not.toHaveBeenCalled();
    expect(mocks.prisma.systemSettings.upsert).not.toHaveBeenCalled();
  });

  it('confirms only a valid uploaded image and stores its R2 object key', async () => {
    const response = await supertest(app)
      .post('/api/admin/profile/photo/confirm')
      .send({ key: 'profile-photos/admin-admin_admin-1/1-avatar.png' });

    expect(response.status).toBe(200);
    expect(response.body.photoUrl).toBe('https://r2.example/avatar.png?signature=temporary');
    expect(mocks.prisma.systemSettings.upsert).toHaveBeenCalledWith(expect.objectContaining({
      where: { key: 'admin_profile:admin:admin-1' },
      update: {
        value: JSON.stringify({
          displayName: null,
          jobTitle: null,
          bio: null,
          photoKey: 'profile-photos/admin-admin_admin-1/1-avatar.png',
        }),
      },
    }));
  });

  it('rejects uploaded images larger than the profile photo limit', async () => {
    mocks.getProfilePhotoMetadata.mockResolvedValue({
      size: 5 * 1024 * 1024 + 1,
      contentType: 'image/png',
    });

    const response = await supertest(app)
      .post('/api/admin/profile/photo/confirm')
      .send({ key: 'profile-photos/admin-admin_admin-1/large.png' });

    expect(response.status).toBe(400);
    expect(mocks.prisma.systemSettings.upsert).not.toHaveBeenCalled();
    expect(mocks.deleteProfilePhoto).toHaveBeenCalledWith(
      'profile-photos/admin-admin_admin-1/large.png',
      undefined,
    );
  });

  it('deletes the photo before clearing its persisted reference', async () => {
    mocks.prisma.systemSettings.findUnique.mockResolvedValue({
      value: JSON.stringify({
        displayName: 'Ada Admin',
        jobTitle: null,
        bio: null,
        photoKey: 'profile-photos/admin-admin_admin-1/avatar.png',
      }),
    });

    const response = await supertest(app).delete('/api/admin/profile/photo');

    expect(response.status).toBe(200);
    expect(mocks.deleteProfilePhoto).toHaveBeenCalledWith(
      'profile-photos/admin-admin_admin-1/avatar.png',
      undefined,
    );
    expect(mocks.deleteProfilePhoto.mock.invocationCallOrder[0])
      .toBeLessThan(mocks.prisma.systemSettings.upsert.mock.invocationCallOrder[0]);
    expect(JSON.parse(mocks.prisma.systemSettings.upsert.mock.calls[0][0].update.value)).toEqual({
      displayName: 'Ada Admin',
      jobTitle: null,
      bio: null,
      photoKey: null,
    });
  });

  it('keeps the photo reference when R2 deletion fails', async () => {
    mocks.prisma.systemSettings.findUnique.mockResolvedValue({
      value: JSON.stringify({
        displayName: null,
        jobTitle: null,
        bio: null,
        photoKey: 'profile-photos/admin-admin_admin-1/avatar.png',
      }),
    });
    mocks.deleteProfilePhoto.mockRejectedValue(new Error('R2 unavailable'));

    const response = await supertest(app).delete('/api/admin/profile/photo');

    expect(response.status).toBe(500);
    expect(mocks.prisma.systemSettings.upsert).not.toHaveBeenCalled();
  });
});
