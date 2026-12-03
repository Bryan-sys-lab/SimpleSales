'use client';

import { FormEvent, useCallback, useEffect, useState } from 'react';
import { DataTable } from '@/components/data-table';
import { ShellLayout, useAdminAccess } from '@/components/layout';
import { fetchJson } from '@/lib/api';

type Institution = {
  id: string;
  legalName: string;
  contractRef: string | null;
  status: string;
  dataAccessPurposes: string[];
  credentials: Array<{
    id: string;
    status: string;
    expiresAt: string;
    revokedAt: string | null;
    quotaPerDay: number;
  }>;
};
type Pack = {
  payload: Record<string, unknown>;
  contentHash: string;
  generatedAt: string;
} | null;
type Grant = {
  id: string;
  tenant: { id: string; shopName: string };
  institution: { id: string; legalName: string };
  purpose: string;
  scopes: string[];
  periodStart: string;
  periodEnd: string;
  createdAt: string;
  expiresAt: string;
  revokedAt: string | null;
  status: string;
  evidencePack: Pack;
  recipientReadCount: number;
};
type GrantResponse = { grants: Grant[]; nextCursor: string | null };
type InstitutionResponse = { liveAccessEnabled: boolean; institutions: Institution[] };

function dateLabel(value: string) {
  const date = new Date(value);
  return Number.isNaN(date.getTime()) ? value : date.toLocaleString();
}

function EvidencePack({ pack }: { pack: Pack }) {
  if (!pack) return <span className="text-base-500">Evidence pack is not ready</span>;
  return (
    <details className="max-w-[34rem]">
      <summary className="min-h-11 cursor-pointer py-2 font-medium text-accent-800">View evidence pack</summary>
      <p className="break-all text-xs text-base-500">SHA-256 {pack.contentHash}</p>
      <pre className="mt-2 max-h-80 overflow-auto whitespace-pre-wrap break-words rounded-lg bg-base-50 p-3 text-xs">
        {JSON.stringify(pack.payload, null, 2)}
      </pre>
    </details>
  );
}

