'use client';

import { useCallback, useEffect, useState } from 'react';
import { fetchJson } from '@/lib/api';
import { Sale } from '@/lib/types';
import { ShellLayout } from '@/components/layout';
import { DataTable } from '@/components/data-table';
import { useAdminLiveRefresh } from '@/components/websocket-provider';

type SalesResponse = {
  sales: Sale[];
  nextCursor: string | null;
  summary: { total: number; profit: number; transactions: number };
};

type SaleConflict = {
  id: string;
  tenantId: string;
  reason: string;
  status: string;
  createdAt: string;
  resolvedAt: string | null;
};
type DetailCursors = { items: string | null; payments: string | null; evidence: string | null };

type SaleLineItem = {
  id: string;
  tenantId: string;
  saleId: string;
  productName: string;
  quantity: number;
  unitPrice: number;
  unitCost: number;
  taxableAmount: number | null;
  vatAmount: number | null;
  taxClass: string | null;
  vatRateBps: number | null;
  portion: string;
  portionMl: number;
};

type SaleEvidenceRecord = {
  id: string;
  tenantId: string;
  saleId: string | null;
  mimeType: string;
  byteSize: number | null;
  createdAt: string;
};

type SalePaymentRecord = {
  id: string;
  tenantId: string;
  saleId: string;
  method: string;
  amount: number;
  tendered: number | null;
  change: number | null;
  status: string;
  createdAt: string;
};

function dateBound(value: string, endOfDay: boolean): string {
  if (!value) return '';
  return new Date(`${value}T${endOfDay ? '23:59:59.999' : '00:00:00'}`).toISOString();
}

