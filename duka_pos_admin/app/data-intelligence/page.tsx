'use client';

import { useCallback, useEffect, useState } from 'react';
import Link from 'next/link';
import { fetchJson } from '@/lib/api';
import { ShellLayout } from '@/components/layout';
import { DataTable } from '@/components/data-table';
import { AccessibleBarChart } from '@/components/accessible-bar-chart';
import { useAdminLiveRefresh } from '@/components/websocket-provider';

type Meta = {
  generated_at_utc: string;
  period_from_utc: string | null;
  period_to_utc: string | null;
  reporting_timezone: string;
  dictionary_version: string;
  schema_version: string;
  currency?: string | null;
  freshness: string;
  coverage: { numerator: number; denominator: number; ratio: number | null; state: string };
  warnings: string[];
};

type ScopeMetricValue = string | number | boolean | null | Array<Record<string, string | number | null>>;
type ScopeSummary = Record<string, ScopeMetricValue>;
type DatasetReference = {
  snapshot_id: string;
  period_start_utc: string;
  period_end_utc: string;
  schema_version: string;
  normalized_version: string;
  source_contribution_count: number;
  contributing_businesses: number;
  artifact_state: 'reference_only';
};

const commercialScopes = [
  'business_activity',
  'product_demand',
  'availability',
  'procurement_patterns',
  'operating_cost_bands',
  'digitisation_metrics',
] as const;

function formatScopeMetric(key: string, value: string | number | null, currency = 'KES'): string {
  if (value === null) return 'No observations';
  if (key === 'amount_band' && typeof value === 'string') {
    const formatMinor = (minor: number) => formatScopeMetric('amount_minor', minor, currency);
    const bands: Record<string, string> = {
      under_50000_minor: `Under ${formatMinor(50000)}`,
      '50000_to_199999_minor': `${formatMinor(50000)} to ${formatMinor(199999)}`,
      '200000_to_999999_minor': `${formatMinor(200000)} to ${formatMinor(999999)}`,
      '1000000_or_more_minor': `${formatMinor(1000000)} or more`,
    };
    return bands[value] ?? value.replaceAll('_', ' ');
  }
  if (typeof value === 'string') return value.replaceAll('_', ' ');
  if (/(coverage|rate|completeness|digitisation)/.test(key)) {
    return `${(value * 100).toFixed(1)}%`;
  }
  if (key.endsWith('_minor')) {
    if (/^[A-Z]{3}$/.test(currency)) {
      return new Intl.NumberFormat('en-KE', { style: 'currency', currency }).format(value / 100);
    }
    return `${value.toLocaleString()} minor units`;
  }
  return Number.isInteger(value) ? value.toLocaleString() : value.toFixed(2);
}

function formatScopeLabel(key: string): string {
  return key.replace(/_minor$/, '').replaceAll('_', ' ');
}

type Partner = {
  id: string;
  status: string;
  grants: Array<{ id: string; productId: string; status: string; expiresAt: string; quotaPerDay: number }>;
  credentials: Array<{ id: string; status: string; expiresAt: string; quotaPerDay: number; revokedAt: string | null }>;
  deliveries: Array<{ id: string; status: string; productId: string; createdAt: string }>;
  nextDeliveryCursor: string | null;
};

type CommercialPolicySummary = {
  status: string;
  collectionEnabled: boolean;
};

type PrivacyRecords = {
  backups: Array<{ id: string; tenantId: string; kind: string; storageMode: string; createdAt: string }>;
  receiptLinks: Array<{ id: string; tenantId: string; status: string; createdAt: string; expiresAt: string; revokedAt: string | null }>;
  deletions: Array<{ id: string; tenantId: string; subjectType: string; completedAt: string }>;
};
type PrivacyCursors = { backups: string | null; receiptLinks: string | null; deletions: string | null };

