'use client';

import { useCallback, useEffect, useState } from 'react';
import { fetchJson } from '@/lib/api';
import { TaxComplianceReturn } from '@/lib/types';
import { ShellLayout } from '@/components/layout';
import { DataTable } from '@/components/data-table';
import { useAdminLiveRefresh } from '@/components/websocket-provider';

const inputClass = 'input';

function statusClass(status: string): string {
  if (status === 'accepted' || status === 'settled') return 'bg-sage-50 text-sage-800';
  if (status === 'rejected') return 'bg-coral-50 text-coral-800';
  return 'bg-electric-50 text-electric-800';
}

function money(value: number | undefined): string {
  return new Intl.NumberFormat('en-KE', { style: 'currency', currency: 'KES' }).format(value ?? 0);
}

function period(row: TaxComplianceReturn): string {
  return `${new Date(row.period_start).toLocaleDateString()} – ${new Date(row.period_end).toLocaleDateString()}`;
}

type EtimsDevice = {
  id: string;
  tenantId: string;
  status: string;
  registeredAt: string;
  initialisedAt: string | null;
};

type EtimsReceipt = {
  id: string;
  tenantId: string;
  status: string;
  documentType: string;
  total: string | null;
  vatTotal: string | null;
  itemCount: number | null;
  createdAt: string;
  issuedAt: string | null;
};

type EtimsZReport = {
  id: string;
  tenantId: string;
  zNumber: number;
  businessDate: string;
  invoiceCount: number;
  total: string;
  vatTotal: string;
  pendingCount: number;
  rejectedCount: number;
  status: string;
  createdAt: string;
};
type EtimsCursors = { devices: string | null; receipts: string | null; zReports: string | null };
type ReturnCollection = 'vat' | 'tot';
type ReturnCursors = { vat: string | null; tot: string | null };

function ComplianceTable({ rows, caption, hasMore, loadingMore, onLoadMore }: {
  rows: TaxComplianceReturn[];
  caption: string;
  hasMore: boolean;
  loadingMore: boolean;
  onLoadMore: () => void;
}) {
  return (
    <DataTable
      caption={caption}
      columns={[
        { key: 'taxpayer', label: 'Taxpayer' },
        { key: 'period', label: 'Period', sortable: true },
        { key: 'evidence', label: 'Evidence' },
        { key: 'status', label: 'Status' },
        { key: 'updated', label: 'Updated', sortable: true },
      ]}
      data={rows}
      rowKey={(row) => `${row.tax_type}-${row.id}`}
      renderCell={(row, key) => {
        if (key === 'taxpayer') return <span><strong className="block font-medium">{row.tax_entity.displayLabel}</strong><span className="text-sm text-base-600">{row.tax_entity.legalForm}</span></span>;
        if (key === 'period') return <span>{period(row)}</span>;
        if (key === 'evidence') return row.tax_type === 'vat'
          ? <span>Output {money(row.output_vat)} · Input {money(row.eligible_input_vat)} · Adjustments {money(row.adjustments)} · Net {money(row.net_payable)}</span>
          : <span>Gross {money(row.gross_sales)} · Estimate {money(row.estimate)}</span>;
        if (key === 'status') return <span><span className={`badge ${statusClass(row.status)}`}>{row.status}</span>{row.rejection_reason && <span className="mt-1 block text-sm text-red-700">{row.rejection_reason}</span>}{!!row.status_events?.length && <span className="mt-1 block text-sm text-base-600">{row.status_events.length} audited transition{row.status_events.length === 1 ? '' : 's'}</span>}</span>;
        if (key === 'updated') return <span>{new Date(row.updated_at).toLocaleString()}</span>;
        return null;
      }}
      emptyMessage="No period evidence matches this filter."
      hasMore={hasMore}
      loadingMore={loadingMore}
      onLoadMore={onLoadMore}
      loadMoreLabel="Load older return evidence"
    />
  );
}

