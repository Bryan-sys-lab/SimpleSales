'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { DataTable } from '@/components/data-table';
import { MetricCard } from '@/components/metric-card';
import { ShellLayout } from '@/components/layout';
import { useAdminLiveRefresh } from '@/components/websocket-provider';
import { fetchJson } from '@/lib/api';

type Range = '24h' | '7d' | '30d';
type SyncDomain = {
  domain: string;
  reportingDevices: number;
  latestSuccessDevices: number;
  latestFailureDevices: number;
  latestAttemptAt: string | null;
  attempts: number;
  failures: number;
  latestFailureAt: string | null;
};
type SyncHealthResponse = {
  range: Range;
  from: string;
  domains: SyncDomain[];
};

function domainLabel(domain: string): string {
  return domain.replaceAll('_', ' ').replaceAll('-', ' ');
}

function latestResult(domain: SyncDomain): string {
  if (domain.reportingDevices === 0) return 'No reports in this period';
  if (domain.latestFailureDevices > 0) {
    return `${domain.latestFailureDevices} device(s) most recently reported a failure`;
  }
  return `Successful on ${domain.latestSuccessDevices} reporting device(s)`;
}

export default function SyncHealthPage() {
  const [range, setRange] = useState<Range>('7d');
  const [data, setData] = useState<SyncHealthResponse | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  const load = useCallback(async () => {
    setLoading(true);
    try {
      const response = await fetchJson<SyncHealthResponse>(
        `/api/admin/observability/sync-health?range=${range}`,
      );
      setData(response);
      setError('');
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : 'Could not load sync health');
    } finally {
      setLoading(false);
    }
  }, [range]);

  useAdminLiveRefresh(load, ['sync-health']);
  useEffect(() => { void load(); }, [load]);

  const summary = useMemo(() => {
    const domains = data?.domains ?? [];
    return {
      reporting: domains.filter((domain) => domain.reportingDevices > 0).length,
      failing: domains.filter((domain) => domain.latestFailureDevices > 0).length,
      failures: domains.reduce((total, domain) => total + domain.failures, 0),
    };
  }, [data]);

  return (
    <ShellLayout>
      <div className="space-y-6">
        <header className="flex flex-wrap items-end justify-between gap-4">
          <div>
            <h1 className="text-2xl font-semibold tracking-tight text-base-900">App sync health</h1>
            <p className="mt-1 max-w-3xl text-sm text-base-600">
              Per-domain sync outcomes reported by verified app devices. Only domain names,
              outcomes, and timestamps are stored; failure messages and business payloads are excluded.
              No report means no online report in the selected window, not proof a device is offline.
            </p>
          </div>
          <div>
            <label className="label" htmlFor="sync-health-range">Reporting window</label>
            <select
              id="sync-health-range"
              className="input min-h-11"
              value={range}
              onChange={(event) => setRange(event.target.value as Range)}
            >
              <option value="24h">Last 24 hours</option>
              <option value="7d">Last 7 days</option>
              <option value="30d">Last 30 days</option>
            </select>
          </div>
        </header>

        {error && <p role="alert" className="rounded-lg border border-red-200 bg-red-50 p-3 text-sm text-red-800">{error}</p>}

        <section className="grid gap-4 sm:grid-cols-3" aria-label="Sync health summary">
          <MetricCard label="Domains reporting" value={data ? `${summary.reporting} / ${data.domains.length}` : loading ? '…' : '--'} />
          <MetricCard label="Domains with latest failures" value={data ? summary.failing : loading ? '…' : '--'} />
          <MetricCard label={`Failed attempts · ${range}`} value={data ? summary.failures : loading ? '…' : '--'} />
        </section>

        <section className="space-y-3">
          <h2 className="text-lg font-semibold text-base-900">Business data sync domains</h2>
          <DataTable
            caption="App business data sync health by domain"
            columns={[
              { key: 'domain', label: 'Domain', sortable: true, sortValue: (row) => domainLabel(row.domain) },
              { key: 'reportingDevices', label: 'Reporting devices', sortable: true, align: 'right' },
              { key: 'latestResult', label: 'Latest reported outcome' },
              { key: 'attempts', label: 'Attempts', sortable: true, align: 'right' },
              { key: 'failures', label: 'Failures', sortable: true, align: 'right' },
              { key: 'latestAttemptAt', label: 'Last attempt', sortable: true },
              { key: 'latestFailureAt', label: 'Last failure', sortable: true },
            ]}
            data={data?.domains ?? []}
            rowKey={(row) => row.domain}
            renderCell={(row, key) => {
              if (key === 'domain') return <span className="capitalize">{domainLabel(row.domain)}</span>;
              if (key === 'latestResult') return latestResult(row);
              if (key === 'latestAttemptAt' || key === 'latestFailureAt') {
                const timestamp = row[key];
                return timestamp
                  ? <time dateTime={timestamp}>{new Date(timestamp).toLocaleString()}</time>
                  : '—';
              }
              return row[key as keyof SyncDomain];
            }}
            emptyMessage={loading ? 'Loading sync health…' : 'No sync domains are configured.'}
          />
          {!loading && data?.domains.every((domain) => domain.reportingDevices === 0) && (
            <p className="text-sm text-base-500">
              Sync health reports are available after devices run a compatible app version and successfully upload telemetry.
            </p>
          )}
        </section>
      </div>
    </ShellLayout>
  );
}