export default function DataSharingPage() {
  const { can } = useAdminAccess();
  const [institutions, setInstitutions] = useState<Institution[]>([]);
  const [grants, setGrants] = useState<Grant[]>([]);
  const [nextCursor, setNextCursor] = useState<string | null>(null);
  const [liveAccessEnabled, setLiveAccessEnabled] = useState(false);
  const [loadingMore, setLoadingMore] = useState(false);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [legalName, setLegalName] = useState('');
  const [contractRef, setContractRef] = useState('');
  const [purpose, setPurpose] = useState('');
  const [dataPurposes, setDataPurposes] = useState<string[]>([]);
  const [saving, setSaving] = useState(false);
  const [oneTimeKey, setOneTimeKey] = useState<string | null>(null);

  const load = useCallback(async () => {
    setLoading(true);
    try {
      const [institutionResponse, grantResponse] = await Promise.all([
        fetchJson<InstitutionResponse>('/api/admin/data-sharing/institutions'),
        fetchJson<GrantResponse>('/api/admin/data-sharing/grants?limit=50'),
      ]);
      setInstitutions(institutionResponse.institutions);
      setLiveAccessEnabled(institutionResponse.liveAccessEnabled);
      setGrants(grantResponse.grants);
      setNextCursor(grantResponse.nextCursor);
      setError(null);
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : 'Could not load data-sharing records');
    } finally {
      setLoading(false);
    }
  }, []);
  useEffect(() => { void load(); }, [load]);

  const loadMore = async () => {
    if (!nextCursor || loadingMore) return;
    setLoadingMore(true);
    try {
      const params = new URLSearchParams({ limit: '50', cursor: nextCursor });
      const response = await fetchJson<GrantResponse>(`/api/admin/data-sharing/grants?${params}`);
      setGrants((current) => [...current, ...response.grants]);
      setNextCursor(response.nextCursor);
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : 'Could not load older grants');
    } finally {
      setLoadingMore(false);
    }
  };

  const registerInstitution = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (dataPurposes.length === 0) {
      setError('Choose at least one institution purpose.');
      return;
    }
    setSaving(true);
    setError(null);
    try {
      await fetchJson('/api/admin/data-sharing/institutions', {
        method: 'POST',
        body: JSON.stringify({
          legalName: legalName.trim(),
          contractRef: contractRef.trim(),
          purpose: purpose.trim(),
          dataAccessPurposes: dataPurposes,
        }),
      });
      setLegalName('');
      setContractRef('');
      setPurpose('');
      setDataPurposes([]);
      await load();
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : 'Could not register institution');
    } finally {
      setSaving(false);
    }
  };

  const issueCredential = async (institution: Institution) => {
    if (!window.confirm(`Issue a read-only credential for ${institution.legalName}? The key is shown once.`)) return;
    try {
      const response = await fetchJson<{ oneTimeKey: string }>(
        `/api/admin/data-sharing/institutions/${encodeURIComponent(institution.id)}/credentials`,
        {
          method: 'POST',
          body: JSON.stringify({
            expiresAt: new Date(Date.now() + 90 * 24 * 60 * 60 * 1000).toISOString(),
            quotaPerDay: 100,
          }),
        },
      );
      setOneTimeKey(response.oneTimeKey);
      await load();
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : 'Could not issue institution credential');
    }
  };

  const suspendInstitution = async (institution: Institution) => {
    if (!window.confirm(`Suspend ${institution.legalName} and revoke its credentials and active grants?`)) return;
    try {
      await fetchJson(
        `/api/admin/data-sharing/institutions/${encodeURIComponent(institution.id)}/revoke`,
        { method: 'POST' },
      );
      await load();
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : 'Could not suspend institution');
    }
  };

  const togglePurpose = (value: string) => {
    setDataPurposes((current) => current.includes(value)
      ? current.filter((item) => item !== value)
      : [...current, value]);
  };

  return (
    <ShellLayout>
      <div className="space-y-6">
        <header className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <h1 className="text-2xl font-semibold tracking-tight text-base-900">Institution data sharing</h1>
            <p className="mt-1 max-w-3xl text-sm text-base-600">
              Merchant-specific, time-limited evidence grants. Packs are minimized and do not contain customer-level records or credit scores.
            </p>
          </div>
          <span className={`rounded-full border px-3 py-1 text-sm font-semibold ${liveAccessEnabled ? 'border-emerald-200 bg-emerald-50 text-emerald-800' : 'border-amber-200 bg-amber-50 text-amber-900'}`}>
            Live recipient access {liveAccessEnabled ? 'enabled' : 'disabled'}
          </span>
        </header>

        {error && <p role="alert" className="rounded-lg border border-red-200 bg-red-50 p-3 text-sm text-red-800">{error}</p>}
        {oneTimeKey && (
          <section aria-labelledby="issued-key-heading" className="card space-y-3 border-amber-300 bg-amber-50 p-4">
            <h2 id="issued-key-heading" className="font-semibold text-amber-950">Institution credential — shown once</h2>
            <p className="text-sm text-amber-900">Copy this key to the institution through your approved secure channel. It will not be shown again.</p>
            <code className="block break-all rounded bg-white p-3 text-sm">{oneTimeKey}</code>
            <button type="button" className="button-secondary min-h-11" onClick={() => setOneTimeKey(null)}>Hide credential</button>
          </section>
        )}

        {can('commercial:manage') && (
          <section className="card space-y-4 p-5">
            <div>
              <h2 id="register-institution-heading" className="text-lg font-semibold text-base-900">Register a contracted institution</h2>
              <p className="mt-1 text-sm text-base-600">Only organizations with an approved contract and a separately scoped read-only credential can receive merchant-authorized packs.</p>
            </div>
            <form aria-labelledby="register-institution-heading" onSubmit={(event) => void registerInstitution(event)} className="grid gap-4 md:grid-cols-2">
              <div>
                <label className="label" htmlFor="institution-name">Legal name</label>
                <input id="institution-name" name="legalName" className="input min-h-11 w-full" required minLength={2} maxLength={200} value={legalName} onChange={(event) => setLegalName(event.target.value)} />
              </div>
              <div>
                <label className="label" htmlFor="institution-contract">Contract reference</label>
                <input id="institution-contract" name="contractRef" className="input min-h-11 w-full" required minLength={2} maxLength={200} value={contractRef} onChange={(event) => setContractRef(event.target.value)} />
              </div>
              <div className="md:col-span-2">
                <label className="label" htmlFor="institution-purpose">Approved purpose summary</label>
                <textarea id="institution-purpose" name="purpose" className="input min-h-24 w-full" required minLength={10} maxLength={1000} value={purpose} onChange={(event) => setPurpose(event.target.value)} />
              </div>
              <fieldset className="space-y-2 md:col-span-2">
                <legend className="mb-1 font-medium text-base-800">Permitted merchant-sharing purpose</legend>
                {[
                  ['lending', 'Lending assessment'],
                  ['insurance', 'Insurance assessment'],
                ].map(([value, label]) => (
                  <label key={value} className="flex min-h-11 items-center gap-3">
                    <input type="checkbox" name="dataAccessPurposes" value={value} checked={dataPurposes.includes(value)} onChange={() => togglePurpose(value)} />
                    <span>{label}</span>
                  </label>
                ))}
              </fieldset>
              <div className="md:col-span-2">
                <button type="submit" className="button-primary min-h-11" disabled={saving}>
                  {saving ? 'Registering…' : 'Register institution'}
                </button>
              </div>
            </form>
          </section>
        )}

        <section className="space-y-3" aria-labelledby="institutions-heading">
          <h2 id="institutions-heading" className="text-lg font-semibold text-base-900">Contracted institutions</h2>
          {institutions.length === 0 && !loading
            ? <p className="card p-4 text-sm text-base-600">No institutions have been registered for merchant-authorized sharing.</p>
            : institutions.map((institution) => (
              <article key={institution.id} className="card flex flex-wrap items-center justify-between gap-4 p-4">
                <div className="min-w-0">
                  <h3 className="font-semibold text-base-900">{institution.legalName}</h3>
                  <p className="break-words text-sm text-base-600">{institution.contractRef ?? 'No contract reference'} · {institution.dataAccessPurposes.join(', ')}</p>
                  <p className="text-xs text-base-500">Institution status: {institution.status}; credentials: {institution.credentials.length}</p>
                  {institution.credentials.length > 0 && (
                    <ul className="mt-2 space-y-1 text-xs text-base-600">
                      {institution.credentials.map((credential) => (
                        <li key={credential.id}>
                          Credential {credential.id}: {credential.status}; expires {dateLabel(credential.expiresAt)}
                          {credential.revokedAt ? `; revoked ${dateLabel(credential.revokedAt)}` : ''}
                          ; quota {credential.quotaPerDay.toLocaleString()}/day
                        </li>
                      ))}
                    </ul>
                  )}
                </div>
                {can('commercial:manage') && institution.status === 'contracted' && (
                  <div className="flex flex-wrap gap-2">
                    <button type="button" className="button-secondary min-h-11" onClick={() => void issueCredential(institution)}>Issue read-only credential</button>
                    <button type="button" className="button-secondary min-h-11 text-red-800" onClick={() => void suspendInstitution(institution)}>Suspend</button>
                  </div>
                )}
              </article>
            ))}
        </section>

        <section className="space-y-3" aria-labelledby="grants-heading">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <h2 id="grants-heading" className="text-lg font-semibold text-base-900">Merchant evidence grants</h2>
            <button type="button" className="button-secondary min-h-11" onClick={() => void load()} disabled={loading}>
              {loading ? 'Refreshing…' : 'Refresh records'}
            </button>
          </div>
          <DataTable
            caption="Merchant-authorized institution evidence grants"
            columns={[
              { key: 'tenant', label: 'Shop', sortable: true, sortValue: (grant) => grant.tenant.shopName },
              { key: 'institution', label: 'Institution', sortable: true, sortValue: (grant) => grant.institution.legalName },
              { key: 'createdAt', label: 'Granted', sortable: true, sortValue: (grant) => grant.createdAt },
              { key: 'purpose', label: 'Purpose', sortable: true },
              { key: 'scopes', label: 'Granted scopes' },
              { key: 'period', label: 'Reporting period' },
              { key: 'expiresAt', label: 'Grant expires', sortable: true, sortValue: (grant) => grant.expiresAt },
              { key: 'status', label: 'Status', sortable: true },
              { key: 'access', label: 'Recipient reads' },
              { key: 'pack', label: 'Evidence pack' },
            ]}
            data={grants}
            rowKey={(grant) => grant.id}
            initialSort={{ key: 'createdAt', direction: 'desc' }}
            hasMore={Boolean(nextCursor)}
            loadingMore={loadingMore}
            onLoadMore={() => void loadMore()}
            loadMoreLabel="Load older grants"
            emptyMessage={loading ? 'Loading grants…' : 'No merchant evidence grants found'}
            renderCell={(grant, key) => {
              if (key === 'tenant') return grant.tenant.shopName;
              if (key === 'institution') return grant.institution.legalName;
              if (key === 'purpose') return grant.purpose;
              if (key === 'createdAt') return dateLabel(grant.createdAt);
              if (key === 'scopes') return grant.scopes.join(', ');
              if (key === 'period') return `${dateLabel(grant.periodStart)} – ${dateLabel(grant.periodEnd)}`;
              if (key === 'expiresAt') return dateLabel(grant.expiresAt);
              if (key === 'status') return <span>{grant.status}{grant.revokedAt ? ` · revoked ${dateLabel(grant.revokedAt)}` : ''}</span>;
              if (key === 'access') return grant.recipientReadCount.toLocaleString();
              if (key === 'pack') return <EvidencePack pack={grant.evidencePack} />;
              return null;
            }}
          />
        </section>
      </div>
    </ShellLayout>
  );
}
