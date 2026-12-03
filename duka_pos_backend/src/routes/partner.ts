import crypto from 'node:crypto';
import { Router } from 'express';
import { asyncHandler } from '../lib/http';
import { prisma } from '../lib/prisma';
import { buildPartnerProductFromContributions, PartnerProductKind } from '../lib/partner_products';
import { COMMERCIAL_POLICY } from '../lib/commercial_policy';
import { MERCHANT_DATA_SHARING_ENABLED } from './tenant_data_sharing';

const router = Router();
const products = new Set<PartnerProductKind>([
  'ngo_digitisation_pulse',
  'manufacturer_category_brand_demand',
  'supplier_replenishment_supply',
]);

function canonicalJson(value: unknown): string {
  if (Array.isArray(value)) return `[${value.map(canonicalJson).join(',')}]`;
  if (value !== null && typeof value === 'object') {
    const record = value as Record<string, unknown>;
    return `{${Object.keys(record).sort().map((key) => `${JSON.stringify(key)}:${canonicalJson(record[key])}`).join(',')}}`;
  }
  return JSON.stringify(value);
}

router.get('/business-data/:grantId', asyncHandler(async (req, res) => {
  if (!MERCHANT_DATA_SHARING_ENABLED) {
    return res.status(423).json({ error: 'Merchant-authorized institution access is disabled by deployment policy' });
  }
  const grantId = String(req.params.grantId);
  if (!/^[A-Za-z0-9_-]{1,120}$/.test(grantId)) {
    return res.status(400).json({ error: 'A valid merchant data grant is required' });
  }
  const rawKey = req.header('x-partner-key')?.trim();
  if (!rawKey) return res.status(401).json({ error: 'Partner credential required' });
  const keyHash = crypto.createHash('sha256').update(rawKey).digest('hex');
  const credential = await prisma.partnerCredential.findUnique({ where: { keyHash } });
  const now = new Date();
  if (!credential || credential.status !== 'active' || credential.expiresAt <= now) {
    return res.status(403).json({ error: 'Partner credential is expired or revoked' });
  }

  const grant = await prisma.merchantDataShareGrant.findFirst({
    where: {
      id: grantId,
      partnerId: credential.partnerId,
      status: 'active',
      expiresAt: { gt: now },
      partner: { is: { status: 'contracted' } },
    },
    include: {
      partner: { select: { dataAccessPurposes: true } },
      evidence: { select: { payload: true, contentHash: true } },
    },
  });
  if (!grant || !grant.evidence) {
    return res.status(404).json({ error: 'Active merchant evidence grant not found' });
  }
  const allowedPurposes = Array.isArray(grant.partner.dataAccessPurposes)
    ? grant.partner.dataAccessPurposes
    : [];
  if (!allowedPurposes.includes(grant.purpose)) {
    return res.status(403).json({ error: 'Institution is no longer approved for this purpose' });
  }

  const dayStart = new Date(now);
  dayStart.setUTCHours(0, 0, 0, 0);
  const accessCount = await prisma.merchantDataShareAccess.count({
    where: {
      partnerId: credential.partnerId,
      accessedAt: { gte: dayStart },
    },
  });
  if (accessCount >= credential.quotaPerDay) {
    return res.status(429).json({ error: 'Institution data access quota exceeded' });
  }

  const responseHash = crypto.createHash('sha256')
    .update(canonicalJson(grant.evidence.payload))
    .digest('hex');
  if (responseHash !== grant.evidence.contentHash) {
    return res.status(409).json({ error: 'Evidence pack integrity verification failed' });
  }
  await prisma.merchantDataShareAccess.create({
    data: {
      grantId: grant.id,
      partnerId: credential.partnerId,
      credentialId: credential.id,
      responseHash,
    },
  });
  return res.json({
    pack: grant.evidence.payload,
    verification: {
      status: 'valid',
      contentHash: responseHash,
      periodStart: grant.periodStart.toISOString(),
      periodEnd: grant.periodEnd.toISOString(),
      expiresAt: grant.expiresAt.toISOString(),
    },
  });
}));

router.get('/data-products/:productId', asyncHandler(async (req, res) => {
  if (!COMMERCIAL_POLICY.partnerReleaseEnabled) {
    return res.status(423).json({ error: 'Commercial partner release is disabled by production policy' });
  }
  const productId = String(req.params.productId);
  const snapshotId = typeof req.query.snapshotId === 'string' ? req.query.snapshotId : '';
  if (!products.has(productId as PartnerProductKind) || !snapshotId) {
    return res.status(400).json({ error: 'A fixed partner product and snapshot scope are required' });
  }
  const rawKey = req.header('x-partner-key')?.trim();
  if (!rawKey) return res.status(401).json({ error: 'Partner credential required' });
  const keyHash = crypto.createHash('sha256').update(rawKey).digest('hex');
  const credential = await prisma.partnerCredential.findUnique({ where: { keyHash } });
  if (!credential || credential.status !== 'active' || credential.expiresAt <= new Date()) {
    return res.status(403).json({ error: 'Partner credential is expired or revoked' });
  }

  const grant = await prisma.partnerGrant.findFirst({
    where: {
      partnerId: credential.partnerId,
      productId,
      snapshotId,
      status: 'active',
      expiresAt: { gt: new Date() },
    },
  });
  if (!grant) return res.status(403).json({ error: 'Product or snapshot is outside this partner grant' });

  const rows = await prisma.commercialContribution.findMany({
    where: {
      datasetSnapshotId: snapshotId,
      tenantId: { not: null },
      status: 'accepted',
      retentionState: 'active',
      deletedAt: null,
      consentPurposeVersion: { not: '' },
    },
    select: {
      recordId: true,
      tenantId: true,
      status: true,
      retentionState: true,
      deletedAt: true,
      consentPurposeVersion: true,
      acceptedAt: true,
      periodStart: true,
      periodEnd: true,
      categoryFamily: true,
      currency: true,
      transactionCount: true,
      grossRevenueMinor: true,
      discountMinor: true,
      refundMinor: true,
      cogsMinor: true,
      stockoutCount: true,
    },
  });
  const output = buildPartnerProductFromContributions(productId as PartnerProductKind, rows);
  const responseHash = crypto.createHash('sha256').update(JSON.stringify(output)).digest('hex');
  await prisma.partnerDelivery.create({
    data: {
      partnerId: credential.partnerId,
      grantId: grant.id,
      snapshotId,
      productId,
      status: 'delivered',
      responseHash,
    },
  });
  return res.json(output);
}));

export default router;
