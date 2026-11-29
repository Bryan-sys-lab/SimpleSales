'use client';

import { useCallback, useEffect, useState } from 'react';
import { fetchJson } from '@/lib/api';
import { ShellLayout } from '@/components/layout';
import { DataTable } from '@/components/data-table';
import { MetricCard } from '@/components/metric-card';
import { EmptyState } from '@/components/empty-state';
import { useAdminLiveRefresh } from '@/components/websocket-provider';

type Financials = {
  revenue: number;
  expenses: number;
  shopExpenses: number;
  net: number;
  activeCustomers: number;
  averageSubscription: number | null;
  revenueByTenant: { name: string; value: number }[];
  expensesByCategory: { name: string; value: number }[];
  expenseItems: { id: string; category: string; description: string; amount: number; date: string }[];
  shopExpenseItems: { id: string; tenantName: string; category: string; description: string; amount: number; date: string }[];
  costPools: CostPoolRecord[];
  ownerTransactions: OwnerTransactionRecord[];
  paymentIntents: PaymentIntentRecord[];
  incomingCollections: IncomingCollectionRecord[];
  creditExposure: CreditExposure[];
};

type CostPoolRecord = {
  id: string;
  tenantId: string;
  poolType: string;
  investedMinor: number;
  recoveredMinor: number;
  profitMinor: number;
  writtenOffMinor: number;
  remainingQuantityMicrounits: number | null;
  status: string;
  createdAt: string;
  updatedAt: string;
};

type OwnerTransactionRecord = {
  id: string;
  tenantId: string;
  transactionType: string;
  amountMinor: number;
  shiftId: number | null;
  createdAt: string;
};

type PaymentIntentRecord = {
  id: string;
  tenantId: string;
  amountMinor: number;
  status: string;
  paymentMode: string;
  createdAt: string;
};

type IncomingCollectionRecord = {
  id: string;
  tenantId: string;
  amountMinor: number;
  status: string;
  receivedAt: string;
};

type CreditExposure = {
  tenantId: string;
  customerAccounts: number;
  netCreditBalanceMinor: number;
};
type FinancialCursors = {
  expenses: string | null;
  costPools: string | null;
  ownerTransactions: string | null;
  paymentIntents: string | null;
  incomingCollections: string | null;
};

type SubscriptionRow = {
  status: string;
  tenantId: string;
  priceMinor?: number | null;
  tenant?: { shopName?: string | null } | null;
};

type ExpenseRow = {
  id: string;
  source: 'platform' | 'shop';
  tenant?: { shopName?: string | null } | null;
  amount: number;
  category?: string | null;
  description?: string | null;
  date?: string | null;
};

const fmt = (n: number) => new Intl.NumberFormat('en-KE', { style: 'currency', currency: 'KES' }).format(n / 100);

function projectExpenses(items: ExpenseRow[]) {
  const platformExpenses = items.filter((item) => item.source === 'platform');
  const shopExpenses = items.filter((item) => item.source === 'shop');
  const expensesByCategory = Object.entries(platformExpenses.reduce<Record<string, number>>((totals, item) => {
    const category = item.category ?? 'General';
    totals[category] = (totals[category] ?? 0) + item.amount;
    return totals;
  }, {})).map(([name, value]) => ({ name, value }));

  return {
    expenses: platformExpenses.reduce((total, item) => total + item.amount, 0),
    shopExpenses: shopExpenses.reduce((total, item) => total + item.amount, 0),
    expensesByCategory,
    expenseItems: platformExpenses.map((item) => ({
      id: item.id,
      category: item.category ?? 'General',
      description: item.description ?? 'Expense',
      amount: item.amount,
      date: item.date ?? '',
    })),
    shopExpenseItems: shopExpenses.map((item) => ({
      id: item.id,
      tenantName: item.tenant?.shopName ?? 'Unknown shop',
      category: item.category ?? 'General',
      description: item.description ?? 'Expense',
      amount: item.amount,
      date: item.date ?? '',
    })),
  };
}

