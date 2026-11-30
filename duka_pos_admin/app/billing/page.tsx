'use client';

import { FormEvent, useCallback, useEffect, useMemo, useState } from 'react';
import { fetchJson } from '@/lib/api';
import { ShellLayout, useAdminAccess } from '@/components/layout';
import { EmptyState } from '@/components/empty-state';
import { DataTable } from '@/components/data-table';
import { useAdminLiveRefresh } from '@/components/websocket-provider';

type Subscription = { tenantId: string; status: string; priceMinor: number | null; discountPercent: number; currency: string; billingInterval: string; currentPeriodEnd: string | null; tenant?: { id: string; shopName: string; ownerProfileLinked: boolean } };
type BillingTenant = { id: string; shopName: string; createdAt: string };
type Voucher = { id: string; codePrefix: string; tenantId: string | null; voucherType: 'access' | 'discount'; durationMonths: number; discountPercent: number; expiresAt: string | null; redeemedAt: string | null; revokedAt: string | null; pausedAt: string | null; deletedAt: string | null; autoIssued: boolean };
type Payment = { id: string; tenantId: string; amountMinor: number; durationMonths: number; status: string; providerStatus: string | null; createdAt: string; tenant?: { shopName: string; subscription?: { currency: string } | null } };
type ChannelRegistration = { tenantId: string | null; channelType: string; status: string; channelId: number | null; createdAt: string; updatedAt: string };
type PlatformPaymentMethod = { id: string; label: string; channelType: string; channelId: number; shortCode: string; accountNumber: string | null };
type BillingProviderResponse = { provider: PlatformPaymentMethod | null; paymentMethods: PlatformPaymentMethod[]; selectedPaymentMethodId: string | null };

function getVoucherStatus(voucher: Voucher): string {
  if (voucher.deletedAt) return 'Deleted';
  if (voucher.revokedAt) return 'Revoked';
  if (voucher.pausedAt) return 'Paused';
  if (voucher.redeemedAt) return 'Redeemed';
  return 'Ready to claim';
}

function getBillingStatusClass(status: string): string {
  const normalized = status.toLowerCase();
  if (['active', 'ready to claim', 'redeemed', 'paid', 'succeeded', 'success', 'settled', 'accepted', 'completed'].includes(normalized)) return 'badge-none';
  if (['paused', 'pending', 'processing'].includes(normalized)) return 'badge-medium';
  if (['deleted', 'revoked', 'cancelled', 'failed', 'declined', 'expired', 'rejected'].includes(normalized)) return 'badge-high';
  return 'badge-low';
}

function getErrorMessage(error: unknown): string {
  return error instanceof Error ? error.message : 'The request could not be completed.';
}

function filterTenantOptions(tenants: BillingTenant[], search: string, selectedId: string): BillingTenant[] {
  const query = search.trim().toLocaleLowerCase();
  const matches = query
    ? tenants.filter((tenant) => `${tenant.shopName} ${tenant.id}`.toLocaleLowerCase().includes(query))
    : tenants;
  const matchingIds = new Set(matches.map((tenant) => tenant.id));
  if (selectedId) matchingIds.add(selectedId);
  return tenants.filter((tenant) => matchingIds.has(tenant.id));
}

function tenantOptionLabel(tenant: BillingTenant): string {
  return `${tenant.shopName} · ${new Date(tenant.createdAt).toLocaleDateString()}`;
}

