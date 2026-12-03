'use client';

import { useCallback, useEffect, useState } from 'react';
import { DataTable } from '@/components/data-table';
import { ShellLayout } from '@/components/layout';
import { useAdminLiveRefresh } from '@/components/websocket-provider';
import { fetchJson } from '@/lib/api';

const COLLECTIONS = [
  { id: 'shifts', label: 'Till shifts' },
  { id: 'returns', label: 'Returns' },
  { id: 'purchases', label: 'Purchases and receipts' },
  { id: 'supplier-payables', label: 'Supplier payables' },
  { id: 'supplier-payments', label: 'Supplier payments' },
  { id: 'till-movements', label: 'Till movements' },
  { id: 'stock-movements', label: 'Stock movements' },
  { id: 'drawer-events', label: 'Cash drawer events' },
  { id: 'reorder', label: 'Reordering records' },
  { id: 'shot-cups', label: 'Shot-cup definitions' },
  { id: 'financial_evidence', label: 'Financial evidence' },
  { id: 'credit-ledger', label: 'Credit transactions' },
] as const;

type Collection = typeof COLLECTIONS[number]['id'];
type OperationalField = {
  label: string;
  value: string | number | boolean;
  format?: 'kes' | 'kes_minor' | 'milliunits' | 'datetime';
};
type OperationalRecord = {
  id: string;
  tenantId: string;
  shopName: string;
  createdAt: string;
  status: string | null;
  fields: OperationalField[];
};
type Dataset = {
  records: OperationalRecord[];
  nextCursor: string | null;
  loadingMore: boolean;
  error: string | null;
};
type OperationalResponse = {
  records: OperationalRecord[];
  nextCursor: string | null;
};

function emptyDatasets(): Record<Collection, Dataset> {
  return {
    shifts: { records: [], nextCursor: null, loadingMore: false, error: null },
    returns: { records: [], nextCursor: null, loadingMore: false, error: null },
    purchases: { records: [], nextCursor: null, loadingMore: false, error: null },
    'supplier-payables': { records: [], nextCursor: null, loadingMore: false, error: null },
    'supplier-payments': { records: [], nextCursor: null, loadingMore: false, error: null },
    'till-movements': { records: [], nextCursor: null, loadingMore: false, error: null },
    'stock-movements': { records: [], nextCursor: null, loadingMore: false, error: null },
    'drawer-events': { records: [], nextCursor: null, loadingMore: false, error: null },
    reorder: { records: [], nextCursor: null, loadingMore: false, error: null },
    'shot-cups': { records: [], nextCursor: null, loadingMore: false, error: null },
    financial_evidence: { records: [], nextCursor: null, loadingMore: false, error: null },
    'credit-ledger': { records: [], nextCursor: null, loadingMore: false, error: null },
  };
}

function formatField(field: OperationalField): string {
  if (typeof field.value === 'boolean') return field.value ? 'Yes' : 'No';
  if (field.format === 'datetime' && typeof field.value === 'string') {
    const date = new Date(field.value);
    return Number.isNaN(date.getTime()) ? field.value : date.toLocaleString();
  }
  if (typeof field.value !== 'number') return field.value;
  if (field.format === 'kes_minor') {
    return new Intl.NumberFormat('en-KE', { style: 'currency', currency: 'KES' })
      .format(field.value / 100);
  }
  if (field.format === 'kes') {
    return new Intl.NumberFormat('en-KE', { style: 'currency', currency: 'KES' })
      .format(field.value);
  }
  if (field.format === 'milliunits') {
    return `${(field.value / 1000).toLocaleString()} units`;
  }
  return field.value.toLocaleString();
}

