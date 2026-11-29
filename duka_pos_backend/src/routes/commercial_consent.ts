import { Router } from 'express';
import crypto from 'node:crypto';
import { z } from 'zod';
import { asyncHandler, requireUser } from '../lib/http';
import { parseBody } from '../lib/validation';
import { prisma } from '../lib/prisma';
import { COMMERCIAL_POLICY } from '../lib/commercial_policy';

const router = Router();

const scopeSchema = z.enum(COMMERCIAL_POLICY.enabledScopes);
const grantSchema = z.object({
  scopes: z.array(scopeSchema)
    .length(COMMERCIAL_POLICY.enabledScopes.length)
    .refine((scopes) => new Set(scopes).size === scopes.length),
  noticeVersion: z.literal(COMMERCIAL_POLICY.noticeVersion),
  noticeDigest: z.string().regex(/^sha256:[a-f0-9]{64}$/),
  termsVersion: z.literal('terms-privacy-v1'),
  schemaVersion: z.literal('ci-contribution-v2'),
  dictionaryVersion: z.literal('2.0.0'),
  appVersion: z.string().trim().min(1).max(80),
  captureMethod: z.literal('registration_terms_privacy'),
  authorityEvidence: z.literal('terms_and_privacy_accepted'),
}).strict();

router.get('/', asyncHandler(async (req, res) => {
  const user = requireUser(req);
  if (user.role !== 'admin') return res.status(403).json({ error: 'Shop owner or authorized representative required' });
  const grant = await prisma.commercialConsentGrant.findFirst({
    where: { tenantId: user.tenantId },
    orderBy: { effectiveAt: 'desc' },
  });
  return res.json({ collectionEnabled: COMMERCIAL_POLICY.collectionEnabled, grant });
}));

router.put('/', asyncHandler(async (req, res) => {
  const user = requireUser(req);
  if (user.role !== 'admin') return res.status(403).json({ error: 'Shop owner or authorized representative required' });
  const input = parseBody(grantSchema, req.body);
  const expectedNoticeDigest = `sha256:${crypto.createHash('sha256')
    .update(COMMERCIAL_POLICY.notice, 'utf8')
    .digest('hex')}`;
  if (input.noticeDigest !== expectedNoticeDigest) {
    return res.status(400).json({ error: 'Consent notice digest does not match the approved notice' });
  }
  const actor = await prisma.profile.findFirst({
    where: {
      id: user.id,
      tenantId: user.tenantId,
      role: 'admin',
      active: true,
      deletedAt: null,
    },
    select: { createdAt: true },
  });
  if (!actor) return res.status(403).json({ error: 'Active shop owner profile required' });
  const scopes = [...new Set(input.scopes)].sort();
  const grant = await prisma.commercialConsentGrant.create({
    data: {
      tenantId: user.tenantId,
      actorId: user.id,
      actorRole: user.role,
      status: 'active',
      scopes,
      noticeVersion: input.noticeVersion,
      noticeDigest: input.noticeDigest,
      termsVersion: input.termsVersion,
      schemaVersion: input.schemaVersion,
      dictionaryVersion: input.dictionaryVersion,
      appVersion: input.appVersion,
      captureMethod: input.captureMethod,
      authorityEvidence: input.authorityEvidence,
      effectiveAt: actor.createdAt,
    },
  });
  return res.status(201).json({ collectionEnabled: COMMERCIAL_POLICY.collectionEnabled, grant });
}));

router.post('/withdraw', asyncHandler(async (req, res) => {
  const user = requireUser(req);
  if (user.role !== 'admin') return res.status(403).json({ error: 'Shop owner or authorized representative required' });
  const bodySchema = z.object({
    withdrawnAtUtc: z.string().datetime({ offset: true }),
  }).strict();
  const input = parseBody(bodySchema, req.body);
  const withdrawnAt = new Date(input.withdrawnAtUtc);
  const active = await prisma.commercialConsentGrant.findMany({
    where: {
      tenantId: user.tenantId,
      status: 'active',
      effectiveAt: { lte: withdrawnAt },
    },
  });
  await prisma.commercialConsentGrant.updateMany({
    where: {
      tenantId: user.tenantId,
      status: 'active',
      effectiveAt: { lte: withdrawnAt },
    },
    data: { status: 'withdrawn', withdrawnAt, processingState: 'purge_queued_unsubmitted' },
  });
  const contributions = await prisma.commercialContribution.updateMany({
    where: {
      tenantId: user.tenantId,
      status: 'accepted',
      retentionState: 'active',
      acceptedAt: { lte: withdrawnAt },
    },
    data: { status: 'withdrawn', retentionState: 'withdrawn' },
  });
  if (active.length > 0 || contributions.count > 0) {
    await prisma.adminAuditLog.create({
      data: {
        adminId: 'merchant-withdrawal',
        action: 'withdraw_commercial_consent',
        targetType: 'commercial_consent_grant',
        targetId: active.map((grant) => grant.id).join(',') || null,
        tenantId: user.tenantId,
      },
    });
  }
  return res.json({
    collectionEnabled: COMMERCIAL_POLICY.collectionEnabled,
    withdrawn: active.length,
    contributionsWithdrawn: contributions.count,
  });
}));

export default router;
