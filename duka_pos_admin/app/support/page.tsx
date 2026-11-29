'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { fetchJson } from '@/lib/api';
import { SupportTicket } from '@/lib/types';
import { ShellLayout } from '@/components/layout';
import { DataTable } from '@/components/data-table';
import { useAdminLiveRefresh } from '@/components/websocket-provider';

export default function SupportPage() {
  const [data, setData] = useState<SupportTicket[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [statusFilter, setStatusFilter] = useState<string>('');
  const [nextCursor, setNextCursor] = useState<string | null>(null);
  const [loadingMore, setLoadingMore] = useState(false);

  const load = useCallback(async () => {
    setLoading(true);
    try {
      const params = new URLSearchParams({ limit: '100' });
      if (statusFilter) params.set('status', statusFilter);
      const res = await fetchJson<{ tickets: SupportTicket[]; nextCursor: string | null }>(
        `/api/admin/support-tickets?${params.toString()}`,
      );
      setData(res.tickets);
      setNextCursor(res.nextCursor);
      setError(null);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load support tickets');
    } finally {
      setLoading(false);
    }
  }, [statusFilter]);
  const loadMore = useCallback(async () => {
    if (!nextCursor || loadingMore) return;
    setLoadingMore(true);
    try {
      const params = new URLSearchParams({ limit: '100', cursor: nextCursor });
      if (statusFilter) params.set('status', statusFilter);
      const res = await fetchJson<{ tickets: SupportTicket[]; nextCursor: string | null }>(
        `/api/admin/support-tickets?${params}`,
      );
      setData((current) => [...current, ...res.tickets]);
      setNextCursor(res.nextCursor);
      setError(null);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load more support tickets');
    } finally {
      setLoadingMore(false);
    }
  }, [loadingMore, nextCursor, statusFilter]);
  useAdminLiveRefresh(load, ['support']);

  useEffect(() => {
    void load();
  }, [load]);

  const filtered = useMemo(
    () => data.filter((t) => !statusFilter || t.status === statusFilter),
    [data, statusFilter],
  );

  const statusBadge = (status: string) => {
    const variants: Record<string, string> = {
      open: 'bg-coral-50 text-coral-800 border-coral-200',
      in_progress: 'bg-electric-50 text-electric-800 border-electric-200',
      resolved: 'bg-sage-50 text-sage-800 border-sage-200',
      closed: 'bg-base-200 text-base-600 border-base-300',
    };
    return variants[status] || variants.open;
  };

  return (
    <ShellLayout>
      <div className="space-y-6">
        <div className="flex flex-col gap-3 sm:flex-row sm:items-end sm:justify-between">
          <div>
            <h1 className="text-2xl font-semibold tracking-tight text-base-900">Support tickets</h1>
            <p className="text-sm text-base-500">Support tickets and requests across all tenants.</p>
          </div>
          <div className="flex flex-col gap-1 sm:w-56">
            <label className="label" htmlFor="support-status-filter">Filter by status</label>
            <select
              id="support-status-filter"
              value={statusFilter}
              onChange={(e) => setStatusFilter(e.target.value)}
              className="input text-sm"
            >
              <option value="">All statuses</option>
              <option value="open">Open</option>
              <option value="in_progress">In progress</option>
              <option value="resolved">Resolved</option>
            </select>
          </div>
        </div>

        {error && (
          <div className="rounded-md border border-red-200 bg-red-50 p-4 text-sm text-red-800">
            {error}
          </div>
        )}

        <DataTable
          caption="Support tickets"
          columns={[
            { key: 'type', label: 'Type' },
            { key: 'title', label: 'Title' },
            { key: 'description', label: 'Description' },
            { key: 'status', label: 'Status', sortable: true },
            { key: 'createdAt', label: 'Created at', sortable: true },
          ]}
          data={filtered}
          rowKey={(t) => t.id}
          renderCell={(row, key) => {
            if (key === 'type') {
              return (
                <span className="rounded-md border border-base-300 bg-base-100 px-2 py-0.5 text-xs text-base-700">
                  {row.type}
                </span>
              );
            }
            if (key === 'status') {
              return <span className={`badge ${statusBadge(row.status)}`}>{row.status.replace(/_/g, ' ')}</span>;
            }
            if (key === 'description') {
              return (
                <span className="text-base-500 line-clamp-1">{row.description ?? '—'}</span>
              );
            }
            if (key === 'createdAt') {
              return (
                <span className="text-sm text-base-500">{new Date(row.createdAt).toLocaleString()}</span>
              );
            }
            const v = row[key as keyof SupportTicket];
            return <span className="text-base-900">{v == null ? '—' : String(v)}</span>;
          }}
          emptyMessage="No support tickets"
          hasMore={Boolean(nextCursor)}
          loadingMore={loadingMore}
          onLoadMore={() => void loadMore()}
          loadMoreLabel="Load older support tickets"
        />
      </div>
    </ShellLayout>
  );
}