export default function TaxCompliancePage() {
  const [vatReturns, setVatReturns] = useState<TaxComplianceReturn[]>([]);
  const [totReturns, setTotReturns] = useState<TaxComplianceReturn[]>([]);
  const [etimsDevices, setEtimsDevices] = useState<EtimsDevice[]>([]);
  const [etimsReceipts, setEtimsReceipts] = useState<EtimsReceipt[]>([]);
  const [etimsZReports, setEtimsZReports] = useState<EtimsZReport[]>([]);
  const [status, setStatus] = useState('');
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [nextCursors, setNextCursors] = useState<EtimsCursors>({ devices: null, receipts: null, zReports: null });
  const [returnCursors, setReturnCursors] = useState<ReturnCursors>({ vat: null, tot: null });
  const [loadingMoreReturns, setLoadingMoreReturns] = useState<{ vat: boolean; tot: boolean }>({ vat: false, tot: false });
  const [loadingMore, setLoadingMore] = useState<{ devices: boolean; receipts: boolean; zReports: boolean }>({ devices: false, receipts: false, zReports: false });

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const params = new URLSearchParams({ limit: '100' });
      if (status) params.set('status', status);
      const [response, etims] = await Promise.all([
        fetchJson<{ vat_returns: TaxComplianceReturn[]; tot_returns: TaxComplianceReturn[]; vatNextCursor: string | null; totNextCursor: string | null }>(`/api/admin/tax-compliance?${params}`),
        fetchJson<{ devices: EtimsDevice[]; receipts: EtimsReceipt[]; zReports: EtimsZReport[]; nextCursors: EtimsCursors }>('/api/admin/etims-records?limit=100'),
      ]);
      setVatReturns(response.vat_returns);
      setTotReturns(response.tot_returns);
      setReturnCursors({ vat: response.vatNextCursor, tot: response.totNextCursor });
      setEtimsDevices(etims.devices ?? []);
      setEtimsReceipts(etims.receipts ?? []);
      setEtimsZReports(etims.zReports ?? []);
      setNextCursors(etims.nextCursors ?? { devices: null, receipts: null, zReports: null });
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load compliance evidence');
    } finally {
      setLoading(false);
    }
  }, [status]);
  const loadMoreReturns = useCallback(async (collection: ReturnCollection) => {
    const cursor = returnCursors[collection];
    if (!cursor || loadingMoreReturns[collection]) return;
    setLoadingMoreReturns((current) => ({ ...current, [collection]: true }));
    try {
      const params = new URLSearchParams({ limit: '100', [`${collection}Cursor`]: cursor });
      if (status) params.set('status', status);
      const response = await fetchJson<{
        vat_returns?: TaxComplianceReturn[];
        tot_returns?: TaxComplianceReturn[];
        vatNextCursor: string | null;
        totNextCursor: string | null;
      }>(`/api/admin/tax-compliance?${params}`);
      if (collection === 'vat') setVatReturns((current) => [...current, ...(response.vat_returns ?? [])]);
      if (collection === 'tot') setTotReturns((current) => [...current, ...(response.tot_returns ?? [])]);
      setReturnCursors((current) => ({
        ...current,
        [collection]: collection === 'vat' ? response.vatNextCursor : response.totNextCursor,
      }));
      setError(null);
    } catch (err) {
      setError(err instanceof Error ? err.message : `Failed to load more ${collection.toUpperCase()} returns`);
    } finally {
      setLoadingMoreReturns((current) => ({ ...current, [collection]: false }));
    }
  }, [loadingMoreReturns, returnCursors, status]);
  const loadMore = useCallback(async (collection: keyof EtimsCursors) => {
    const cursor = nextCursors[collection];
    if (!cursor || loadingMore[collection]) return;
    setLoadingMore((current) => ({ ...current, [collection]: true }));
    try {
      const params = new URLSearchParams({ limit: '100', [`${collection}Cursor`]: cursor });
      const response = await fetchJson<{
        devices?: EtimsDevice[];
        receipts?: EtimsReceipt[];
        zReports?: EtimsZReport[];
        nextCursors: EtimsCursors;
      }>(`/api/admin/etims-records?${params}`);
      if (collection === 'devices') setEtimsDevices((current) => [...current, ...(response.devices ?? [])]);
      if (collection === 'receipts') setEtimsReceipts((current) => [...current, ...(response.receipts ?? [])]);
      if (collection === 'zReports') setEtimsZReports((current) => [...current, ...(response.zReports ?? [])]);
      setNextCursors((current) => ({ ...current, [collection]: response.nextCursors[collection] }));
      setError(null);
    } catch (err) {
      setError(err instanceof Error ? err.message : `Failed to load more eTIMS ${collection}`);
    } finally {
      setLoadingMore((current) => ({ ...current, [collection]: false }));
    }
  }, [loadingMore, nextCursors]);
  useAdminLiveRefresh(load, ['tax-compliance']);

  useEffect(() => { void load(); }, [load]);

  return (
    <ShellLayout>
      <div className="space-y-6">
        <div className="flex flex-wrap items-end justify-between gap-4">
          <div>
            <h1 className="text-2xl font-semibold tracking-tight text-base-900">Tax compliance evidence</h1>
            <p className="text-sm text-base-500">Cross-tenant review of prepared VAT/TOT evidence. These records are not KRA submissions.</p>
          </div>
          <label className="text-sm text-base-700" htmlFor="compliance-status">Status
            <select id="compliance-status" name="status" className={inputClass} value={status} onChange={(event) => setStatus(event.target.value)}>
              <option value="">All statuses</option>
              {['prepared', 'submitted', 'accepted', 'rejected', 'settled'].map((value) => <option key={value} value={value}>{value}</option>)}
            </select>
          </label>
        </div>
        {error && <div role="alert" className="rounded-md border border-red-200 bg-red-50 p-4 text-sm text-red-800">{error}</div>}
        {loading && <div role="status" className="rounded-md border border-base-200 bg-white p-5 text-sm text-base-500">Loading compliance evidence…</div>}
        {!loading && !error && <>
          <section className="rounded-xl border border-base-200 bg-white shadow-sm">
            <div className="border-b border-base-200 px-5 py-4"><h2 className="font-semibold text-base-900">VAT returns</h2></div>
            <div className="p-4 sm:p-5"><ComplianceTable caption="VAT return evidence" rows={vatReturns} hasMore={Boolean(returnCursors.vat)} loadingMore={loadingMoreReturns.vat} onLoadMore={() => void loadMoreReturns('vat')} /></div>
          </section>
          <section className="rounded-xl border border-base-200 bg-white shadow-sm">
            <div className="border-b border-base-200 px-5 py-4"><h2 className="font-semibold text-base-900">TOT returns</h2></div>
            <div className="p-4 sm:p-5"><ComplianceTable caption="Turnover tax return evidence" rows={totReturns} hasMore={Boolean(returnCursors.tot)} loadingMore={loadingMoreReturns.tot} onLoadMore={() => void loadMoreReturns('tot')} /></div>
          </section>
          <section className="rounded-xl border border-base-200 bg-white shadow-sm">
            <div className="border-b border-base-200 px-5 py-4">
              <h2 className="font-semibold text-base-900">eTIMS device status</h2>
              <p className="mt-1 text-sm text-base-500">Tax identifiers, device identifiers, and signing credentials are withheld.</p>
            </div>
            <div className="p-4 sm:p-5">
              <DataTable caption="eTIMS device status across shops" columns={[
                { key: 'tenantId', label: 'Shop ID', sortable: true },
                { key: 'status', label: 'Status', sortable: true },
                { key: 'registeredAt', label: 'Registered', sortable: true },
                { key: 'initialisedAt', label: 'Initialised', sortable: true },
              ]} data={etimsDevices} rowKey={(device) => device.id} renderCell={(device, key) => {
                if (key === 'tenantId') return <span className="font-mono">{device.tenantId}</span>;
                if (key === 'status') return <span className={`badge ${statusClass(device.status)}`}>{device.status}</span>;
                if (key === 'registeredAt') return <span>{new Date(device.registeredAt).toLocaleString()}</span>;
                if (key === 'initialisedAt') return <span>{device.initialisedAt ? new Date(device.initialisedAt).toLocaleString() : '—'}</span>;
                return null;
              }}
              emptyMessage="No eTIMS devices registered"
              hasMore={Boolean(nextCursors.devices)}
              loadingMore={loadingMore.devices}
              onLoadMore={() => void loadMore('devices')}
              loadMoreLabel="Load more devices"
            />
            </div>
          </section>
          <section className="rounded-xl border border-base-200 bg-white shadow-sm">
            <div className="border-b border-base-200 px-5 py-4">
              <h2 className="font-semibold text-base-900">eTIMS receipt queue</h2>
              <p className="mt-1 text-sm text-base-500">Receipt numbers, buyer details, payloads, and QR data are withheld.</p>
            </div>
            <div className="p-4 sm:p-5">
              <DataTable caption="eTIMS receipts across shops" columns={[
                { key: 'createdAt', label: 'Created', sortable: true },
                { key: 'tenantId', label: 'Shop ID', sortable: true },
                { key: 'documentType', label: 'Document', sortable: true },
                { key: 'status', label: 'Status', sortable: true },
                { key: 'total', label: 'Total' },
                { key: 'vatTotal', label: 'VAT' },
                { key: 'itemCount', label: 'Items', sortable: true, align: 'right' },
                { key: 'issuedAt', label: 'Issued', sortable: true },
              ]} data={etimsReceipts} rowKey={(receipt) => receipt.id} renderCell={(receipt, key) => {
                if (key === 'createdAt') return <span>{new Date(receipt.createdAt).toLocaleString()}</span>;
                if (key === 'tenantId') return <span className="font-mono">{receipt.tenantId}</span>;
                if (key === 'documentType') return <span>{receipt.documentType.replaceAll('_', ' ')}</span>;
                if (key === 'status') return <span className={`badge ${statusClass(receipt.status)}`}>{receipt.status}</span>;
                if (key === 'total') return <span>{receipt.total ? `KES ${receipt.total}` : '—'}</span>;
                if (key === 'vatTotal') return <span>{receipt.vatTotal ? `KES ${receipt.vatTotal}` : '—'}</span>;
                if (key === 'itemCount') return <span>{receipt.itemCount ?? '—'}</span>;
                if (key === 'issuedAt') return <span>{receipt.issuedAt ? new Date(receipt.issuedAt).toLocaleString() : '—'}</span>;
                return null;
              }}
              emptyMessage="No eTIMS receipts"
              hasMore={Boolean(nextCursors.receipts)}
              loadingMore={loadingMore.receipts}
              onLoadMore={() => void loadMore('receipts')}
              loadMoreLabel="Load more receipts"
            />
            </div>
          </section>
          <section className="rounded-xl border border-base-200 bg-white shadow-sm">
            <div className="border-b border-base-200 px-5 py-4">
              <h2 className="font-semibold text-base-900">eTIMS Z reports</h2>
              <p className="mt-1 text-sm text-base-500">Daily submission and reconciliation totals; failure details and device identifiers are withheld.</p>
            </div>
            <div className="p-4 sm:p-5">
              <DataTable caption="eTIMS Z reports across shops" columns={[
                { key: 'tenantId', label: 'Shop ID', sortable: true },
                { key: 'businessDate', label: 'Business date', sortable: true },
                { key: 'zNumber', label: 'Z number', sortable: true },
                { key: 'invoiceCount', label: 'Invoices', sortable: true, align: 'right' },
                { key: 'total', label: 'Total' },
                { key: 'vatTotal', label: 'VAT' },
                { key: 'pendingCount', label: 'Pending', sortable: true, align: 'right' },
                { key: 'rejectedCount', label: 'Rejected', sortable: true, align: 'right' },
                { key: 'status', label: 'Status', sortable: true },
              ]} data={etimsZReports} rowKey={(report) => report.id} renderCell={(report, key) => {
                if (key === 'tenantId') return <span className="font-mono">{report.tenantId}</span>;
                if (key === 'businessDate') return <span>{new Date(report.businessDate).toLocaleDateString()}</span>;
                if (key === 'zNumber') return <span>{report.zNumber}</span>;
                if (key === 'invoiceCount') return <span>{report.invoiceCount}</span>;
                if (key === 'total') return <span>KES {report.total}</span>;
                if (key === 'vatTotal') return <span>KES {report.vatTotal}</span>;
                if (key === 'pendingCount') return <span>{report.pendingCount}</span>;
                if (key === 'rejectedCount') return <span>{report.rejectedCount}</span>;
                if (key === 'status') return <span className={`badge ${statusClass(report.status)}`}>{report.status}</span>;
                return null;
              }}
              emptyMessage="No eTIMS Z reports"
              hasMore={Boolean(nextCursors.zReports)}
              loadingMore={loadingMore.zReports}
              onLoadMore={() => void loadMore('zReports')}
              loadMoreLabel="Load more Z reports"
            />
            </div>
          </section>
        </>}
      </div>
    </ShellLayout>
  );
}
