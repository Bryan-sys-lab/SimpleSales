'use client';

import { SyntheticEvent, useCallback, useEffect, useRef, useState } from 'react';
import { fetchJson } from '@/lib/api';
import { Tenant } from '@/lib/types';
import { ShellLayout, useAdminAccess } from '@/components/layout';
import { DataTable } from '@/components/data-table';
import { ProfileAvatar } from '@/components/profile-avatar';
import Link from 'next/link';
import { showToast } from '@/lib/toast';
import { useAdminLiveRefresh } from '@/components/websocket-provider';

export default function TenantsPage() {
  const { access, can } = useAdminAccess();
  const canManageTenants = can('tenants:manage');
  const [status, setStatus] = useState<'active' | 'archived' | 'all'>('active');
  const [data, setData] = useState<Tenant[]>([]);
  const [loading, setLoading] = useState(true);
  const [loadingMore, setLoadingMore] = useState(false);
  const [nextCursor, setNextCursor] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [tenantToDelete, setTenantToDelete] = useState<Tenant | null>(null);
  const [deletingTenantId, setDeletingTenantId] = useState<string | null>(null);
  const [restoringTenantId, setRestoringTenantId] = useState<string | null>(null);
  const deleteDialogRef = useRef<HTMLDialogElement>(null);

  useEffect(() => {
    if (tenantToDelete && !deleteDialogRef.current?.open) {
      deleteDialogRef.current?.showModal();
    }
  }, [tenantToDelete]);

  const load = useCallback(async (cursor?: string, append = false) => {
    if (append) setLoadingMore(true);
    else setLoading(true);
    setError(null);
    try {
      const params = new URLSearchParams({ limit: '50', status, activity: '30d' });
      if (cursor) params.set('cursor', cursor);
      const res = await fetchJson<{ tenants: Tenant[]; nextCursor: string | null }>(`/api/admin/tenants?${params}`);
      const page = res.tenants.map((tenant) => ({
        ...tenant,
        activeProfiles: tenant._count?.profiles ?? 0,
        salesCount: tenant._count?.sales ?? 0,
      }));
      setData((current) => append ? [...current, ...page] : page);
      setNextCursor(res.nextCursor);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load tenants');
    } finally {
      if (append) setLoadingMore(false);
      else setLoading(false);
    }
  }, [status]);
  useAdminLiveRefresh(load, ['tenants', 'business-context']);

  useEffect(() => { void load(); }, [load]);

  const loadMore = useCallback(() => {
    if (nextCursor) void load(nextCursor, true);
  }, [load, nextCursor]);

  const act = async (id: string, setting: 'mpesaEnabled' | 'etimsEnabled', value: boolean) => {
    try {
      await fetchJson(`/api/system/tenants/${encodeURIComponent(id)}/settings`, { method: 'PATCH', body: JSON.stringify({ [setting]: value }) });
      await load();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Action failed');
    }
  };

  const deleteTenant = async (tenant: Tenant) => {
    setDeletingTenantId(tenant.id);
    setError(null);
    try {
      await fetchJson(`/api/system/tenants/${encodeURIComponent(tenant.id)}`, { method: 'DELETE' });
      showToast('success', `${tenant.shopName} was archived. Its sales and compliance history has been retained.`);
      await load();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Could not archive tenant');
    } finally {
      setDeletingTenantId(null);
    }
  };

  const restoreTenant = async (tenant: Tenant) => {
    setRestoringTenantId(tenant.id);
    setError(null);
    try {
      await fetchJson(`/api/system/tenants/${encodeURIComponent(tenant.id)}/restore`, { method: 'POST' });
      showToast('success', `${tenant.shopName} and its owner account were restored.`);
      await load();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Could not restore tenant');
    } finally {
      setRestoringTenantId(null);
    }
  };

  const handleDeleteDialogClose = (event: SyntheticEvent<HTMLDialogElement>) => {
    const dialog = event.currentTarget;
    const shouldDelete = dialog.returnValue === 'delete';
    const tenant = tenantToDelete;
    dialog.returnValue = '';
    setTenantToDelete(null);
    if (shouldDelete && tenant) void deleteTenant(tenant);
  };

  return (
    <ShellLayout>
      <div className="space-y-6">
        <div>
          <h1 className="text-2xl font-semibold tracking-tight text-base-900">Tenants</h1>
          <p className="text-sm text-base-500">Browse active and archived tenants, profile counts, all-time sales, and recent activity. Changes are audit-logged; archiving disables access and retains financial history.</p>
        </div>
        <div className="max-w-xs">
          <label className="label" htmlFor="tenant-status">Tenant status</label>
          <select
            id="tenant-status"
            className="input min-h-11"
            value={status}
            onChange={(event) => {
              setData([]);
              setNextCursor(null);
              setStatus(event.target.value as 'active' | 'archived' | 'all');
            }}
          >
            <option value="active">Active tenants</option>
            <option value="archived">Archived tenants</option>
            <option value="all">All tenants</option>
          </select>
        </div>

        {error && (
          <div className="rounded-md border border-red-200 bg-red-50 p-4 text-sm text-red-800">
            {error}
          </div>
        )}
        {access && !canManageTenants && (
          <p role="status" className="rounded-lg border border-amber-200 bg-amber-50 p-3 text-sm text-amber-950">
            You can view tenants, but your administrator account does not have <code>tenants:manage</code>. Ask a system administrator to grant it to enable settings and delete controls.
          </p>
        )}

        <DataTable
          caption="Tenant directory"
          columns={[
            { key: 'shopName', label: 'Shop name' },
            { key: 'status', label: 'Status' },
            { key: 'owner', label: 'Owner account' },
            { key: 'createdAt', label: 'Created', sortable: true },
            { key: 'activeProfiles', label: 'Active profiles', sortable: true, align: 'right' },
            { key: 'salesCount', label: 'Sales count', sortable: true, align: 'right' },
            { key: 'sales30d', label: 'Sales (30d)', sortable: true, align: 'right' },
            { key: 'lastSaleAt', label: 'Last sale (30d)' },
            { key: 'mpesaEnabled', label: 'M-Pesa' },
            { key: 'etimsEnabled', label: 'eTIMS' },
            { key: 'businessContext', label: 'Business details' },
            { key: 'actions', label: 'Controls' },
          ]}
          data={data}
          rowKey={(t) => t.id}
          hasMore={Boolean(nextCursor)}
          loadingMore={loadingMore}
          onLoadMore={loadMore}
          loadMoreLabel="Load more tenants"
          renderCell={(row, key) => {
            if (key === 'shopName') {
              return (
                <div className="flex items-center gap-3">
                  <ProfileAvatar photoUrl={row.ownerProfilePhotoUrl} label={`${row.shopName} owner`} size="small" />
                  <span className="text-base-900">
                    {row.shopName}
                    <small className="block text-base-500">Owner: {row.ownerName || 'Name unavailable'}</small>
                  </span>
                </div>
              );
            }
            if (key === 'status') return row.deletedAt
              ? <span className="badge badge-high">Archived {new Date(row.deletedAt).toLocaleDateString()}</span>
              : <span className="badge badge-none">Active</span>;
            if (key === 'owner') return row.ownerAccountLinked
              ? <span className="badge badge-none">Linked</span>
              : row.ownerAccountRestorable
                ? <span className="badge badge-medium">Account available to reconnect</span>
                : <span className="badge badge-high">No owner account</span>;
            if (key === 'createdAt') return <span>{new Date(row.createdAt).toLocaleDateString()}</span>;
            if (key === 'activeProfiles') return <span className="font-mono tabular-nums text-base-900">{row.activeProfiles ?? 0}</span>;
            if (key === 'salesCount') return <span className="font-mono tabular-nums text-base-900">{row.salesCount ?? 0}</span>;
            if (key === 'sales30d') return <span className="font-mono tabular-nums text-base-900">{row.activity30d?.salesCount ?? 0}</span>;
            if (key === 'lastSaleAt') return <span>{row.activity30d?.lastSaleAt ? new Date(row.activity30d.lastSaleAt).toLocaleDateString() : 'No sale in 30d'}</span>;
            if (key === 'mpesaEnabled') return <span className={`badge ${row.mpesaEnabled ? 'badge-none' : 'badge-high'}`}>{row.mpesaEnabled ? 'On' : 'Off'}</span>;
            if (key === 'etimsEnabled') return <span className={`badge ${row.etimsEnabled ? 'badge-none' : 'badge-high'}`}>{row.etimsEnabled ? 'On' : 'Off'}</span>;
            if (key === 'businessContext') return <Link className="button-secondary inline-flex min-h-11 items-center" href={`/tenants/${encodeURIComponent(row.id)}/business-context`} onClick={(e) => e.stopPropagation()}>View details</Link>;
            if (key === 'actions') {
              if (!access) return <span role="status" className="text-sm text-base-500">Checking access…</span>;
              if (!canManageTenants) {
                return <span className="badge badge-medium">Read only</span>;
              }
              if (row.deletedAt) {
                return row.ownerAccountRestorable ? (
                  <button
                    className="button-secondary min-h-10 text-xs"
                    aria-label={`Restore ${row.shopName} tenant and owner`}
                    disabled={restoringTenantId === row.id}
                    onClick={(e) => { e.stopPropagation(); void restoreTenant(row); }}
                  >
                    {restoringTenantId === row.id ? 'Restoring…' : 'Restore tenant'}
                  </button>
                ) : <span className="text-sm text-base-500">Cannot restore: no owner account</span>;
              }
              return (
                <div className="flex flex-wrap gap-1">
                  <button className="button-secondary min-h-10 text-xs" aria-label={`${row.mpesaEnabled ? 'Turn off' : 'Turn on'} M-Pesa for ${row.shopName}`} onClick={(e) => { e.stopPropagation(); void act(row.id, 'mpesaEnabled', !row.mpesaEnabled); }}>{row.mpesaEnabled ? 'Turn M-Pesa off' : 'Turn M-Pesa on'}</button>
                  <button className="button-secondary min-h-10 text-xs" aria-label={`${row.etimsEnabled ? 'Turn off' : 'Turn on'} eTIMS for ${row.shopName}`} onClick={(e) => { e.stopPropagation(); void act(row.id, 'etimsEnabled', !row.etimsEnabled); }}>{row.etimsEnabled ? 'Turn eTIMS off' : 'Turn eTIMS on'}</button>
                  <button
                    className="button-secondary min-h-10 text-xs text-red-700"
                    aria-label={`Delete ${row.shopName} tenant`}
                    disabled={deletingTenantId === row.id}
                    onClick={(e) => { e.stopPropagation(); setTenantToDelete(row); }}
                  >
                    {deletingTenantId === row.id ? 'Deleting…' : 'Delete tenant'}
                  </button>
                </div>
              );
            }
            const value = row[key as keyof Tenant];
            return <span className="text-base-900">{typeof value === 'object' ? '—' : value ?? '—'}</span>;
          }}
          emptyMessage={loading ? 'Loading tenants…' : `No ${status === 'all' ? '' : `${status} `}tenants`}
        />
      </div>
      <dialog
        ref={deleteDialogRef}
        className="tenant-delete-dialog w-[calc(100%-2rem)] max-w-lg rounded-2xl border border-base-200 bg-white p-0 text-base-900 shadow-2xl backdrop:bg-base-950/60"
        aria-labelledby="tenant-delete-title"
        aria-describedby="tenant-delete-description"
        onClose={handleDeleteDialogClose}
      >
        {tenantToDelete && (
          <div className="space-y-4 p-5 sm:p-6">
            <div>
              <p className="text-sm font-semibold text-red-700">Remove tenant access</p>
              <h1 id="tenant-delete-title" className="mt-1 text-xl font-semibold">Delete {tenantToDelete.shopName}?</h1>
            </div>
            <p id="tenant-delete-description" className="text-sm leading-6 text-base-600">
              This archives the shop and disables all of its user profiles. Sales, payment, tax, and audit history are retained for compliance. A login account is removed only if it has no profile in another shop.
            </p>
            <p className="rounded-lg bg-base-50 p-3 text-sm text-base-700">
              {tenantToDelete.activeProfiles ?? 0} active profiles will lose access. {tenantToDelete.salesCount ?? 0} sales records will remain in the system.
            </p>
            <form method="dialog" className="flex flex-col-reverse gap-2 sm:flex-row sm:justify-end">
              <button type="submit" value="cancel" autoFocus className="button-secondary min-h-11">Cancel</button>
              <button type="submit" value="delete" className="button-secondary min-h-11 border-red-300 text-red-700">
                Delete tenant
              </button>
            </form>
          </div>
        )}
      </dialog>
    </ShellLayout>
  );
}