export default function DataIntelligencePage() {
  const [overview, setOverview] = useState<Record<string, number | string | null> | null>(null);
  const [datasets, setDatasets] = useState<DatasetReference[]>([]);
  const [scopeSummaries, setScopeSummaries] = useState<Record<string, ScopeSummary>>({});
  const [scopeSummaryState, setScopeSummaryState] = useState<'no_data' | 'suppressed' | 'available'>('no_data');
  const [meta, setMeta] = useState<Meta | null>(null);
  const [partners, setPartners] = useState<Partner[]>([]);
  const [policy, setPolicy] = useState<CommercialPolicySummary | null>(null);
  const [privacyRecords, setPrivacyRecords] = useState<PrivacyRecords>({ backups: [], receiptLinks: [], deletions: [] });
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);
  const [privacyCursors, setPrivacyCursors] = useState<PrivacyCursors>({ backups: null, receiptLinks: null, deletions: null });
  const [loadingMorePrivacy, setLoadingMorePrivacy] = useState<{ backups: boolean; receiptLinks: boolean; deletions: boolean }>({ backups: false, receiptLinks: false, deletions: false });
  const [loadingMoreDeliveries, setLoadingMoreDeliveries] = useState<Record<string, boolean>>({});

  const load = useCallback(async () => {
    setLoading(true);
    try {
      const [overviewResponse, datasetsResponse, partnerResponse, policyResponse, privacyResponse] = await Promise.all([
        fetchJson<{
          data: Record<string, number | string | null>;
          scope_summaries: Record<string, ScopeSummary>;
          scope_summary_state: 'no_data' | 'suppressed' | 'available';
          meta: Meta;
        }>('/api/admin/commercial/data-intelligence/overview'),
        fetchJson<{ data: DatasetReference[]; meta: Meta }>('/api/admin/commercial/data-intelligence/datasets'),
        fetchJson<{ partners: Partner[] }>('/api/admin/commercial/partners'),
        fetchJson<{ policy: CommercialPolicySummary }>('/api/admin/commercial/policy'),
        fetchJson<PrivacyRecords & { nextCursors: PrivacyCursors }>('/api/admin/privacy-records?limit=100'),
      ]);
      setOverview(overviewResponse.data);
      setScopeSummaries(overviewResponse.scope_summaries);
      setScopeSummaryState(overviewResponse.scope_summary_state);
      setDatasets(datasetsResponse.data);
      setMeta(overviewResponse.meta);
      setPartners(partnerResponse.partners);
      setPolicy(policyResponse.policy);
      setPrivacyRecords({
        backups: privacyResponse.backups ?? [],
        receiptLinks: privacyResponse.receiptLinks ?? [],
        deletions: privacyResponse.deletions ?? [],
      });
      setPrivacyCursors(privacyResponse.nextCursors ?? { backups: null, receiptLinks: null, deletions: null });
      setError(null);
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : 'Failed to load data intelligence');
    } finally {
      setLoading(false);
    }
  }, []);
  const loadMorePrivacy = useCallback(async (collection: keyof PrivacyCursors) => {
    const cursor = privacyCursors[collection];
    if (!cursor || loadingMorePrivacy[collection]) return;
    setLoadingMorePrivacy((current) => ({ ...current, [collection]: true }));
    try {
      const params = new URLSearchParams({ limit: '100', [`${collection}Cursor`]: cursor });
      const response = await fetchJson<Partial<PrivacyRecords> & { nextCursors: PrivacyCursors }>(`/api/admin/privacy-records?${params}`);
      if (collection === 'backups') {
        setPrivacyRecords((current) => ({ ...current, backups: [...current.backups, ...(response.backups ?? [])] }));
      } else if (collection === 'receiptLinks') {
        setPrivacyRecords((current) => ({ ...current, receiptLinks: [...current.receiptLinks, ...(response.receiptLinks ?? [])] }));
      } else {
        setPrivacyRecords((current) => ({ ...current, deletions: [...current.deletions, ...(response.deletions ?? [])] }));
      }
      setPrivacyCursors((current) => ({ ...current, [collection]: response.nextCursors[collection] }));
      setError(null);
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : `Failed to load more ${collection}`);
    } finally {
      setLoadingMorePrivacy((current) => ({ ...current, [collection]: false }));
    }
  }, [loadingMorePrivacy, privacyCursors]);
  useAdminLiveRefresh(load, ['commercial-quality', 'commercial-ledger', 'commercial-policy', 'tax-compliance', 'tenants']);
  useEffect(() => { void load(); }, [load]);

  const revokeCredential = async (credentialId: string) => {
    await fetchJson(`/api/admin/commercial/partners/credentials/${credentialId}/revoke`, {
      method: 'POST',
      body: JSON.stringify({ reason: 'Partner access revoked by authorized Partner Manager' }),
    });
    await load();
  };
  const loadMorePartnerDeliveries = async (partnerId: string) => {
    const partner = partners.find((entry) => entry.id === partnerId);
    if (!partner?.nextDeliveryCursor || loadingMoreDeliveries[partnerId]) return;
    setLoadingMoreDeliveries((current) => ({ ...current, [partnerId]: true }));
    try {
      const params = new URLSearchParams({ limit: '100', cursor: partner.nextDeliveryCursor });
      const response = await fetchJson<{
        deliveries: Partner['deliveries'];
        nextCursor: string | null;
      }>(`/api/admin/commercial/partners/${encodeURIComponent(partnerId)}/deliveries?${params}`);
      setPartners((current) => current.map((entry) => entry.id === partnerId
        ? {
          ...entry,
          deliveries: [...entry.deliveries, ...response.deliveries],
          nextDeliveryCursor: response.nextCursor,
        }
        : entry));
      setError(null);
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : 'Failed to load partner delivery history');
    } finally {
      setLoadingMoreDeliveries((current) => ({ ...current, [partnerId]: false }));
    }
  };
  const scopeChartData = commercialScopes
    .filter((scope) => scopeSummaries[scope]?.suppressed !== true &&
      typeof scopeSummaries[scope]?.contribution_count === 'number')
    .map((scope) => ({
      label: formatScopeLabel(scope),
      value: Number(scopeSummaries[scope].contribution_count ?? 0),
    }));
  const datasetChartData = datasets.map((dataset) => ({
    label: dataset.snapshot_id.length > 18 ? `…${dataset.snapshot_id.slice(-18)}` : dataset.snapshot_id,
    value: dataset.contributing_businesses,
  }));

  return (
    <ShellLayout>
      <div className="space-y-6">
        <div>
          <h1 className="text-2xl font-semibold tracking-tight text-base-900">Data Intelligence</h1>
          <p className="text-sm text-base-500">Backend-authoritative coverage, quality and snapshot-reference observability.</p>
        </div>
        {policy && !policy.collectionEnabled && (
          <section className="card border-amber-200 bg-amber-50 p-5" aria-label="Commercial collection policy" role="status">
            <h2 className="text-sm font-semibold text-amber-900">Commercial collection is disabled</h2>
            <p className="mt-1 text-sm leading-6 text-amber-900">
              {policy.status.replaceAll('_', ' ')}. New production contributions are paused by policy. This gate is separate from operational telemetry, app sessions and diagnostics.
            </p>
            <Link className="mt-3 inline-block text-sm font-semibold text-amber-900 underline" href="/commercial-policy">
              Review policy and release requirements
            </Link>
          </section>
        )}
        {loading && <div className="card p-5 text-sm text-base-500" role="status">Loading backend data…</div>}
        {error && <div className="rounded-md border border-red-200 bg-red-50 p-4 text-sm text-red-800" role="alert">{error}</div>}
        {overview && meta && (
          <>
            <section className="card p-5" aria-label="Reporting metadata">
              <dl className="grid gap-3 text-sm sm:grid-cols-2 xl:grid-cols-4">
                <div><dt className="font-medium text-base-700">Generated</dt><dd className="text-base-500">{meta.generated_at_utc}</dd></div>
                <div><dt className="font-medium text-base-700">Period</dt><dd className="text-base-500">{meta.period_from_utc ?? 'No from filter'} → {meta.period_to_utc ?? 'No to filter'} · {meta.reporting_timezone}</dd></div>
                <div><dt className="font-medium text-base-700">Freshness / coverage</dt><dd className="text-base-500">{meta.freshness} · {meta.coverage.state} · {meta.coverage.numerator}/{meta.coverage.denominator}</dd></div>
                <div><dt className="font-medium text-base-700">Schema / dictionary</dt><dd className="text-base-500">{meta.schema_version} · {meta.dictionary_version}</dd></div>
              </dl>
            </section>
            <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
              {Object.entries(overview).map(([key, value]) => (
                <section key={key} className="card p-4">
                  <p className="text-xs font-medium uppercase tracking-wide text-base-500">{formatScopeLabel(key)}</p>
                  <p className="mt-2 text-2xl font-semibold text-base-900">{String(value ?? 'unknown')}</p>
                </section>
              ))}
            </div>
            <section className="grid gap-4 xl:grid-cols-2" aria-label="Commercial dataset coverage charts">
              {scopeSummaryState === 'available' && (
                <AccessibleBarChart
                  title="Contributing shops by intelligence scope"
                  description="Distinct eligible shops in the current aggregate view. This is coverage, not a financial eligibility score."
                  data={scopeChartData}
                />
              )}
              {datasetChartData.length > 0 && (
                <AccessibleBarChart
                  title="Shops represented in snapshot references"
                  description="These IDs are source references only; no immutable dataset artifacts are published."
                  data={datasetChartData}
                />
              )}
            </section>
            <section className="card space-y-4 p-5" aria-labelledby="commercial-scopes-heading">
              <div>
                <h2 id="commercial-scopes-heading" className="text-sm font-semibold text-base-900">Commercial intelligence scopes</h2>
                <p className="text-xs text-base-500">Backend aggregates only; shop, staff, customer, supplier, product-name, receipt and free-text data are not displayed.</p>
              </div>
              {scopeSummaryState !== 'available' && (
                <p className="rounded-lg border border-amber-200 bg-amber-50 p-3 text-sm text-amber-900" role="status">
                  {scopeSummaryState === 'suppressed'
                    ? 'Scope aggregates are withheld until at least 10 distinct contributing shops and 100 transactions are available.'
                    : 'No eligible commercial contributions are available for this period.'}
                </p>
              )}
              <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
                {commercialScopes.map((scope) => {
                  const summary = scopeSummaries[scope];
                  const groups = summary && Array.isArray(summary.groups) ? summary.groups : [];
                  const totals = summary
                    ? Object.entries(summary).filter(([key, value]) => key !== 'groups' && key !== 'suppressed' && !Array.isArray(value))
                    : [];
                  return (
                    <article key={scope} className="rounded-md border border-base-200 p-4">
                      <h3 className="text-sm font-semibold text-base-900">{scope.replaceAll('_', ' ')}</h3>
                      {summary?.suppressed === true && (
                        <p className="mt-2 text-xs font-medium text-amber-800">Metrics withheld by disclosure thresholds.</p>
                      )}
                      <dl className="mt-3 space-y-2 text-xs">
                        {totals.map(([key, value]) => (
                          <div key={key} className="flex items-start justify-between gap-3">
                            <dt className="text-base-500">{formatScopeLabel(key)}</dt>
                            <dd className="text-right font-medium text-base-800">
                              {typeof value === 'string' || typeof value === 'number' || value === null
                                ? formatScopeMetric(key, value, meta.currency ?? '')
                                : '—'}
                            </dd>
                          </div>
                        ))}
                      </dl>
                      {groups.length > 0
                        ? <ul className="mt-3 space-y-2 border-t border-base-100 pt-3" aria-label={`${scope.replaceAll('_', ' ')} grouped metrics`}>
                            {groups.map((group, index) => (
                              <li key={`${scope}-${index}`} className="text-xs text-base-700">
                                {Object.entries(group).map(([key, value]) => (
                                  <span key={key} className="mr-2">
                                    <span className="text-base-500">{formatScopeLabel(key)}:</span> {formatScopeMetric(key, value, meta.currency ?? '')}
                                  </span>
                                ))}
                              </li>
                            ))}
                          </ul>
                        : <p className="mt-3 border-t border-base-100 pt-3 text-xs text-base-500">
                            {summary ? 'No grouped observations met disclosure thresholds for this period.' : 'No aggregate is available for this scope.'}
                          </p>}
                    </article>
                  );
                })}
              </div>
            </section>
            {meta.warnings.length > 0 && (
              <section className="card p-5" aria-label="Data warnings">
                <h2 className="text-sm font-semibold text-base-900">Quality warnings</h2>
                <ul className="mt-2 list-disc space-y-1 pl-5 text-sm text-base-700">{meta.warnings.map((warning) => <li key={warning}>{warning}</li>)}</ul>
              </section>
            )}
            <section className="card p-5" aria-label="Dataset snapshot references">
              <h2 className="text-sm font-semibold text-base-900">Snapshot references</h2>
              <p className="mt-1 text-xs text-base-500">
                Contribution metadata may reference a snapshot ID, but the system has no immutable publication pipeline. These references are not published datasets.
              </p>
              {datasets.length === 0
                ? <p className="mt-2 text-sm text-base-500">No eligible snapshot references are registered.</p>
                : <div className="mt-3 space-y-2">{datasets.map((dataset) => (
                    <div key={dataset.snapshot_id} className="rounded-md border border-base-200 p-3 text-sm text-base-700">
                      <p className="break-all font-mono text-xs">{dataset.snapshot_id}</p>
                      <p className="mt-1">{dataset.period_start_utc} → {dataset.period_end_utc}</p>
                      <p className="mt-1 text-xs text-base-500">
                        {dataset.contributing_businesses} distinct shops · {dataset.source_contribution_count} source rows · {dataset.schema_version} · {dataset.normalized_version} · reference only
                      </p>
                    </div>
                  ))}</div>}
            </section>
            <p className="text-xs text-base-500">
              Commercial coverage and data-quality charts are operational summaries only. They are not validated loan, insurance, creditworthiness or underwriting decisions.
            </p>
            <section className="card space-y-3 p-5" aria-labelledby="cloud-backups-heading">
              <div>
                <h2 id="cloud-backups-heading" className="text-sm font-semibold text-base-900">Cloud backup records</h2>
                <p className="text-xs text-base-500">Newest first; load older records on demand. Encrypted payloads, workspace keys, hashes, and storage object keys are withheld.</p>
              </div>
              <DataTable caption="Cloud backup metadata across shops" columns={[
                { key: 'createdAt', label: 'Created', sortable: true },
                { key: 'tenantId', label: 'Shop ID', sortable: true },
                { key: 'kind', label: 'Kind', sortable: true },
                { key: 'storageMode', label: 'Storage mode', sortable: true },
              ]} data={privacyRecords.backups} rowKey={(record) => record.id} renderCell={(record, key) => {
                if (key === 'createdAt') return <span>{new Date(record.createdAt).toLocaleString()}</span>;
                if (key === 'tenantId') return <span className="font-mono">{record.tenantId}</span>;
                if (key === 'kind') return <span>{record.kind}</span>;
                if (key === 'storageMode') return <span>{record.storageMode.replaceAll('_', ' ')}</span>;
                return null;
              }}
              emptyMessage={loading ? 'Loading backups…' : 'No cloud backups'}
              hasMore={Boolean(privacyCursors.backups)}
              loadingMore={loadingMorePrivacy.backups}
              onLoadMore={() => void loadMorePrivacy('backups')}
              loadMoreLabel="Load more backups"
            />
            </section>
            <section className="card space-y-3 p-5" aria-labelledby="receipt-links-heading">
              <div>
                <h2 id="receipt-links-heading" className="text-sm font-semibold text-base-900">Receipt link status</h2>
                <p className="text-xs text-base-500">Public tokens and receipt snapshots are withheld.</p>
              </div>
              <DataTable caption="Receipt links across shops" columns={[
                { key: 'createdAt', label: 'Created', sortable: true },
                { key: 'tenantId', label: 'Shop ID', sortable: true },
                { key: 'status', label: 'Status', sortable: true },
                { key: 'expiresAt', label: 'Expires', sortable: true },
                { key: 'revokedAt', label: 'Revoked', sortable: true },
              ]} data={privacyRecords.receiptLinks} rowKey={(record) => record.id} renderCell={(record, key) => {
                if (key === 'createdAt') return <span>{new Date(record.createdAt).toLocaleString()}</span>;
                if (key === 'tenantId') return <span className="font-mono">{record.tenantId}</span>;
                if (key === 'status') return <span>{record.status}</span>;
                if (key === 'expiresAt') return <span>{new Date(record.expiresAt).toLocaleString()}</span>;
                if (key === 'revokedAt') return <span>{record.revokedAt ? new Date(record.revokedAt).toLocaleString() : '—'}</span>;
                return null;
              }}
              emptyMessage={loading ? 'Loading receipt links…' : 'No receipt links'}
              hasMore={Boolean(privacyCursors.receiptLinks)}
              loadingMore={loadingMorePrivacy.receiptLinks}
              onLoadMore={() => void loadMorePrivacy('receiptLinks')}
              loadMoreLabel="Load more receipt links"
            />
            </section>
            <section className="card space-y-3 p-5" aria-labelledby="deletion-records-heading">
              <div>
                <h2 id="deletion-records-heading" className="text-sm font-semibold text-base-900">Deletion ledger</h2>
                <p className="text-xs text-base-500">Subject identifiers and free-form reasons are withheld.</p>
              </div>
              <DataTable caption="Deletion ledger across shops" columns={[
                { key: 'completedAt', label: 'Completed', sortable: true },
                { key: 'tenantId', label: 'Shop ID', sortable: true },
                { key: 'subjectType', label: 'Record type', sortable: true },
              ]} data={privacyRecords.deletions} rowKey={(record) => record.id} renderCell={(record, key) => {
                if (key === 'completedAt') return <span>{new Date(record.completedAt).toLocaleString()}</span>;
                if (key === 'tenantId') return <span className="font-mono">{record.tenantId}</span>;
                if (key === 'subjectType') return <span>{record.subjectType}</span>;
                return null;
              }}
              emptyMessage={loading ? 'Loading deletion history…' : 'No deletion records'}
              hasMore={Boolean(privacyCursors.deletions)}
              loadingMore={loadingMorePrivacy.deletions}
              onLoadMore={() => void loadMorePrivacy('deletions')}
              loadMoreLabel="Load more deletion records"
            />
            </section>
            <section className="card p-5" aria-label="Partner grants and credentials">
              <h2 className="text-sm font-semibold text-base-900">Partner grants &amp; credentials</h2>
              {partners.length === 0
                ? <p className="mt-2 text-sm text-base-500">No partner agreements or credentials are registered.</p>
                : <div className="mt-3 space-y-3">{partners.map((partner) => (
                    <div key={partner.id} className="rounded-md border border-base-200 p-3">
                      <p className="text-sm font-medium text-base-900">Partner {partner.id.slice(0, 8)} · {partner.status}</p>
                      <p className="mt-1 text-xs text-base-700">{partner.grants.length} grants · {partner.credentials.length} credentials · {partner.deliveries.length} recent deliveries</p>
                      {partner.grants.map((grant) => (
                        <div key={grant.id} className="mt-2 rounded bg-base-50 px-3 py-2 text-xs text-base-700">
                          Grant {grant.id.slice(0, 8)} · {grant.productId.replaceAll('_', ' ')} · {grant.status} · expires {grant.expiresAt} · quota {grant.quotaPerDay}/day
                        </div>
                      ))}
                      {partner.credentials.map((credential) => (
                        <div key={credential.id} className="mt-2 flex items-center justify-between rounded bg-base-50 px-3 py-2 text-xs text-base-700">
                          <span>Credential {credential.id.slice(0, 8)} · {credential.status} · expires {credential.expiresAt} · quota {credential.quotaPerDay}/day</span>
                          {credential.status === 'active' && (
                            <button type="button" className="ml-3 text-xs font-semibold text-red-700" onClick={() => void revokeCredential(credential.id)}>
                              Revoke
                            </button>
                          )}
                        </div>
                      ))}
                      {partner.deliveries.map((delivery) => (
                        <div key={delivery.id} className="mt-2 rounded border border-base-100 px-3 py-2 text-xs text-base-600">
                          Delivery {delivery.id.slice(0, 8)} · {delivery.productId.replaceAll('_', ' ')} · {delivery.status} · {new Date(delivery.createdAt).toLocaleString()}
                        </div>
                      ))}
                      {partner.nextDeliveryCursor && (
                        <button
                          type="button"
                          className="button-secondary mt-2 min-h-10 text-xs"
                          disabled={loadingMoreDeliveries[partner.id]}
                          onClick={() => void loadMorePartnerDeliveries(partner.id)}
                        >
                          {loadingMoreDeliveries[partner.id] ? 'Loading deliveries…' : 'Load older deliveries'}
                        </button>
                      )}
                    </div>
                  ))}</div>}
            </section>
          </>
        )}
      </div>
    </ShellLayout>
  );
}
