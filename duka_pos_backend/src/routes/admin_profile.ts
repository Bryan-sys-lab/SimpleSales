import { Router, type Request } from 'express';
import { z } from 'zod';
import { recordAuthAuditEvent } from '../lib/auth_audit';
import { asyncHandler } from '../lib/http';
import {
  deleteProfilePhoto,
  getProfilePhotoDownloadUrl,
  getProfilePhotoMetadata,
  getProfilePhotoUploadUrl,
  isR2Configured,
  type ProfileImageStorage,
} from '../lib/r2';
import { log } from '../lib/observability';
import { prisma } from '../lib/prisma';
import { parseBody } from '../lib/validation';
import { systemAdminMiddleware } from '../middleware/auth';
import { simpleRateLimit } from '../lib/simple_rate_limit';

const router = Router();
const MAX_PROFILE_PHOTO_BYTES = 5 * 1024 * 1024;
const allowedPhotoTypes = ['image/jpeg', 'image/png', 'image/webp'] as const;
const allowedPhotoTypeSet: ReadonlySet<string> = new Set(allowedPhotoTypes);
const emptyProfile = {
  displayName: null,
  jobTitle: null,
  bio: null,
  photoKey: null,
};

const profileSchema = z.object({
  displayName: z.string().max(80).nullable(),
  jobTitle: z.string().max(100).nullable(),
  bio: z.string().max(500).nullable(),
  photoKey: z.string().max(512).nullable(),
}).strict();

const profileUpdateSchema = z.object({
  displayName: z.string().trim().max(80).optional(),
  jobTitle: z.string().trim().max(100).optional(),
  bio: z.string().trim().max(500).optional(),
}).strict().refine((value) => Object.keys(value).length > 0);

const uploadUrlSchema = z.object({
  fileName: z.string().trim().min(1).max(255),
  contentType: z.enum(allowedPhotoTypes),
}).strict();

const confirmUploadSchema = z.object({
  key: z.string().trim().min(1).max(512),
}).strict();

const photoUploadLimiter = simpleRateLimit('admin:profile-photo', {
  windowMs: 15 * 60 * 1000,
  limit: 10,
  standardHeaders: 'draft-7',
  legacyHeaders: false,
});

function subjectFor(req: Request): string | null {
  return typeof req.auth?.sub === 'string' && req.auth.sub.length > 0
    ? req.auth.sub
    : null;
}

function photoOwner(subject: string): string {
  return `admin-${subject.replace(/[^a-zA-Z0-9._-]/g, '_')}`;
}

function ownedPhotoKey(subject: string, key: string): boolean {
  return key.startsWith(`profile-photos/${photoOwner(subject)}/`) &&
    !key.includes('..') &&
    !key.includes('\\');
}

function getProfileImageStorage(req: Request): ProfileImageStorage | undefined {
  return (req as Request & { profileImageStorage?: ProfileImageStorage }).profileImageStorage;
}

function settingsKey(subject: string): string {
  return `admin_profile:${subject}`;
}

async function readProfile(subject: string) {
  const setting = await prisma.systemSettings.findUnique({
    where: { key: settingsKey(subject) },
    select: { value: true },
  });
  if (!setting) return emptyProfile;

  let value: unknown;
  try {
    value = JSON.parse(setting.value);
  } catch {
    throw new Error('Stored administrator profile is malformed');
  }
  const profile = profileSchema.parse(value);
  if (profile.photoKey && !ownedPhotoKey(subject, profile.photoKey)) {
    throw new Error('Stored administrator photo reference is invalid');
  }
  return profile;
}

async function saveProfile(subject: string, profile: z.infer<typeof profileSchema>) {
  await prisma.systemSettings.upsert({
    where: { key: settingsKey(subject) },
    create: {
      key: settingsKey(subject),
      value: JSON.stringify(profile),
      description: 'Administrator self-service profile',
    },
    update: { value: JSON.stringify(profile) },
  });
}

async function photoUrl(subject: string, key: string | null): Promise<string | null> {
  if (!key) return null;
  if (!ownedPhotoKey(subject, key)) {
    throw new Error('Stored administrator photo reference is invalid');
  }
  return (await getProfilePhotoDownloadUrl(key)).downloadUrl;
}

router.use(systemAdminMiddleware);

router.get('/', asyncHandler(async (req, res) => {
  const subject = subjectFor(req);
  if (!subject) return res.status(401).json({ error: 'Administrator session required' });

  const access = req.adminAccess;
  const account = access?.keyId
    ? await prisma.adminKey.findUnique({
        where: { id: access.keyId },
        select: { department: true, role: true },
      })
    : null;
  if (access?.keyId && !account) {
    return res.status(403).json({ error: 'Administrator account is no longer available' });
  }

  const profile = await readProfile(subject);
  res.setHeader('cache-control', 'no-store');
  return res.json({
    profile: {
      displayName: profile.displayName,
      jobTitle: profile.jobTitle,
      bio: profile.bio,
      photoUrl: await photoUrl(subject, profile.photoKey),
    },
    account: {
      email: null,
      phone: null,
      department: account?.department ?? access?.department ?? 'System',
      role: account?.role ?? (access?.isSuperAdmin ? 'super_admin' : 'department_admin'),
    },
  });
}));

