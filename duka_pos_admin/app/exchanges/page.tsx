'use client';

import { useCallback, useEffect, useState } from 'react';
import { fetchJson } from '@/lib/api';
import { ExchangeAdmin } from '@/lib/types';
import { ShellLayout } from '@/components/layout';
import { DataTable } from '@/components/data-table';
import { useAdminLiveRefresh } from '@/components/websocket-provider';

export default function ExchangesPage() {
  const [data, setData] = useState<ExchangeAdmin[]>([]);
  const [tenantId, setTenantId] = useState('');
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [nextCursor, setNextCursor] = useState<string | null>(null);
  const [loadingMore, setLoadingMore] = useState(false);
  const load = useCallback(async () => {
    setLoading(true); setError(null);
    try {
      const params = new URLSearchParams({ limit: '100' });
      if (tenantId.trim()) params.set('tenantId', tenantId.trim());
      const response = await fetchJson<{ exchanges: ExchangeAdmin[]; nextCursor: string | null }>(`/api/admin/exchanges?${params}`);
      setData(response.exchanges);
      setNextCursor(response.nextCursor);
    } catch (err) { setError(err instanceof Error ? err.message : 'Failed to load exchanges'); }
    finally { setLoading(false); }
  }, [tenantId]);
  const loadMore = useCallback(async () => {
    if (!nextCursor || loadingMore) return;
    setLoadingMore(true); setError(null);
    try {
      const params = new URLSearchParams({ limit: '100', cursor: nextCursor });
      if (tenantId.trim()) params.set('tenantId', tenantId.trim());
      const response = await fetchJson<{ exchanges: ExchangeAdmin[]; nextCursor: string | null }>(`/api/admin/exchanges?${params}`);
      setData((current) => [...current, ...response.exchanges]);
      setNextCursor(response.nextCursor);
    } catch (err) { setError(err instanceof Error ? err.message : 'Failed to load more exchanges'); }
    finally { setLoadingMore(false); }
  }, [loadingMore, nextCursor, tenantId]);
  useAdminLiveRefresh(load, ['exchanges']);
  useEffect(() => { load(); }, [load]);
  const fmt = (minor: number) => new Intl.NumberFormat('en-KE', { style: 'currency', currency: 'KES' }).format(minor / 100);
  return <ShellLayout><div className="space-y-6">
    <div className="flex flex-wrap items-start justify-between gap-4"><div><h1 className="text-2xl font-semibold tracking-tight text-base-900">Fashion exchanges</h1><p className="text-sm text-base-500">Return, credit, replacement sale and price-difference links.</p></div><button onClick={load} disabled={loading} className="btn btn-secondary disabled:opacity-50">{loading ? 'Refreshing…' : 'Refresh'}</button></div>
    {error && <div role="alert" className="rounded-md border border-red-200 bg-red-50 p-4 text-sm text-red-800">{error}</div>}
    <div className="card p-5"><label className="flex max-w-sm flex-col gap-2"><span className="label">Tenant</span><input className="input" value={tenantId} onChange={(event) => setTenantId(event.target.value)} placeholder="tenant ID" /></label></div>
    <DataTable caption="Fashion exchanges" columns={[{ key: 'createdAt', label: 'Created', sortable: true }, { key: 'tenant', label: 'Shop' }, { key: 'links', label: 'Linked documents' }, { key: 'difference', label: 'Difference', align: 'right' }]} data={data} rowKey={(row) => row.remoteId} emptyMessage={loading ? 'Loading exchanges…' : 'No exchanges found'} hasMore={Boolean(nextCursor)} loadingMore={loadingMore} onLoadMore={() => void loadMore()} loadMoreLabel="Load older exchanges" renderCell={(row, key) => { if (key === 'createdAt') return <span className="text-sm text-base-600">{new Date(row.createdAt).toLocaleString()}</span>; if (key === 'tenant') return <span>{row.tenant?.shopName ?? 'Unknown shop'}</span>; if (key === 'links') return <span className="font-mono text-xs">sale #{row.originalSaleLocalId} → return #{row.returnLocalId} → sale #{row.replacementSaleLocalId}</span>; if (key === 'difference') return <span className="font-mono tabular-nums">{row.differenceDirection === 'even' ? 'Even' : `${row.differenceDirection === 'customer_pays' ? '+' : '-'}${fmt(row.differenceMinor)}`}</span>; return null; }} />
  </div></ShellLayout>;
}