function BarChart({ title, data, color }: { title: string; data: { name: string; value: number }[]; color: string }) {
  const max = Math.max(...data.map((d) => d.value), 1);
  return (
    <div className="card p-5">
      <h2 className="text-sm font-semibold text-base-900 mb-4">{title}</h2>
      {data.length === 0 ? <EmptyState message="No data available" compact /> : <div className="space-y-3">
        {data.map((d) => (
          <div key={d.name}>
            <div className="flex items-center justify-between text-xs mb-1">
              <span className="text-base-600 truncate">{d.name}</span>
              <span className="font-mono tabular-nums text-base-900">{fmt(d.value)}</span>
            </div>
            <div className="h-2.5 rounded-full bg-base-100 overflow-hidden">
              <div className={`h-full rounded-full ${color}`} style={{ width: `${(d.value / max) * 100}%` }} />
            </div>
          </div>
        ))}
      </div>}
    </div>
  );
}

export default function FinancialsPage() {
  const [data, setData] = useState<Financials | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [nextCursors, setNextCursors] = useState<FinancialCursors>({
    expenses: null,
    costPools: null,
    ownerTransactions: null,
    paymentIntents: null,
    incomingCollections: null,
  });
  const [loadingMore, setLoadingMore] = useState<Record<keyof FinancialCursors, boolean>>({
    expenses: false,
    costPools: false,
    ownerTransactions: false,
    paymentIntents: false,
    incomingCollections: false,
  });

  const load = useCallback(async () => {
    setLoading(true);
    try {
      const [subsRes, expRes, costPoolsRes, ownerTransactionsRes, paymentRecordsRes, creditExposureRes] = await Promise.all([
        fetchJson<{ subscriptions: SubscriptionRow[] }>('/api/admin/billing/subscriptions'),
        fetchJson<{ items: ExpenseRow[]; nextCursor: string | null }>('/api/admin/expenses?limit=100'),
        fetchJson<{ costPools: CostPoolRecord[]; nextCursor: string | null }>('/api/admin/cost-pools?limit=100'),
        fetchJson<{ ownerTransactions: OwnerTransactionRecord[]; nextCursor: string | null }>('/api/admin/owner-transactions?limit=100'),
        fetchJson<{ paymentIntents: PaymentIntentRecord[]; incomingCollections: IncomingCollectionRecord[]; nextCursors: { paymentIntents: string | null; incomingCollections: string | null } }>('/api/admin/payment-records?limit=100'),
        fetchJson<{ shops: CreditExposure[] }>('/api/admin/credit-exposure'),
      ]);
      const active = (subsRes.subscriptions ?? []).filter((item) => item.status === 'active');
      const priced = active.filter((item) => typeof item.priceMinor === 'number');
      const revenue = priced.reduce((total, item) => total + item.priceMinor!, 0);
      const expenseSummary = projectExpenses(expRes.items ?? []);
      const byTenant = priced.map((item) => ({
        name: item.tenant?.shopName ?? item.tenantId,
        value: item.priceMinor!,
      }));
      setData({
        revenue,
        ...expenseSummary,
        net: revenue - expenseSummary.expenses,
        activeCustomers: active.length,
        averageSubscription: priced.length ? Math.round(revenue / priced.length) : null,
        revenueByTenant: byTenant,
        costPools: costPoolsRes.costPools ?? [],
        ownerTransactions: ownerTransactionsRes.ownerTransactions ?? [],
        paymentIntents: paymentRecordsRes.paymentIntents ?? [],
        incomingCollections: paymentRecordsRes.incomingCollections ?? [],
        creditExposure: creditExposureRes.shops ?? [],
      });
      setNextCursors({
        expenses: expRes.nextCursor,
        costPools: costPoolsRes.nextCursor,
        ownerTransactions: ownerTransactionsRes.nextCursor,
        paymentIntents: paymentRecordsRes.nextCursors.paymentIntents,
        incomingCollections: paymentRecordsRes.nextCursors.incomingCollections,
      });
      setError(null);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load financials');
    } finally {
      setLoading(false);
    }
  }, []);
  const loadMore = useCallback(async (collection: keyof FinancialCursors) => {
    const cursor = nextCursors[collection];
    if (!cursor || loadingMore[collection]) return;
    setLoadingMore((current) => ({ ...current, [collection]: true }));
    try {
      const params = new URLSearchParams({ limit: '100' });
      if (collection === 'costPools' || collection === 'ownerTransactions') params.set('cursor', cursor);
      if (collection === 'paymentIntents') params.set('paymentCursor', cursor);
      if (collection === 'incomingCollections') params.set('incomingCursor', cursor);
      if (collection === 'expenses') {
        params.set('cursor', cursor);
        const response = await fetchJson<{ items: ExpenseRow[]; nextCursor: string | null }>(`/api/admin/expenses?${params}`);
        setData((current) => {
          if (!current) return current;
          const previousRows: ExpenseRow[] = [
            ...current.expenseItems.map((item) => ({ ...item, source: 'platform' as const })),
            ...current.shopExpenseItems.map((item) => ({
              ...item,
              source: 'shop' as const,
              tenant: { shopName: item.tenantName },
            })),
          ];
          const expenseSummary = projectExpenses([...previousRows, ...response.items]);
          return {
            ...current,
            ...expenseSummary,
            net: current.revenue - expenseSummary.expenses,
          };
        });
        setNextCursors((current) => ({ ...current, expenses: response.nextCursor }));
      } else if (collection === 'costPools') {
        const response = await fetchJson<{ costPools: CostPoolRecord[]; nextCursor: string | null }>(`/api/admin/cost-pools?${params}`);
        setData((current) => current ? { ...current, costPools: [...current.costPools, ...response.costPools] } : current);
        setNextCursors((current) => ({ ...current, costPools: response.nextCursor }));
      } else if (collection === 'ownerTransactions') {
        const response = await fetchJson<{ ownerTransactions: OwnerTransactionRecord[]; nextCursor: string | null }>(`/api/admin/owner-transactions?${params}`);
        setData((current) => current ? { ...current, ownerTransactions: [...current.ownerTransactions, ...response.ownerTransactions] } : current);
        setNextCursors((current) => ({ ...current, ownerTransactions: response.nextCursor }));
      } else {
        const response = await fetchJson<{
          paymentIntents: PaymentIntentRecord[];
          incomingCollections: IncomingCollectionRecord[];
          nextCursors: { paymentIntents: string | null; incomingCollections: string | null };
        }>(`/api/admin/payment-records?${params}`);
        if (collection === 'paymentIntents') {
          setData((current) => current ? { ...current, paymentIntents: [...current.paymentIntents, ...response.paymentIntents] } : current);
        } else {
          setData((current) => current ? { ...current, incomingCollections: [...current.incomingCollections, ...response.incomingCollections] } : current);
        }
        setNextCursors((current) => ({ ...current, [collection]: response.nextCursors[collection] }));
      }
      setError(null);
    } catch (err) {
      setError(err instanceof Error ? err.message : `Failed to load more ${collection}`);
    } finally {
      setLoadingMore((current) => ({ ...current, [collection]: false }));
    }
  }, [loadingMore, nextCursors]);
  useAdminLiveRefresh(load, ['financials']);
  useEffect(() => { void load(); }, [load]);

  const margin = data && data.revenue > 0
    ? `${Math.round((data.net / data.revenue) * 100)}%`
    : '--';

  return (
    <ShellLayout>
      <div className="space-y-6">
        <div>
          <h1 className="text-2xl font-semibold tracking-tight text-base-900">Revenue & costs</h1>
          <p className="text-sm text-base-500">Cross-tenant financial summary with customer, staff, and payment identifiers withheld. Operational ledgers are paginated newest-first; credit exposure is aggregated across all shops.</p>
        </div>
        {error && <div className="rounded-md border border-red-200 bg-red-50 p-4 text-sm text-red-800">{error}</div>}
        {loading && <p role="status" className="text-sm text-base-500">Loading financial records…</p>}
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-5">
          <MetricCard label="Active subscription value" value={data ? fmt(data.revenue) : '--'} caption="Configured active plans" />
          <MetricCard label="Platform expenses" value={data ? fmt(data.expenses) : '--'} caption={`${data?.expenseItems.length ?? 0} loaded records`} />
          <MetricCard label="Shop expenses reported" value={data ? fmt(data.shopExpenses) : '--'} caption={`${data?.shopExpenseItems.length ?? 0} loaded records`} />
          <MetricCard label="Net subscription value" value={data ? fmt(data.net) : '--'} caption="Configured value less loaded platform expenses" />
          <MetricCard label="Margin" value={margin} caption="Net / configured active subscription value" />
        </div>
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
          <MetricCard label="Active shops" value={data ? data.activeCustomers : '--'} caption="Shops on an active subscription" />
          <MetricCard label="Average active subscription" value={data?.averageSubscription == null ? '--' : fmt(data.averageSubscription)} caption="Average of configured active plans" />
        </div>
        <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
          <BarChart title="Active subscription value by shop" data={data?.revenueByTenant ?? []} color="bg-accent-600" />
          <BarChart title="Loaded platform expenses by category" data={data?.expensesByCategory ?? []} color="bg-red-500" />
        </div>
        <div className="card p-5">
          <h2 className="text-sm font-semibold text-base-900 mb-4">Platform expense ledger</h2>
          <DataTable
            caption="Platform expense ledger"
            columns={[
              { key: 'date', label: 'Date', sortable: true },
              { key: 'category', label: 'Category' },
              { key: 'description', label: 'Description' },
              { key: 'amount', label: 'Amount', sortable: true, align: 'right' },
            ]}
            data={data?.expenseItems ?? []}
            rowKey={(expense) => expense.id}
            renderCell={(expense, key) => {
              if (key === 'date') return <span>{expense.date ? new Date(expense.date).toLocaleDateString() : '—'}</span>;
              if (key === 'category') return <span className="badge badge-medium">{expense.category}</span>;
              if (key === 'description') return <span>{expense.description}</span>;
              if (key === 'amount') return <span>{fmt(expense.amount)}</span>;
              return null;
            }}
            emptyMessage={loading ? 'Loading expenses…' : 'No platform expenses'}
          />
        </div>
        <div className="card p-5">
          <h2 className="text-sm font-semibold text-base-900 mb-4">Shop expense records</h2>
          <DataTable
            caption="Shop expense records"
            columns={[
              { key: 'date', label: 'Date', sortable: true },
              { key: 'tenantName', label: 'Shop', sortable: true },
              { key: 'category', label: 'Category' },
              { key: 'description', label: 'Description' },
              { key: 'amount', label: 'Amount', sortable: true, align: 'right' },
            ]}
            data={data?.shopExpenseItems ?? []}
            rowKey={(expense) => expense.id}
            renderCell={(expense, key) => {
              if (key === 'date') return <span>{expense.date ? new Date(expense.date).toLocaleDateString() : '—'}</span>;
              if (key === 'tenantName') return <span>{expense.tenantName}</span>;
              if (key === 'category') return <span className="badge badge-medium">{expense.category}</span>;
              if (key === 'description') return <span>{expense.description}</span>;
              if (key === 'amount') return <span>{fmt(expense.amount)}</span>;
              return null;
            }}
            emptyMessage={loading ? 'Loading shop expenses…' : 'No shop expense records'}
            hasMore={Boolean(nextCursors.expenses)}
            loadingMore={loadingMore.expenses}
            onLoadMore={() => void loadMore('expenses')}
            loadMoreLabel="Load more expense records"
          />
        </div>
        <div className="card p-5">
          <h2 className="text-sm font-semibold text-base-900 mb-2">Cost pool accounting</h2>
          <p className="mb-4 text-xs text-base-500">Pool labels and personal details are omitted; shop IDs and operational balances remain available.</p>
          <DataTable
            caption="Cost pool accounting"
            columns={[
              { key: 'tenantId', label: 'Shop ID', sortable: true },
              { key: 'id', label: 'Pool ID' },
              { key: 'poolType', label: 'Type', sortable: true },
              { key: 'status', label: 'Status', sortable: true },
              { key: 'investedMinor', label: 'Invested', sortable: true, align: 'right' },
              { key: 'recoveredMinor', label: 'Recovered', sortable: true, align: 'right' },
              { key: 'profitMinor', label: 'Profit', sortable: true, align: 'right' },
              { key: 'writtenOffMinor', label: 'Written off', sortable: true, align: 'right' },
              { key: 'remainingQuantityMicrounits', label: 'Remaining (microunits)', sortable: true, align: 'right' },
            ]}
            data={data?.costPools ?? []}
            rowKey={(pool) => pool.id}
            renderCell={(pool, key) => {
              if (key === 'tenantId') return <span className="font-mono">{pool.tenantId}</span>;
              if (key === 'id') return <span className="font-mono">{pool.id}</span>;
              if (key === 'poolType') return <span>{pool.poolType}</span>;
              if (key === 'status') return <span className="badge badge-medium">{pool.status}</span>;
              if (key === 'investedMinor') return <span>{fmt(pool.investedMinor)}</span>;
              if (key === 'recoveredMinor') return <span>{fmt(pool.recoveredMinor)}</span>;
              if (key === 'profitMinor') return <span>{fmt(pool.profitMinor)}</span>;
              if (key === 'writtenOffMinor') return <span>{fmt(pool.writtenOffMinor)}</span>;
              if (key === 'remainingQuantityMicrounits') return <span>{pool.remainingQuantityMicrounits?.toLocaleString() ?? '—'}</span>;
              return null;
            }}
            emptyMessage={loading ? 'Loading cost pools…' : 'No cost pool records'}
            hasMore={Boolean(nextCursors.costPools)}
            loadingMore={loadingMore.costPools}
            onLoadMore={() => void loadMore('costPools')}
            loadMoreLabel="Load more cost pools"
          />
        </div>
        <div className="card p-5">
          <h2 className="text-sm font-semibold text-base-900 mb-2">Owner transactions</h2>
          <p className="mb-4 text-xs text-base-500">Transaction type, amount, shop and shift are shown; staff identities and free-form notes are withheld.</p>
          <DataTable
            caption="Owner transactions"
            columns={[
              { key: 'createdAt', label: 'Date', sortable: true },
              { key: 'tenantId', label: 'Shop ID', sortable: true },
              { key: 'transactionType', label: 'Transaction', sortable: true },
              { key: 'amountMinor', label: 'Amount', sortable: true, align: 'right' },
              { key: 'shiftId', label: 'Shift ID', sortable: true },
            ]}
            data={data?.ownerTransactions ?? []}
            rowKey={(transaction) => transaction.id}
            renderCell={(transaction, key) => {
              if (key === 'createdAt') return <span>{new Date(transaction.createdAt).toLocaleDateString()}</span>;
              if (key === 'tenantId') return <span className="font-mono">{transaction.tenantId}</span>;
              if (key === 'transactionType') return <span className="badge badge-medium">{transaction.transactionType}</span>;
              if (key === 'amountMinor') return <span>{fmt(transaction.amountMinor)}</span>;
              if (key === 'shiftId') return <span>{transaction.shiftId ?? '—'}</span>;
              return null;
            }}
            emptyMessage={loading ? 'Loading owner transactions…' : 'No owner transactions'}
            hasMore={Boolean(nextCursors.ownerTransactions)}
            loadingMore={loadingMore.ownerTransactions}
            onLoadMore={() => void loadMore('ownerTransactions')}
            loadMoreLabel="Load more owner transactions"
          />
        </div>
        <div className="card p-5">
          <h2 className="text-sm font-semibold text-base-900 mb-2">M-Pesa payment attempts</h2>
          <p className="mb-4 text-xs text-base-500">Payer contact details, staff identity, and provider references are withheld.</p>
          <DataTable
            caption="M-Pesa payment attempts"
            columns={[
              { key: 'createdAt', label: 'Date', sortable: true },
              { key: 'tenantId', label: 'Shop ID', sortable: true },
              { key: 'paymentMode', label: 'Mode', sortable: true },
              { key: 'status', label: 'Status', sortable: true },
              { key: 'amountMinor', label: 'Amount', sortable: true, align: 'right' },
            ]}
            data={data?.paymentIntents ?? []}
            rowKey={(payment) => payment.id}
            renderCell={(payment, key) => {
              if (key === 'createdAt') return <span>{new Date(payment.createdAt).toLocaleString()}</span>;
              if (key === 'tenantId') return <span className="font-mono">{payment.tenantId}</span>;
              if (key === 'paymentMode') return <span>{payment.paymentMode}</span>;
              if (key === 'status') return <span className="badge badge-medium">{payment.status}</span>;
              if (key === 'amountMinor') return <span>{fmt(payment.amountMinor)}</span>;
              return null;
            }}
            emptyMessage={loading ? 'Loading payment attempts…' : 'No M-Pesa payment attempts'}
            hasMore={Boolean(nextCursors.paymentIntents)}
            loadingMore={loadingMore.paymentIntents}
            onLoadMore={() => void loadMore('paymentIntents')}
            loadMoreLabel="Load more payment attempts"
          />
        </div>
        <div className="card p-5">
          <h2 className="text-sm font-semibold text-base-900 mb-2">Incoming M-Pesa collections</h2>
          <p className="mb-4 text-xs text-base-500">Amount, processing status, timestamp, and shop ID are shown. Payer labels and transaction references are withheld.</p>
          <DataTable
            caption="Incoming M-Pesa collections"
            columns={[
              { key: 'receivedAt', label: 'Received', sortable: true },
              { key: 'tenantId', label: 'Shop ID', sortable: true },
              { key: 'status', label: 'Status', sortable: true },
              { key: 'amountMinor', label: 'Amount', sortable: true, align: 'right' },
            ]}
            data={data?.incomingCollections ?? []}
            rowKey={(incoming) => incoming.id}
            renderCell={(incoming, key) => {
              if (key === 'receivedAt') return <span>{new Date(incoming.receivedAt).toLocaleString()}</span>;
              if (key === 'tenantId') return <span className="font-mono">{incoming.tenantId}</span>;
              if (key === 'status') return <span className="badge badge-medium">{incoming.status}</span>;
              if (key === 'amountMinor') return <span>{fmt(incoming.amountMinor)}</span>;
              return null;
            }}
            emptyMessage={loading ? 'Loading incoming collections…' : 'No incoming M-Pesa collections'}
            hasMore={Boolean(nextCursors.incomingCollections)}
            loadingMore={loadingMore.incomingCollections}
            onLoadMore={() => void loadMore('incomingCollections')}
            loadMoreLabel="Load more collections"
          />
        </div>
        <div className="card p-5">
          <h2 className="text-sm font-semibold text-base-900 mb-2">Shop credit exposure</h2>
          <p className="mb-4 text-xs text-base-500">Balances and account counts are aggregated by shop; customer names, contacts, and ledger notes are not exposed.</p>
          <DataTable
            caption="Shop credit exposure"
            columns={[
              { key: 'tenantId', label: 'Shop ID', sortable: true },
              { key: 'customerAccounts', label: 'Customer accounts', sortable: true, align: 'right' },
              { key: 'netCreditBalanceMinor', label: 'Net credit balance', sortable: true, align: 'right' },
            ]}
            data={data?.creditExposure ?? []}
            rowKey={(shop) => shop.tenantId}
            renderCell={(shop, key) => {
              if (key === 'tenantId') return <span className="font-mono">{shop.tenantId}</span>;
              if (key === 'customerAccounts') return <span>{shop.customerAccounts.toLocaleString()}</span>;
              if (key === 'netCreditBalanceMinor') return <span>{fmt(shop.netCreditBalanceMinor)}</span>;
              return null;
            }}
            emptyMessage={loading ? 'Loading credit balances…' : 'No credit accounts'}
          />
        </div>
      </div>
    </ShellLayout>
  );
}
