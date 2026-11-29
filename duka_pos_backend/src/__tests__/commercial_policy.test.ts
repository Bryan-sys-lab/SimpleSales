import { describe, expect, it } from 'vitest';
import { COMMERCIAL_POLICY } from '../lib/commercial_policy';

describe('commercial intelligence policy boundary', () => {
  it('enables all six approved production scopes and keeps partner release gated', () => {
    expect(COMMERCIAL_POLICY.policyId).toBe('commercial-intelligence');
    expect(COMMERCIAL_POLICY.collectionEnabled).toBe(true);
    expect(COMMERCIAL_POLICY.status).toBe('approved_for_production');
    expect(COMMERCIAL_POLICY.noticeVersion).toBe('commercial-notice-v2');
    expect(COMMERCIAL_POLICY.enabledScopes).toEqual([
      'business_activity',
      'product_demand',
      'availability',
      'procurement_patterns',
      'operating_cost_bands',
      'digitisation_metrics',
    ]);
    expect(COMMERCIAL_POLICY.partnerReleaseEnabled).toBe(false);
    expect(COMMERCIAL_POLICY.allowlist).toContain('business_profile');
    expect(COMMERCIAL_POLICY.allowlist).toContain('gross_revenue_minor_aggregate');
    expect(COMMERCIAL_POLICY.allowlist).not.toContain('customer_name');
  });

  it('prohibits direct identifiers and source-level records', () => {
    const allowlist = new Set(COMMERCIAL_POLICY.allowlist);
    for (const field of COMMERCIAL_POLICY.prohibited) {
      expect(allowlist.has(field)).toBe(false);
    }
  });
});