export default function OperationalLedgerPage() {
  const [datasets, setDatasets] = useState<Record<Collection, Dataset>>(emptyDatasets);
  const [loading, setLoading] = useState(true);

  const load = useCallback(async () => {
    setLoading(true);
    const results = await Promise.all(COLLECTIONS.map(async ({ id }) => {
      const params = new URLSearchParams({ collection: id, limit: '50' });
      try {
        const response = await fetchJson<OperationalResponse>(`/api/admin/operational-ledger?${params}`);
        return { id, response, error: null };
      } catch (cause) {
        return {
          id,
          response: null,
          error: cause instanceof Error ? cause.message : 'Could not load this dataset',
        };
      }
    }));

    setDatasets((current) => {
      const next = { ...current };
      for (const result of results) {
        next[result.id] = result.response
          ? {
              records: result.response.records,
              nextCursor: result.response.nextCursor,
              loadingMore: false,
              error: null,
            }
          : { ...current[result.id], loadingMore: false, error: result.error };
      }
      return next;
    });
    setLoading(false);
  }, []);

  const loadMore = useCallback(async (collection: Collection) => {
    const dataset = datasets[collection];
    if (!dataset.nextCursor || dataset.loadingMore) return;
    setDatasets((current) => ({
      ...current,
      [collection]: { ...current[collection], loadingMore: true, error: null },
    }));
    try {
      const params = new URLSearchParams({
        collection,
        limit: '50',
        cursor: dataset.nextCursor,
      });
      const response = await fetchJson<OperationalResponse>(`/api/admin/operational-ledger?${params}`);
      setDatasets((current) => ({
        ...current,
        [collection]: {
          records: [...current[collection].records, ...response.records],
          nextCursor: response.nextCursor,
          loadingMore: false,
          error: null,
        },
      }));
    } catch (cause) {
      setDatasets((current) => ({
        ...current,
        [collection]: {
          ...current[collection],
          loadingMore: false,
          error: cause instanceof Error ? cause.message : 'Could not load older records',
        },
      }));
    }
  }, [datasets]);

  useAdminLiveRefresh(load, ['operational-ledger']);
  useEffect(() => { void load(); }, [load]);

  return (
    <ShellLayout>
      <div className="space-y-6">
        <header className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <h1 className="text-2xl font-semibold tracking-tight text-base-900">Operational ledger</h1>
            <p className="mt-1 max-w-3xl text-sm text-base-500">
              App-synced operating records across shops. Personal identifiers, staff names,
              customer details, supplier contact data, and free-text notes are not shown.
            </p>
          </div>
          <button type="button" className="button-secondary min-h-11" onClick={() => void load()} disabled={loading}>
            {loading ? 'Refreshing…' : 'Refresh'}
          </button>
        </header>

        {loading && <p className="text-sm text-base-500">Loading operational records…</p>}

        {COLLECTIONS.map(({ id, label }) => {
          const dataset = datasets[id];
          return (
            <section key={id} aria-labelledby={`ledger-${id}`} className="space-y-3">
              <div>
                <h2 id={`ledger-${id}`} className="text-lg font-semibold text-base-900">{label}</h2>
                {dataset.error && (
                  <p role="alert" className="mt-1 text-sm text-red-700">
                    {label} could not be loaded: {dataset.error}
                  </p>
                )}
              </div>
              <DataTable
                caption={`${label} app records`}
                columns={[
                  { key: 'createdAt', label: 'Recorded', sortable: true },
                  { key: 'shopName', label: 'Shop', sortable: true },
                  { key: 'status', label: 'Status' },
                  { key: 'fields', label: 'Operational details' },
                ]}
                data={dataset.records}
                rowKey={(record) => record.id}
                initialSort={{ key: 'createdAt', direction: 'desc' }}
                renderCell={(record, key) => {
                  if (key === 'createdAt') {
                    return <time dateTime={record.createdAt}>{new Date(record.createdAt).toLocaleString()}</time>;
                  }
                  if (key === 'shopName') return record.shopName;
                  if (key === 'status') return record.status ?? '—';
                  return record.fields.length > 0
                    ? (
                      <dl className="flex flex-wrap gap-x-4 gap-y-1">
                        {record.fields.map((field) => (
                          <div key={field.label} className="flex gap-1">
                            <dt className="font-medium text-base-700">{field.label}:</dt>
                            <dd>{formatField(field)}</dd>
                          </div>
                        ))}
                      </dl>
                    )
                    : <span className="text-base-500">No safe summary fields available</span>;
                }}
                emptyMessage={loading ? 'Loading records…' : `No ${label.toLowerCase()} found`}
                hasMore={Boolean(dataset.nextCursor)}
                loadingMore={dataset.loadingMore}
                onLoadMore={() => void loadMore(id)}
                loadMoreLabel={`Load older ${label.toLowerCase()}`}
              />
            </section>
          );
        })}
      </div>
    </ShellLayout>
  );
}