router.patch('/', asyncHandler(async (req, res) => {
  const subject = subjectFor(req);
  if (!subject) return res.status(401).json({ error: 'Administrator session required' });
  const input = parseBody(profileUpdateSchema, req.body);
  const current = await readProfile(subject);
  const updated = profileSchema.parse({
    ...current,
    ...(input.displayName !== undefined && { displayName: input.displayName || null }),
    ...(input.jobTitle !== undefined && { jobTitle: input.jobTitle || null }),
    ...(input.bio !== undefined && { bio: input.bio || null }),
  });
  await saveProfile(subject, updated);
  await recordAuthAuditEvent({
    eventType: 'admin_profile_updated',
    actorType: 'admin',
    actorId: subject,
    outcome: 'success',
    email: req.auth?.email,
    ip: req.ip,
    requestId: req.requestId,
    userAgent: req.header('user-agent') || undefined,
    metadata: { changedFields: Object.keys(input) },
  });
  res.setHeader('cache-control', 'no-store');
  return res.json({
    profile: {
      displayName: updated.displayName,
      jobTitle: updated.jobTitle,
      bio: updated.bio,
    },
  });
}));

router.post('/photo/upload-url', photoUploadLimiter, asyncHandler(async (req, res) => {
  const subject = subjectFor(req);
  if (!subject) return res.status(401).json({ error: 'Administrator session required' });
  const input = parseBody(uploadUrlSchema, req.body);
  if (!isR2Configured()) {
    return res.status(503).json({ error: 'Profile photo storage is not configured' });
  }
  const upload = await getProfilePhotoUploadUrl({
    userId: photoOwner(subject),
    fileName: input.fileName,
    contentType: input.contentType,
  });
  res.setHeader('cache-control', 'no-store');
  return res.json(upload);
}));

router.post('/photo/confirm', asyncHandler(async (req, res) => {
  const subject = subjectFor(req);
  if (!subject) return res.status(401).json({ error: 'Administrator session required' });
  const { key } = parseBody(confirmUploadSchema, req.body);
  if (!ownedPhotoKey(subject, key)) {
    return res.status(400).json({ error: 'Uploaded profile photo does not belong to this administrator' });
  }

  const metadata = await getProfilePhotoMetadata(key, getProfileImageStorage(req));
  if (
    !metadata ||
    metadata.size === null ||
    metadata.size < 1 ||
    metadata.size > MAX_PROFILE_PHOTO_BYTES ||
    !allowedPhotoTypeSet.has(metadata.contentType ?? '')
  ) {
    if (metadata) {
      try {
        await deleteProfilePhoto(key, getProfileImageStorage(req));
      } catch (error) {
        log('warn', 'admin.profile.invalid_photo_cleanup_failed', {
          adminId: subject,
          message: error instanceof Error ? error.message : String(error),
        });
      }
    }
    return res.status(400).json({ error: 'Uploaded profile photo is invalid or exceeds 5 MB' });
  }

  const current = await readProfile(subject);
  const updated = profileSchema.parse({ ...current, photoKey: key });
  const signedUrl = await photoUrl(subject, key);
  await saveProfile(subject, updated);

  if (current.photoKey && current.photoKey !== key) {
    try {
      await deleteProfilePhoto(current.photoKey, getProfileImageStorage(req));
    } catch (error) {
      log('warn', 'admin.profile.old_photo_cleanup_failed', {
        adminId: subject,
        message: error instanceof Error ? error.message : String(error),
      });
    }
  }

  await recordAuthAuditEvent({
    eventType: 'admin_profile_photo_updated',
    actorType: 'admin',
    actorId: subject,
    outcome: 'success',
    email: req.auth?.email,
    ip: req.ip,
    requestId: req.requestId,
    userAgent: req.header('user-agent') || undefined,
  });
  res.setHeader('cache-control', 'no-store');
  return res.json({ photoUrl: signedUrl });
}));

router.delete('/photo', asyncHandler(async (req, res) => {
  const subject = subjectFor(req);
  if (!subject) return res.status(401).json({ error: 'Administrator session required' });
  const current = await readProfile(subject);
  if (!current.photoKey) return res.json({ deleted: true });

  const updated = profileSchema.parse({ ...current, photoKey: null });
  await deleteProfilePhoto(current.photoKey, getProfileImageStorage(req));
  await saveProfile(subject, updated);
  await recordAuthAuditEvent({
    eventType: 'admin_profile_photo_deleted',
    actorType: 'admin',
    actorId: subject,
    outcome: 'success',
    email: req.auth?.email,
    ip: req.ip,
    requestId: req.requestId,
    userAgent: req.header('user-agent') || undefined,
  });
  return res.json({ deleted: true });
}));

export default router;