export default function BillingPage() {
  const { access, can } = useAdminAccess();
  const canManageBilling = can('billing:manage');
  const canReadProvider = can('configuration:read');
  const canManageProvider = access?.role === 'super_admin';
  const [subscriptions, setSubscriptions] = useState<Subscription[]>([]);
  const [vouchers, setVouchers] = useState<Voucher[]>([]);
  const [payments, setPayments] = useState<Payment[]>([]);
  const [channelRegistrations, setChannelRegistrations] = useState<ChannelRegistration[]>([]);
  const [nextPaymentCursor, setNextPaymentCursor] = useState<string | null>(null);
  const [nextChannelOffset, setNextChannelOffset] = useState<number | null>(null);
  const [loadingMorePayments, setLoadingMorePayments] = useState(false);
  const [loadingMoreRegistrations, setLoadingMoreRegistrations] = useState(false);
  const [tenants, setTenants] = useState<BillingTenant[]>([]);
  const [subscriptionTenantSearch, setSubscriptionTenantSearch] = useState('');
  const [voucherTenantSearch, setVoucherTenantSearch] = useState('');
  const [tenantId, setTenantId] = useState('');
  const [price, setPrice] = useState('');
  const [billingInterval, setBillingInterval] = useState('monthly');
  const [discountPercent, setDiscountPercent] = useState('0');
  const [end, setEnd] = useState('');
  const [voucherTarget, setVoucherTarget] = useState('');
  const [voucherEmail, setVoucherEmail] = useState('');
  const [voucherType, setVoucherType] = useState<'access' | 'discount'>('access');
  const [voucherDiscountPercent, setVoucherDiscountPercent] = useState('10');
  const [duration, setDuration] = useState('1');
  const [newCode, setNewCode] = useState<string | null>(null);
  const [message, setMessage] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [paymentMethods, setPaymentMethods] = useState<PlatformPaymentMethod[]>([]);
  const [activePaymentMethodId, setActivePaymentMethodId] = useState('');
  const [selectedPaymentMethodId, setSelectedPaymentMethodId] = useState('');
  const [paymentMethodLabel, setPaymentMethodLabel] = useState('');
  const [channelType, setChannelType] = useState('till');
  const [shortCode, setShortCode] = useState('');
  const [accountNumber, setAccountNumber] = useState('');

  const load = useCallback(async () => {
    const providerRequest = canReadProvider
      ? fetchJson<BillingProviderResponse>('/api/admin/billing/provider')
      : Promise.resolve(null);
    const channelRegistrationsRequest = canReadProvider
      ? fetchJson<{ registrations: ChannelRegistration[]; nextOffset: number | null }>('/api/admin/billing/channel-registrations?limit=100&offset=0')
      : Promise.resolve({ registrations: [] as ChannelRegistration[], nextOffset: null });
    const [s, v, t, pay, provider, registrationResult] = await Promise.all([
      fetchJson<{ subscriptions: Subscription[] }>('/api/admin/billing/subscriptions'),
      fetchJson<{ vouchers: Voucher[] }>('/api/admin/billing/vouchers'),
      fetchJson<{ tenants: BillingTenant[] }>('/api/admin/billing/shop-options'),
      fetchJson<{ payments: Payment[]; nextCursor: string | null }>('/api/admin/billing/payments?limit=50'),
      providerRequest,
      channelRegistrationsRequest,
    ]);
    setSubscriptions(s.subscriptions); setVouchers(v.vouchers);
    setPayments(pay.payments);
    setNextPaymentCursor(pay.nextCursor);
    setTenants(t.tenants);
    setChannelRegistrations(registrationResult.registrations);
    setNextChannelOffset(registrationResult.nextOffset);
    if (provider) {
      const selectedId = provider.selectedPaymentMethodId ?? '';
      setPaymentMethods(provider.paymentMethods);
      setActivePaymentMethodId(selectedId);
      setSelectedPaymentMethodId(selectedId);
    }
  }, [canReadProvider]);
  const subscriptionTenantOptions = useMemo(
    () => filterTenantOptions(tenants, subscriptionTenantSearch, tenantId),
    [tenants, subscriptionTenantSearch, tenantId],
  );
  const voucherTenantOptions = useMemo(
    () => filterTenantOptions(tenants, voucherTenantSearch, voucherTarget),
    [tenants, voucherTenantSearch, voucherTarget],
  );
  const loadMorePayments = useCallback(async () => {
    if (!nextPaymentCursor || loadingMorePayments) return;
    setLoadingMorePayments(true);
    try {
      const params = new URLSearchParams({ limit: '50', cursor: nextPaymentCursor });
      const response = await fetchJson<{ payments: Payment[]; nextCursor: string | null }>(`/api/admin/billing/payments?${params}`);
      setPayments((current) => [...current, ...response.payments]);
      setNextPaymentCursor(response.nextCursor);
      setError(null);
    } catch (cause) {
      setError(getErrorMessage(cause));
    } finally {
      setLoadingMorePayments(false);
    }
  }, [loadingMorePayments, nextPaymentCursor]);
  const loadMoreRegistrations = useCallback(async () => {
    if (nextChannelOffset == null || loadingMoreRegistrations) return;
    setLoadingMoreRegistrations(true);
    try {
      const params = new URLSearchParams({ limit: '100', offset: String(nextChannelOffset) });
      const response = await fetchJson<{ registrations: ChannelRegistration[]; nextOffset: number | null }>(`/api/admin/billing/channel-registrations?${params}`);
      setChannelRegistrations((current) => [...current, ...response.registrations]);
      setNextChannelOffset(response.nextOffset);
      setError(null);
    } catch (cause) {
      setError(getErrorMessage(cause));
    } finally {
      setLoadingMoreRegistrations(false);
    }
  }, [loadingMoreRegistrations, nextChannelOffset]);
  useAdminLiveRefresh(load, ['billing', 'financials']);
  useEffect(() => {
    if (!access) return;
    void load().catch(cause => setError(getErrorMessage(cause)));
  }, [access, load]);

  async function saveSubscription(event: FormEvent) {
    event.preventDefault(); setMessage(null); setError(null);
    try {
      await fetchJson(`/api/admin/billing/subscriptions/${encodeURIComponent(tenantId)}`, { method: 'PATCH', body: JSON.stringify({ status: 'active', priceMinor: Math.round(Number(price) * 100), discountPercent: Number(discountPercent), currency: 'KES', billingInterval, currentPeriodEnd: end ? new Date(end).toISOString() : null }) });
      setMessage('Subscription terms saved.');
      await load();
    } catch (cause) {
      setError(getErrorMessage(cause));
    }
  }
  async function createVoucher(event: FormEvent) {
    event.preventDefault(); setMessage(null); setError(null); setNewCode(null);
    try {
      const response = await fetchJson<{ voucher: { code: string } }>('/api/admin/billing/vouchers', { method: 'POST', body: JSON.stringify({ tenantId: voucherTarget || undefined, email: voucherEmail || undefined, voucherType, durationMonths: Number(duration), discountPercent: voucherType === 'discount' ? Number(voucherDiscountPercent) : 0 }) });
      setNewCode(response.voucher.code);
      setMessage(`${voucherType === 'discount' ? 'Discount voucher' : 'Access voucher'} emailed. Copy the code as a backup; it is shown only once.`);
      await load();
    } catch (cause) {
      setError(getErrorMessage(cause));
    }
  }
  async function addPaymentMethod(event: FormEvent) {
    event.preventDefault(); setMessage(null); setError(null);
    try {
      const response = await fetchJson<BillingProviderResponse>('/api/admin/billing/provider', {
        method: 'POST',
        body: JSON.stringify({
          channelType,
          shortCode,
          accountNumber: accountNumber || undefined,
          label: paymentMethodLabel.trim() || undefined,
        }),
      });
      setPaymentMethods(response.paymentMethods);
      const selectedId = response.selectedPaymentMethodId ?? '';
      setActivePaymentMethodId(selectedId);
      setSelectedPaymentMethodId(selectedId);
      setPaymentMethodLabel('');
      setShortCode('');
      setAccountNumber('');
      setMessage('Payment method added.');
    } catch (cause) {
      setError(getErrorMessage(cause));
    }
  }
  async function selectPaymentMethod(event: FormEvent) {
    event.preventDefault(); setMessage(null); setError(null);
    if (!selectedPaymentMethodId) return;
    try {
      const response = await fetchJson<BillingProviderResponse>('/api/admin/billing/provider', {
        method: 'PATCH',
        body: JSON.stringify({ paymentMethodId: selectedPaymentMethodId }),
      });
      setPaymentMethods(response.paymentMethods);
      const selectedId = response.selectedPaymentMethodId ?? '';
      setActivePaymentMethodId(selectedId);
      setSelectedPaymentMethodId(selectedId);
      setMessage('Active subscription payment method updated.');
    } catch (cause) {
      setError(getErrorMessage(cause));
    }
  }
  async function voucherAction(id: string, action: 'pause' | 'resume' | 'revoke' | 'delete') {
    if ((action === 'revoke' || action === 'delete') && !window.confirm(`Are you sure you want to ${action} this voucher?`)) return;
    setMessage(null);
    setError(null);
    try {
      await fetchJson(`/api/admin/billing/vouchers/${id}/${action}`, { method: 'POST' });
      setMessage(`Voucher ${action === 'resume' ? 'resumed' : `${action}d`}.`);
      await load();
    } catch (cause) {
      setError(getErrorMessage(cause));
    }
  }

  return (
    <ShellLayout>
      <div className="space-y-6">
        <header className="space-y-1">
          <p className="text-sm font-semibold text-accent-800">Finance &amp; access</p>
          <h1 className="text-2xl font-semibold tracking-tight text-base-900">Billing &amp; access</h1>
          <p className="max-w-3xl text-base text-base-600">Set shop prices and discounts, activate tenants, and issue access or price-discount vouchers for 1, 3, 6, or 12-month plans.</p>
        </header>
        {message && <div role="status" aria-live="polite" className="rounded-xl border border-accent-200 bg-accent-50 px-4 py-3 text-sm text-accent-800">{message}{newCode && <code className="ml-2 rounded bg-white px-2 py-1 font-semibold">{newCode}</code>}</div>}
        {error && <div className="rounded-xl border border-red-200 bg-red-50 px-4 py-3 text-sm text-red-800" role="alert">{error}</div>}
        <div className="grid gap-4 xl:grid-cols-2">
          {canManageBilling && <>
            <form onSubmit={saveSubscription} className="card space-y-4 p-4 sm:p-5">
              <div>
                <h2 className="font-semibold">Shop subscription</h2>
                <p className="mt-1 text-sm text-base-600">Choose a verified shop to set its price and access period.</p>
              </div>
              <div>
                <search className="mb-3 block space-y-1">
                  <label className="label" htmlFor="subscription-tenant-search">Find a shop by name or ID</label>
                  <input
                    id="subscription-tenant-search"
                    name="subscriptionTenantSearch"
                    type="search"
                    className="input min-h-11"
                    value={subscriptionTenantSearch}
                    onChange={(event) => setSubscriptionTenantSearch(event.target.value)}
                    autoComplete="off"
                    autoCapitalize="none"
                    spellCheck={false}
                    aria-describedby="subscription-tenant-search-help"
                  />
                  <p id="subscription-tenant-search-help" className="text-xs text-base-500">
                    Tenant options are ordered newest first.
                  </p>
                </search>
                <label className="label" htmlFor="subscription-tenant">Shop</label>
                <select id="subscription-tenant" name="tenantId" className="input" required value={tenantId} onChange={e => {
                  const selectedTenantId = e.target.value;
                  const existing = subscriptions.find(subscription => subscription.tenantId === selectedTenantId);
                  setTenantId(selectedTenantId);
                  setPrice(existing?.priceMinor == null ? '' : (existing.priceMinor / 100).toFixed(2));
                  setBillingInterval(existing?.billingInterval ?? 'monthly');
                  setDiscountPercent(String(existing?.discountPercent ?? 0));
                  setEnd(existing?.currentPeriodEnd?.slice(0, 10) ?? '');
                }}>
                  <option value="">Select verified tenant…</option>
                  {subscriptionTenantOptions.map((tenant) => <option key={tenant.id} value={tenant.id}>{tenantOptionLabel(tenant)}</option>)}
                  {subscriptionTenantOptions.length === 0 && <option value="" disabled>No matching shops</option>}
                </select>
              </div>
              <label className="block space-y-1 text-sm">
                <span>Price per billing period (KES)</span>
                <input className="input" name="price" required type="number" min="0" step="0.01" value={price} onChange={e => setPrice(e.target.value)} />
              </label>
              <label className="block space-y-1 text-sm">
                <span>Billing period</span>
                <select className="input" name="billingInterval" value={billingInterval} onChange={e => setBillingInterval(e.target.value)}>
                  <option value="monthly">Monthly</option><option value="quarterly">Quarterly (3 months)</option><option value="semiannual">Semiannual (6 months)</option><option value="annual">Annual (12 months)</option>
                </select>
              </label>
              <label className="block space-y-1 text-sm">
                <span>Discount on the set price (%)</span>
                <input className="input" name="discountPercent" required type="number" min="0" max="99" step="1" value={discountPercent} onChange={e => setDiscountPercent(e.target.value)} />
              </label>
              <label className="block space-y-1 text-sm">
                <span>Current period end (optional)</span>
                <input className="input" name="currentPeriodEnd" type="date" value={end} onChange={e => setEnd(e.target.value)} />
              </label>
              <button className="button-primary w-full sm:w-auto" type="submit">Activate / update terms</button>
            </form>
            <form onSubmit={createVoucher} className="card space-y-4 p-4 sm:p-5">
              <div>
                <h2 className="font-semibold">Generate voucher</h2>
                <p className="mt-1 text-sm text-base-600">Issue a one-time claim code for access or a checkout discount.</p>
              </div>
              <div className="space-y-1 text-sm">
                <label className="label" htmlFor="voucher-tenant">Shop (optional if you enter an email)</label>
                <search className="block space-y-1">
                  <label className="label" htmlFor="voucher-tenant-search">Find a shop by name or ID</label>
                  <input
                    id="voucher-tenant-search"
                    name="voucherTenantSearch"
                    type="search"
                    className="input min-h-11"
                    value={voucherTenantSearch}
                    onChange={(event) => setVoucherTenantSearch(event.target.value)}
                    autoComplete="off"
                    autoCapitalize="none"
                    spellCheck={false}
                    aria-describedby="voucher-tenant-search-help"
                  />
                  <p id="voucher-tenant-search-help" className="text-xs text-base-500">
                    Tenant options are ordered newest first.
                  </p>
                </search>
                <select id="voucher-tenant" className="input" name="voucherTenantId" value={voucherTarget} onChange={e => setVoucherTarget(e.target.value)}>
                  <option value="">Choose a shop</option>
                  {voucherTenantOptions.map((tenant) => <option key={tenant.id} value={tenant.id}>{tenantOptionLabel(tenant)}</option>)}
                  {voucherTenantOptions.length === 0 && <option value="" disabled>No matching shops</option>}
                </select>
              </div>
              <label className="block space-y-1 text-sm">
                <span>Recipient email {voucherTarget ? '(optional)' : ''}</span>
                <input className="input" name="voucherEmail" type="email" autoComplete="email" value={voucherEmail} onChange={e => setVoucherEmail(e.target.value)} required={!voucherTarget} />
                <span className="block text-xs text-base-500">If left blank for a selected shop, the code is emailed to its owner.</span>
              </label>
              <label className="block space-y-1 text-sm">
                <span>Voucher type</span>
                <select className="input" name="voucherType" value={voucherType} onChange={e => setVoucherType(e.target.value === 'discount' ? 'discount' : 'access')}>
                  <option value="access">Access voucher</option><option value="discount">Discount voucher</option>
                </select>
              </label>
              {voucherType === 'discount' && <label className="block space-y-1 text-sm">
                <span>Discount off the set price (%)</span>
                <input className="input" name="voucherDiscountPercent" required type="number" min="1" max="99" step="1" value={voucherDiscountPercent} onChange={e => setVoucherDiscountPercent(e.target.value)} />
              </label>}
              <label className="block space-y-1 text-sm">
                <span>Plan duration</span>
                <select className="input" name="durationMonths" value={duration} onChange={e => setDuration(e.target.value)}>
                  <option value="1">1 month</option><option value="3">3 months</option><option value="6">6 months</option><option value="12">12 months</option>
                </select>
              </label>
              <button className="button-primary w-full sm:w-auto" type="submit">Generate and email voucher</button>
              <p className="text-sm text-base-600">{voucherType === 'discount' ? 'This code applies once to the selected plan at checkout and does not grant free access. If the shop already has a negotiated discount, the larger discount is used.' : 'This code grants the selected access term when claimed. It is stored hashed and cannot be recovered later.'}</p>
            </form>
          </>}
          {!canManageBilling && <section className="card p-5 text-sm text-base-600" role="status">Your account can view billing records but cannot change subscription terms or manage vouchers.</section>}
          {canManageProvider && <section className="card space-y-5 p-4 sm:p-5">
            <div>
              <h2 className="font-semibold">Subscription payment methods</h2>
              <p className="mt-1 text-sm text-base-600">Manage platform-wide checkout destinations. Added methods stay available here; only a super admin can add one or change the active method.</p>
            </div>
            <form onSubmit={selectPaymentMethod} className="space-y-3">
              <label className="block space-y-1 text-sm" htmlFor="active-payment-method">
                <span>Active subscription payment method</span>
                <select
                  id="active-payment-method"
                  className="input"
                  value={selectedPaymentMethodId}
                  onChange={event => setSelectedPaymentMethodId(event.target.value)}
                  disabled={paymentMethods.length === 0}
                >
                  {paymentMethods.length === 0
                    ? <option value="">No payment methods configured</option>
                    : paymentMethods.map(method => <option key={method.id} value={method.id}>{method.label}</option>)}
                </select>
              </label>
              <button
                className="button-primary w-full sm:w-auto"
                type="submit"
                disabled={!selectedPaymentMethodId || selectedPaymentMethodId === activePaymentMethodId}
              >
                Use selected payment method
              </button>
            </form>
            <form onSubmit={addPaymentMethod} className="space-y-4 border-t border-base-200 pt-5">
              <h3 className="font-semibold">Add a payment method</h3>
              <label className="block space-y-1 text-sm">
                <span>Display name (optional)</span>
                <input className="input" name="paymentMethodLabel" maxLength={120} value={paymentMethodLabel} onChange={event => setPaymentMethodLabel(event.target.value)} />
              </label>
              <label className="block space-y-1 text-sm">
                <span>Destination type</span>
                <select className="input" name="channelType" value={channelType} onChange={event => setChannelType(event.target.value)}>
                  <option value="till">Till</option><option value="paybill">Paybill</option><option value="bank">Bank</option>
                </select>
              </label>
              <label className="block space-y-1 text-sm">
                <span>{channelType === 'bank' ? 'Bank short code' : 'Till / Paybill short code'}</span>
                <input className="input" name="shortCode" required value={shortCode} onChange={event => setShortCode(event.target.value)} />
              </label>
              {channelType === 'bank' && <label className="block space-y-1 text-sm">
                <span>Bank account number</span>
                <input className="input" name="accountNumber" required value={accountNumber} onChange={event => setAccountNumber(event.target.value)} />
              </label>}
              <button className="button-primary w-full sm:w-auto" type="submit">Add payment method</button>
              <p className="text-sm text-base-600">The backend registers destinations with PayHero using its server-side credentials.</p>
            </form>
          </section>}
        </div>
        {canReadProvider && <section className="card space-y-3 p-5" aria-labelledby="channel-registrations-heading">
          <div>
            <h2 id="channel-registrations-heading" className="text-sm font-semibold text-base-900">Payment channel registration status</h2>
            <p className="text-xs text-base-500">Loaded registrations. Account destinations and registration fingerprints are withheld.</p>
          </div>
          <DataTable caption="PayHero channel registrations" columns={[
            { key: 'tenantId', label: 'Shop ID', sortable: true },
            { key: 'channelType', label: 'Channel type', sortable: true },
            { key: 'channelId', label: 'Provider channel ID', sortable: true, align: 'right' },
            { key: 'status', label: 'Status', sortable: true },
            { key: 'createdAt', label: 'Created', sortable: true },
            { key: 'updatedAt', label: 'Last updated', sortable: true },
          ]} data={channelRegistrations} rowKey={(record) => `${record.tenantId ?? 'global'}:${record.channelType}:${record.channelId ?? 'pending'}:${record.createdAt}`} renderCell={(record, key) => {
            if (key === 'tenantId') return <span className="font-mono">{record.tenantId ?? 'Platform'}</span>;
            if (key === 'channelType') return <span>{record.channelType}</span>;
            if (key === 'channelId') return <span>{record.channelId ?? '—'}</span>;
            if (key === 'status') return <span className={`badge ${getBillingStatusClass(record.status)}`}>{record.status}</span>;
            if (key === 'createdAt') return <span>{new Date(record.createdAt).toLocaleString()}</span>;
            if (key === 'updatedAt') return <span>{new Date(record.updatedAt).toLocaleString()}</span>;
            return null;
          }} emptyMessage="No PayHero channel registration records" hasMore={nextChannelOffset != null} loadingMore={loadingMoreRegistrations} onLoadMore={() => void loadMoreRegistrations()} loadMoreLabel="Load older registrations" />
        </section>}
        <section className="card p-4 sm:p-5">
          <h2 className="mb-4 font-semibold">Shop access</h2>
          {subscriptions.length === 0 ? <EmptyState message="No shop access records" compact /> : <ul className="space-y-2">
            {subscriptions.map(s => <li key={s.tenantId} className="grid gap-2 rounded-xl border border-base-200 p-4 text-sm lg:grid-cols-[minmax(0,1fr)_auto] lg:items-center">
              <div className="min-w-0">
                <p className="font-semibold text-base-900">{s.tenant?.shopName ?? s.tenantId}</p>
                <p className="mt-1 text-base-600">{s.tenant?.ownerProfileLinked ? 'Owner profile linked' : 'Owner not linked'} · contact details hidden</p>
              </div>
              <div className="flex flex-wrap items-center gap-2 text-sm">
                <span className={`badge ${getBillingStatusClass(s.status)}`}>{s.status}</span>
                <span>{s.priceMinor == null ? 'Price not set' : `${s.currency} ${(s.priceMinor / 100).toFixed(2)} / ${s.billingInterval} · ${s.discountPercent ?? 0}% discount`}</span>
                {s.currentPeriodEnd && <span className="text-base-600">Ends {new Date(s.currentPeriodEnd).toLocaleDateString()}</span>}
              </div>
            </li>)}
          </ul>}
        </section>
        <section className="card p-4 sm:p-5">
          <h2 className="mb-4 font-semibold">Vouchers</h2>
          {vouchers.length === 0 ? <EmptyState message="No vouchers have been generated" compact /> : <div className="space-y-2">
            {vouchers.map(v => <details key={v.id} className="group rounded-xl border border-base-200 p-4 text-sm">
              <summary className="flex min-h-11 cursor-pointer list-none flex-wrap items-center justify-between gap-3">
                <span className="flex min-w-0 flex-wrap items-center gap-2"><code>{v.codePrefix}…</code>{v.autoIssued && <span className="rounded bg-accent-50 px-1.5 py-0.5 text-accent-700">Legacy auto-issued</span>}</span>
                <span className="ml-auto flex items-center gap-3"><span className={`badge ${getBillingStatusClass(getVoucherStatus(v))}`}>{getVoucherStatus(v)}</span><svg className="h-4 w-4 text-base-500 transition-transform group-open:rotate-180" aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2"><path d="m6 9 6 6 6-6" /></svg></span>
              </summary>
              <div className="mt-3 grid gap-2 border-t border-base-200 pt-3 text-base-600 sm:grid-cols-2">
                <span>Recipient details hidden</span><span>Shop: {v.tenantId ?? 'Assigned on redemption'}</span>
                <span>Type: {v.voucherType === 'discount' ? `${v.discountPercent}% checkout discount` : 'Access'}</span><span>Plan term: {v.durationMonths} month(s)</span>
                <span>Claim deadline: {v.expiresAt ? new Date(v.expiresAt).toLocaleDateString() : 'None'}</span>{v.redeemedAt && <span>Redeemed: {new Date(v.redeemedAt).toLocaleString()}</span>}
              </div>
              {canManageBilling && !v.deletedAt && !v.revokedAt && !v.redeemedAt && <div className="mt-3 flex flex-wrap gap-2">
                <button type="button" className="button-secondary" onClick={() => void voucherAction(v.id, v.pausedAt ? 'resume' : 'pause')}>{v.pausedAt ? 'Resume' : 'Pause'}</button>
                <button type="button" className="button-secondary" onClick={() => void voucherAction(v.id, 'revoke')}>Revoke</button>
                <button type="button" className="button-secondary text-coral-800" onClick={() => void voucherAction(v.id, 'delete')}>Delete</button>
              </div>}
            </details>)}
          </div>}
        </section>
        <section className="card p-4 sm:p-5">
          <h2 className="mb-4 font-semibold">Recent subscription payments</h2>
          {payments.length === 0 ? <EmptyState message="No checkout attempts yet" compact /> : <div className="space-y-2">
            {payments.map(p => <details key={p.id} className="group rounded-xl border border-base-200 p-4 text-sm">
              <summary className="flex min-h-11 cursor-pointer list-none flex-wrap items-center justify-between gap-2">
                <span className="min-w-0"><b>{p.tenant?.shopName ?? p.tenantId}</b> · {p.tenant?.subscription?.currency ?? 'KES'} {(p.amountMinor / 100).toFixed(2)} <span className={`badge ${getBillingStatusClass(p.status)}`}>{p.status}</span></span>
                <span className="flex items-center gap-3 text-base-600">{new Date(p.createdAt).toLocaleString()}<svg className="h-4 w-4 text-base-500 transition-transform group-open:rotate-180" aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2"><path d="m6 9 6 6 6-6" /></svg></span>
              </summary>
              <div className="mt-3 grid gap-2 border-t border-base-200 pt-3 text-base-600 sm:grid-cols-2">
                <span>Term: {p.durationMonths} month(s)</span>
                <span>Provider: {p.providerStatus ?? 'No provider update'}</span>
              </div>
            </details>)}
          </div>}
          {nextPaymentCursor && <div className="mt-4 flex justify-center">
            <button type="button" className="button-secondary min-h-11" disabled={loadingMorePayments} onClick={() => void loadMorePayments()}>
              {loadingMorePayments ? 'Loading…' : 'Load older payments'}
            </button>
          </div>}
        </section>
      </div>
    </ShellLayout>
  );
}