export default function SalesPage() {
  const [data, setData] = useState<Sale[]>([]);
  const [conflicts, setConflicts] = useState<SaleConflict[]>([]);
  const [lineItems, setLineItems] = useState<SaleLineItem[]>([]);
  const [payments, setPayments] = useState<SalePaymentRecord[]>([]);
  const [evidence, setEvidence] = useState<SaleEvidenceRecord[]>([]);
  const [detailCursors, setDetailCursors] = useState<DetailCursors>({ items: null, payments: null, evidence: null });
  const [conflictCursor, setConflictCursor] = useState<string | null>(null);
  const [loadingMoreDetails, setLoadingMoreDetails] = useState<{ items: boolean; payments: boolean; evidence: boolean; conflicts: boolean }>({ items: false, payments: false, evidence: false, conflicts: false });
  const [summary, setSummary] = useState({ total: 0, profit: 0, transactions: 0 });
  const [nextCursor, setNextCursor] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);
  const [loadingMore, setLoadingMore] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [filter, setFilter] = useState<{ from: string; to: string; tenantId: string }>({
    from: '',
    to: '',
    tenantId: '',
  });

  const load = useCallback(async (cursor?: string, append = false) => {
    if (append) setLoadingMore(true);
    else {
      setLoading(true);
      setNextCursor(null);
    }
    try {
      const params = new URLSearchParams();
      if (filter.from) params.set('from', dateBound(filter.from, false));
      if (filter.to) params.set('to', dateBound(filter.to, true));
      if (filter.tenantId) params.set('tenantId', filter.tenantId);
      params.set('limit', '100');
      if (cursor) params.set('cursor', cursor);
      const detailParams = new URLSearchParams();
      if (filter.from) detailParams.set('from', dateBound(filter.from, false));
      if (filter.to) detailParams.set('to', dateBound(filter.to, true));
      if (filter.tenantId) detailParams.set('tenantId', filter.tenantId);
      detailParams.set('limit', '100');
      const conflictParams = new URLSearchParams(detailParams);
      conflictParams.set('limit', '100');
      const [res, conflictRes, detailRes] = await Promise.all([
        fetchJson<SalesResponse>(`/api/admin/sales?${params.toString()}`),
        fetchJson<{ conflicts: SaleConflict[]; nextCursor: string | null }>(`/api/admin/sale-conflicts?${conflictParams}`),
        fetchJson<{ items: SaleLineItem[]; payments: SalePaymentRecord[]; evidence: SaleEvidenceRecord[]; nextCursors: DetailCursors }>(`/api/admin/sale-records?${detailParams.toString()}`),
      ]);
      setData((current) => append ? [...current, ...res.sales] : res.sales);
      setConflicts(conflictRes.conflicts ?? []);
      setConflictCursor(conflictRes.nextCursor);
      setLineItems(detailRes.items ?? []);
      setPayments(detailRes.payments ?? []);
      setEvidence(detailRes.evidence ?? []);
      setDetailCursors(detailRes.nextCursors ?? { items: null, payments: null, evidence: null });
      setSummary(res.summary);
      setNextCursor(res.nextCursor);
      setError(null);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load sales');
    } finally {
      setLoading(false);
      setLoadingMore(false);
    }
  }, [filter]);
  const loadMoreDetails = useCallback(async (collection: keyof DetailCursors) => {
    const cursor = detailCursors[collection];
    if (!cursor || loadingMoreDetails[collection]) return;
    setLoadingMoreDetails((current) => ({ ...current, [collection]: true }));
    try {
      const params = new URLSearchParams();
      if (filter.from) params.set('from', dateBound(filter.from, false));
      if (filter.to) params.set('to', dateBound(filter.to, true));
      if (filter.tenantId) params.set('tenantId', filter.tenantId);
      params.set('limit', '100');
      params.set(`${collection}Cursor`, cursor);
      const response = await fetchJson<{
        items?: SaleLineItem[];
        payments?: SalePaymentRecord[];
        evidence?: SaleEvidenceRecord[];
        nextCursors: DetailCursors;
      }>(`/api/admin/sale-records?${params}`);
      if (collection === 'items') setLineItems((current) => [...current, ...(response.items ?? [])]);
      if (collection === 'payments') setPayments((current) => [...current, ...(response.payments ?? [])]);
      if (collection === 'evidence') setEvidence((current) => [...current, ...(response.evidence ?? [])]);
      setDetailCursors((current) => ({ ...current, [collection]: response.nextCursors[collection] }));
      setError(null);
    } catch (err) {
      setError(err instanceof Error ? err.message : `Failed to load more sale ${collection}`);
    } finally {
      setLoadingMoreDetails((current) => ({ ...current, [collection]: false }));
    }
  }, [detailCursors, filter, loadingMoreDetails]);
  const loadMoreConflicts = useCallback(async () => {
    if (!conflictCursor || loadingMoreDetails.conflicts) return;
    setLoadingMoreDetails((current) => ({ ...current, conflicts: true }));
    try {
      const params = new URLSearchParams({ limit: '100', cursor: conflictCursor });
      if (filter.from) params.set('from', dateBound(filter.from, false));
      if (filter.to) params.set('to', dateBound(filter.to, true));
      if (filter.tenantId) params.set('tenantId', filter.tenantId);
      const response = await fetchJson<{ conflicts: SaleConflict[]; nextCursor: string | null }>(`/api/admin/sale-conflicts?${params}`);
      setConflicts((current) => [...current, ...response.conflicts]);
      setConflictCursor(response.nextCursor);
      setError(null);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load more sale conflicts');
    } finally {
      setLoadingMoreDetails((current) => ({ ...current, conflicts: false }));
    }
  }, [conflictCursor, filter, loadingMoreDetails.conflicts]);
  useAdminLiveRefresh(load, ['sales']);

  useEffect(() => {
    load();
  }, [load]);

  const fmt = (n: number) => new Intl.NumberFormat('en-KE', { style: 'currency', currency: 'KES' }).format(n);

  return (
    <ShellLayout>
      <div className="space-y-6">
        <div className="flex items-center justify-between">
          <div>
            <h1 className="text-2xl font-semibold tracking-tight text-base-900">Sales</h1>
            <p className="text-sm text-base-500">Sales across all tenant shops.</p>
          </div>
        </div>

        {error && (
          <div className="rounded-md border border-red-200 bg-red-50 p-4 text-sm text-red-800">
            {error}
          </div>
        )}

        <div className="grid grid-cols-1 gap-4 sm:grid-cols-4">
          <div className="card p-4">
            <p className="text-xs font-medium text-base-500">Total sales</p>
            <p className="text-lg font-semibold text-base-900">{fmt(summary.total)}</p>
          </div>
          <div className="card p-4">
            <p className="text-xs font-medium text-base-500">Total profit</p>
            <p className="text-lg font-semibold text-base-900">{fmt(summary.profit)}</p>
          </div>
          <div className="card p-4">
            <p className="text-xs font-medium text-base-500">Transactions</p>
            <p className="text-lg font-semibold text-base-900">{summary.transactions}</p>
          </div>
          <div className="card p-4">
            <p className="text-xs font-medium text-base-500">Avg. transaction</p>
            <p className="text-lg font-semibold text-base-900">{summary.transactions ? fmt(summary.total / summary.transactions) : '--'}</p>
          </div>
        </div>

        <div className="card p-5">
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-3 mb-4">
            <div className="flex flex-col gap-2">
              <label className="label" htmlFor="sales-from">From</label>
              <input
                id="sales-from"
                name="from"
                type="date"
                aria-describedby="sales-date-help"
                value={filter.from}
                onChange={(e) => setFilter({ ...filter, from: e.target.value })}
                className="input"
              />
            </div>
            <div className="flex flex-col gap-2">
              <label className="label" htmlFor="sales-to">To</label>
              <input
                id="sales-to"
                name="to"
                type="date"
                aria-describedby="sales-date-help"
                value={filter.to}
                onChange={(e) => setFilter({ ...filter, to: e.target.value })}
                className="input"
              />
            </div>
            <div className="flex flex-col gap-2">
              <label className="label" htmlFor="sales-tenant">Tenant</label>
              <input
                id="sales-tenant"
                name="tenant"
                value={filter.tenantId}
                onChange={(e) => setFilter({ ...filter, tenantId: e.target.value })}
                placeholder="tenant ID"
                className="input"
              />
            </div>
          </div>
          <p id="sales-date-help" className="text-xs text-base-500">
            A blank From date defaults to 30 days ago; a blank To date includes sales through now.
          </p>
        </div>

        <p className="text-sm text-base-500" role="status">
          Showing {data.length} of {summary.transactions} matching sales.
        </p>

        <DataTable
          caption="Sales records"
          columns={[
            { key: 'createdAt', label: 'Date', sortable: true },
            { key: 'tenant.shopName', label: 'Shop' },
            { key: 'total', label: 'Total', sortable: true, align: 'right' },
            { key: 'profit', label: 'Profit', sortable: true, align: 'right' },
            { key: 'paymentMethod', label: 'Payment method' },
          ]}
          data={data}
          rowKey={(r) => r.id}
          renderCell={(row, key) => {
            if (key === 'createdAt') {
              return <span className="text-base-900">{new Date(row.createdAt).toLocaleDateString()}</span>;
            }
            if (key === 'tenant.shopName') {
              return <span className="text-base-900">{row.tenant?.shopName ?? row.tenantId}</span>;
            }
            if (key === 'total' || key === 'profit') {
              return <span className="font-mono tabular-nums text-base-900">{fmt(row[key as keyof Sale] as number)}</span>;
            }
            const v = row[key as keyof Sale];
            return <span className="text-base-900">{v == null ? '—' : String(v)}</span>;
          }}
          emptyMessage="No sales"
        />
        {nextCursor && (
          <button
            type="button"
            className="button-secondary min-h-11 w-full"
            onClick={() => void load(nextCursor, true)}
            disabled={loading || loadingMore}
          >
            {loadingMore ? 'Loading sales…' : 'Load more sales'}
          </button>
        )}
        <section className="card space-y-3 p-5" aria-labelledby="sale-conflicts-heading">
          <div>
            <h2 id="sale-conflicts-heading" className="text-sm font-semibold text-base-900">Sale sync conflicts</h2>
            <p className="text-xs text-base-500">Newest first; load older conflicts on demand. Sale payloads and device identifiers are withheld.</p>
          </div>
          <DataTable
            caption="Sale synchronization conflicts"
            columns={[
              { key: 'createdAt', label: 'Date', sortable: true },
              { key: 'tenantId', label: 'Shop ID', sortable: true },
              { key: 'status', label: 'Status', sortable: true },
              { key: 'reason', label: 'Reason' },
              { key: 'resolvedAt', label: 'Resolved', sortable: true },
            ]}
            data={conflicts}
            rowKey={(conflict) => conflict.id}
            renderCell={(conflict, key) => {
              if (key === 'createdAt') return <span>{new Date(conflict.createdAt).toLocaleString()}</span>;
              if (key === 'tenantId') return <span className="font-mono">{conflict.tenantId}</span>;
              if (key === 'status') return <span className="badge badge-medium">{conflict.status}</span>;
              if (key === 'reason') return <span>{conflict.reason}</span>;
              if (key === 'resolvedAt') return <span>{conflict.resolvedAt ? new Date(conflict.resolvedAt).toLocaleString() : '—'}</span>;
              return null;
            }}
            emptyMessage={loading ? 'Loading sale conflicts…' : 'No sale sync conflicts'}
            hasMore={Boolean(conflictCursor)}
            loadingMore={loadingMoreDetails.conflicts}
            onLoadMore={() => void loadMoreConflicts()}
            loadMoreLabel="Load more conflicts"
          />
        </section>
        <section className="card space-y-3 p-5" aria-labelledby="sale-items-heading">
          <div>
            <h2 id="sale-items-heading" className="text-sm font-semibold text-base-900">Sale line items</h2>
            <p className="text-xs text-base-500">Newest first; load older lines on demand. Buyer, staff, and tender references are withheld.</p>
          </div>
          <DataTable
            caption="Sale line items across shops"
            columns={[
              { key: 'saleId', label: 'Sale ID', sortable: true },
              { key: 'tenantId', label: 'Shop ID', sortable: true },
              { key: 'productName', label: 'Product', sortable: true },
              { key: 'quantity', label: 'Quantity', sortable: true, align: 'right' },
              { key: 'unitPrice', label: 'Unit price', sortable: true, align: 'right' },
              { key: 'unitCost', label: 'Unit cost', sortable: true, align: 'right' },
              { key: 'taxableAmount', label: 'Taxable', align: 'right' },
              { key: 'vatAmount', label: 'VAT', align: 'right' },
              { key: 'taxClass', label: 'Tax class' },
            ]}
            data={lineItems}
            rowKey={(item) => item.id}
            renderCell={(item, key) => {
              if (key === 'saleId') return <span className="font-mono">{item.saleId}</span>;
              if (key === 'tenantId') return <span className="font-mono">{item.tenantId}</span>;
              if (key === 'productName') return <span>{item.productName}</span>;
              if (key === 'quantity') return <span>{item.quantity.toLocaleString()}</span>;
              if (key === 'unitPrice' || key === 'unitCost') return <span>{fmt(item[key])}</span>;
              if (key === 'taxableAmount' || key === 'vatAmount') return <span>{item[key] == null ? '—' : fmt(item[key]!)}</span>;
              if (key === 'taxClass') return <span>{item.taxClass ?? '—'}</span>;
              return null;
            }}
            emptyMessage={loading ? 'Loading sale line items…' : 'No sale line items'}
            hasMore={Boolean(detailCursors.items)}
            loadingMore={loadingMoreDetails.items}
            onLoadMore={() => void loadMoreDetails('items')}
            loadMoreLabel="Load more line items"
          />
        </section>
        <section className="card space-y-3 p-5" aria-labelledby="sale-payments-heading">
          <div>
            <h2 id="sale-payments-heading" className="text-sm font-semibold text-base-900">Sale tender records</h2>
            <p className="text-xs text-base-500">Newest first; load older tenders on demand. Local retry IDs and tender references are withheld.</p>
          </div>
          <DataTable
            caption="Sale tender records across shops"
            columns={[
              { key: 'createdAt', label: 'Date', sortable: true },
              { key: 'tenantId', label: 'Shop ID', sortable: true },
              { key: 'saleId', label: 'Sale ID', sortable: true },
              { key: 'method', label: 'Method', sortable: true },
              { key: 'amount', label: 'Amount', sortable: true, align: 'right' },
              { key: 'tendered', label: 'Tendered', sortable: true, align: 'right' },
              { key: 'change', label: 'Change', sortable: true, align: 'right' },
              { key: 'status', label: 'Status', sortable: true },
            ]}
            data={payments}
            rowKey={(payment) => payment.id}
            renderCell={(payment, key) => {
              if (key === 'createdAt') return <span>{new Date(payment.createdAt).toLocaleString()}</span>;
              if (key === 'tenantId') return <span className="font-mono">{payment.tenantId}</span>;
              if (key === 'saleId') return <span className="font-mono">{payment.saleId}</span>;
              if (key === 'method') return <span>{payment.method}</span>;
              if (key === 'amount') return <span>{fmt(payment.amount)}</span>;
              if (key === 'tendered') return <span>{payment.tendered == null ? '—' : fmt(payment.tendered)}</span>;
              if (key === 'change') return <span>{payment.change == null ? '—' : fmt(payment.change)}</span>;
              if (key === 'status') return <span>{payment.status}</span>;
              return null;
            }}
            emptyMessage={loading ? 'Loading sale tenders…' : 'No sale tender records'}
            hasMore={Boolean(detailCursors.payments)}
            loadingMore={loadingMoreDetails.payments}
            onLoadMore={() => void loadMoreDetails('payments')}
            loadMoreLabel="Load more tenders"
          />
        </section>
        <section className="card space-y-3 p-5" aria-labelledby="sale-evidence-heading">
          <div>
            <h2 id="sale-evidence-heading" className="text-sm font-semibold text-base-900">Sale evidence metadata</h2>
            <p className="text-xs text-base-500">Photo content, storage object keys, URLs, and uploader identities are withheld.</p>
          </div>
          <DataTable
            caption="Sale evidence metadata across shops"
            columns={[
              { key: 'createdAt', label: 'Uploaded', sortable: true },
              { key: 'tenantId', label: 'Shop ID', sortable: true },
              { key: 'saleId', label: 'Sale ID', sortable: true },
              { key: 'mimeType', label: 'Media type', sortable: true },
              { key: 'byteSize', label: 'File size', sortable: true, align: 'right' },
            ]}
            data={evidence}
            rowKey={(record) => record.id}
            renderCell={(record, key) => {
              if (key === 'createdAt') return <span>{new Date(record.createdAt).toLocaleString()}</span>;
              if (key === 'tenantId') return <span className="font-mono">{record.tenantId}</span>;
              if (key === 'saleId') return <span className="font-mono">{record.saleId ?? '—'}</span>;
              if (key === 'mimeType') return <span>{record.mimeType}</span>;
              if (key === 'byteSize') return <span>{record.byteSize == null ? '—' : `${record.byteSize.toLocaleString()} bytes`}</span>;
              return null;
            }}
            emptyMessage={loading ? 'Loading sale evidence…' : 'No sale evidence'}
            hasMore={Boolean(detailCursors.evidence)}
            loadingMore={loadingMoreDetails.evidence}
            onLoadMore={() => void loadMoreDetails('evidence')}
            loadMoreLabel="Load more evidence"
          />
        </section>
      </div>
    </ShellLayout>
  );
}
