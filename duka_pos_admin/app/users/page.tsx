'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { fetchJson } from '@/lib/api';
import { ShellLayout, useAdminAccess } from '@/components/layout';
import { DataTable } from '@/components/data-table';
import { ProfileAvatar } from '@/components/profile-avatar';
import { useAdminLiveRefresh } from '@/components/websocket-provider';
import { showToast } from '@/lib/toast';

type ShopUser = {
  id: string;
  name: string;
  role: string;
  active: boolean;
  createdAt: string;
  photoUrl: string | null;
  deletedAt: string | null;
  hasLoginAccount: boolean;
  tenant: { id: string; shopName: string; createdAt: string; deletedAt: string | null };
};

type AccountProfile = {
  id: string;
  name: string;
  role: string;
  active: boolean;
  deletedAt: string | null;
  photoUrl: string | null;
  tenant: { id: string; shopName: string; deletedAt: string | null };
};

type Account = {
  id: string;
  displayName: string | null;
  emailVerifiedAt: string | null;
  createdAt: string;
  profiles: AccountProfile[];
};

type ShopDirectory = {
  tenantId: string;
  shopName: string;
  owner: ShopUser | null;
  profiles: ShopUser[];
  staffCount: number;
  activeCount: number;
  createdAt: string;
  archived: boolean;
};

export default function UsersPage() {
  const { can } = useAdminAccess();
  const canManageUsers = can('users:manage');
  const canManageTenants = can('tenants:manage');
  const [users, setUsers] = useState<ShopUser[]>([]);
  const [accounts, setAccounts] = useState<Account[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [profileLoadError, setProfileLoadError] = useState('');
  const [accountLoadError, setAccountLoadError] = useState('');
  const [selectedTenantId, setSelectedTenantId] = useState<string | null>(null);
  const [profileStatus, setProfileStatus] = useState<'active' | 'archived' | 'all'>('active');

  const load = useCallback(async () => {
    setLoading(true);
    const [profiles, accountDirectory] = await Promise.allSettled([
      fetchJson<{ users: ShopUser[] }>('/api/system/users'),
      fetchJson<{ users: Account[] }>('/api/admin/users'),
    ]);
    if (profiles.status === 'fulfilled') {
      setUsers(profiles.value.users);
      setProfileLoadError('');
    } else {
      setProfileLoadError(profiles.reason instanceof Error ? profiles.reason.message : 'Failed to load shop profiles');
    }
    if (accountDirectory.status === 'fulfilled') {
      setAccounts(accountDirectory.value.users);
      setAccountLoadError('');
    } else {
      setAccountLoadError(accountDirectory.reason instanceof Error ? accountDirectory.reason.message : 'Failed to load registered accounts');
    }
    setLoading(false);
  }, []);
  useAdminLiveRefresh(load, ['users']);

  useEffect(() => {
    void load();
  }, [load]);

  const shops = useMemo(() => {
    const profilesByTenant = new Map<string, ShopUser[]>();
    for (const profile of users) {
      const profiles = profilesByTenant.get(profile.tenant.id) ?? [];
      profiles.push(profile);
      profilesByTenant.set(profile.tenant.id, profiles);
    }

    return [...profilesByTenant.entries()].map(([tenantId, profiles]): ShopDirectory => {
      const owner = profiles.find((profile) => profile.role === 'admin' && profile.hasLoginAccount) ?? null;
      return {
        tenantId,
        shopName: profiles[0].tenant.shopName,
        owner,
        profiles,
        staffCount: profiles.length - (owner ? 1 : 0),
        activeCount: profiles.filter((profile) => !profile.deletedAt && profile.active && !profile.tenant.deletedAt).length,
        createdAt: profiles[0].tenant.createdAt,
        archived: profiles[0].tenant.deletedAt !== null,
      };
    }).sort((a, b) => a.shopName.localeCompare(b.shopName));
  }, [users]);

  const visibleShops = useMemo(() => shops.filter((shop) => {
    const hasCurrentProfiles = shop.profiles.some((profile) => !profile.deletedAt && !profile.tenant.deletedAt);
    const hasArchivedProfiles = shop.profiles.some((profile) => profile.deletedAt || profile.tenant.deletedAt);
    return profileStatus === 'all' || (profileStatus === 'active' ? hasCurrentProfiles : hasArchivedProfiles);
  }), [profileStatus, shops]);
  const selectedShop = shops.find((shop) => shop.tenantId === selectedTenantId) ?? null;

  async function remove(profile: ShopUser, shop: ShopDirectory) {
    const removesLastProfile = shop.profiles.length === 1;
    const confirmation = removesLastProfile
      ? `Delete this profile? This is the last profile for ${shop.shopName}, so the shop will be archived and all sign-in access disabled. Sales, tax, and audit history will be retained.`
      : `Delete this profile? Only this profile's access will be removed; ${shop.shopName} and its other profiles will remain.`;
    if (!window.confirm(confirmation)) return;
    try {
      const result = await fetchJson<{ tenant_archived?: boolean }>(`/api/system/users/${encodeURIComponent(profile.id)}`, { method: 'DELETE' });
      if (result.tenant_archived) {
        showToast('success', `${shop.shopName} was archived. Its sales and compliance history has been retained.`);
      }
      await load();
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : 'Could not delete user');
    }
  }

  async function update(profile: ShopUser, changes: { active?: boolean; role?: string }) {
    try {
      await fetchJson(`/api/system/users/${encodeURIComponent(profile.id)}`, {
        method: 'PATCH',
        body: JSON.stringify(changes),
      });
      await load();
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : 'Could not update user');
    }
  }

  async function restore(profile: ShopUser) {
    try {
      const endpoint = profile.tenant.deletedAt
        ? `/api/system/tenants/${encodeURIComponent(profile.tenant.id)}/restore`
        : `/api/system/users/${encodeURIComponent(profile.id)}/restore`;
      await fetchJson(endpoint, { method: 'POST' });
      showToast('success', profile.tenant.deletedAt ? `${profile.tenant.shopName} and its owner were restored.` : 'User profile restored.');
      await load();
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : 'Could not restore user');
    }
  }

  return (
    <ShellLayout>
      <div className="space-y-6">
        <header>
          <p className="text-sm font-semibold text-accent-800">Company directory</p>
          <h1 className="mt-1 text-2xl font-semibold tracking-tight">Shop users</h1>
          <p className="mt-1 text-sm text-base-600">
            Account and shop profiles are listed separately. Contact details are hidden; accounts without an active shop profile remain visible.
          </p>
        </header>
        {error && <p role="alert" className="rounded-lg border border-red-200 bg-red-50 p-3 text-sm text-red-800">{error}</p>}
        <section className="space-y-3" aria-labelledby="account-directory-heading">
          <div>
            <h2 id="account-directory-heading" className="text-lg font-semibold">Registered accounts</h2>
            <p className="text-sm text-base-600">Email addresses are not shown. Suspended and not-yet-provisioned accounts remain visible.</p>
          </div>
          {accountLoadError && <p role="alert" className="rounded-lg border border-red-200 bg-red-50 p-3 text-sm text-red-800">Could not load registered accounts: {accountLoadError}</p>}
          <DataTable
            caption="Registered account records"
            columns={[
              { key: 'account', label: 'Name / account' },
              { key: 'verification', label: 'Email verification' },
              { key: 'shops', label: 'Linked shops' },
              { key: 'profilePhotos', label: 'User profile photos' },
              { key: 'profileCount', label: 'Linked profiles', sortable: true },
              { key: 'activeProfiles', label: 'Active profiles', sortable: true },
              { key: 'createdAt', label: 'Account created', sortable: true },
            ]}
            data={accounts}
            rowKey={(account) => account.id}
            renderCell={(account, key) => {
              if (key === 'account') {
                return (
                  <span className="font-medium">
                    {account.displayName || 'Name unavailable'}
                    <small className="block text-base-500">Account …{account.id.slice(-8)}</small>
                  </span>
                );
              }
              if (key === 'verification') return account.emailVerifiedAt
                ? <span>Verified {new Date(account.emailVerifiedAt).toLocaleDateString()}</span>
                : <span className="badge badge-medium">Not verified</span>;
              if (key === 'shops') {
                const shopNames = [...new Set(account.profiles.map((profile) => profile.tenant.shopName))];
                return <span>{shopNames.length > 0 ? shopNames.join(', ') : 'No shop profiles'}</span>;
              }
              if (key === 'profilePhotos') {
                return account.profiles.length > 0
                  ? (
                    <div className="flex items-center gap-2">
                      {account.profiles.slice(0, 4).map((profile) => (
                        <ProfileAvatar
                          key={profile.id}
                          photoUrl={profile.photoUrl}
                          label={`${profile.role} profile for ${profile.tenant.shopName}`}
                          size="small"
                        />
                      ))}
                      {account.profiles.length > 4 && <span className="text-xs text-base-600">+{account.profiles.length - 4} more</span>}
                    </div>
                  )
                  : <span className="text-base-500">No profile photos</span>;
              }
              if (key === 'profileCount') return <span>{account.profiles.length}</span>;
              if (key === 'activeProfiles') {
                const activeCount = account.profiles.filter((profile) => profile.active).length;
                return activeCount > 0
                  ? <span>{activeCount} active / {account.profiles.length}</span>
                  : <span className="badge badge-high">{account.profiles.length === 0 ? 'No profile' : 'No active profiles'}</span>;
              }
              if (key === 'createdAt') return <span>{new Date(account.createdAt).toLocaleDateString()}</span>;
              return null;
            }}
            emptyMessage={loading ? 'Loading registered accounts…' : accountLoadError ? 'Registered accounts could not be loaded' : 'No registered accounts'}
          />
        </section>
        <section className="space-y-3" aria-labelledby="shop-users-heading">
          <div>
            <h2 id="shop-users-heading" className="text-lg font-semibold">Shop profiles</h2>
            <p className="text-sm text-base-600">Archived profiles and shops remain available for restoration. Every active shop must retain a linked owner account.</p>
          </div>
          <div className="max-w-xs">
            <label className="label" htmlFor="profile-status">Profile status</label>
            <select
              id="profile-status"
              className="input min-h-11"
              value={profileStatus}
              onChange={(event) => {
                setSelectedTenantId(null);
                setProfileStatus(event.target.value as 'active' | 'archived' | 'all');
              }}
            >
              <option value="active">Current profiles</option>
              <option value="archived">Archived profiles</option>
              <option value="all">All profiles</option>
            </select>
          </div>
        {profileLoadError && <p role="alert" className="rounded-lg border border-red-200 bg-red-50 p-3 text-sm text-red-800">Could not load shop profiles: {profileLoadError}</p>}
        <DataTable
          caption="Shop user records"
          columns={[
            { key: 'owner', label: 'Owner / account' },
            { key: 'shopName', label: 'Shop', sortable: true },
            { key: 'status', label: 'Status' },
            { key: 'staffCount', label: 'Staff', sortable: true },
            { key: 'activeCount', label: 'Active profiles', sortable: true },
            { key: 'createdAt', label: 'Shop created', sortable: true },
          ]}
          data={visibleShops}
          rowKey={(shop) => shop.tenantId}
          onRowClick={(shop) => setSelectedTenantId((selected) => selected === shop.tenantId ? null : shop.tenantId)}
          renderCell={(shop, key) => {
            if (key === 'owner') {
              return (
                <div className="flex items-center gap-3">
                  <ProfileAvatar photoUrl={shop.owner?.photoUrl} label={`${shop.shopName} owner`} size="small" />
                  <span className="font-medium">
                    {shop.owner ? shop.owner.name : 'Owner not linked'}
                    <small className="block text-base-500">{shop.owner ? 'Owner account linked' : 'No owner account'}</small>
                  </span>
                </div>
              );
            }
            if (key === 'shopName') return <span>{shop.shopName}</span>;
            if (key === 'status') return shop.archived
              ? <span className="badge badge-high">Archived</span>
              : <span className="badge badge-none">Active</span>;
            if (key === 'staffCount') return <span>{shop.staffCount} staff</span>;
            if (key === 'activeCount') return <span>{shop.activeCount} / {shop.profiles.length}</span>;
            if (key === 'createdAt') return <span>{new Date(shop.createdAt).toLocaleDateString()}</span>;
            return null;
          }}
          emptyMessage={loading ? 'Loading shop users…' : profileLoadError ? 'Shop profiles could not be loaded' : `No ${profileStatus === 'active' ? 'current' : profileStatus === 'all' ? '' : 'archived '}shop profiles`}
        />
        </section>

        {selectedShop && (
          <section className="card space-y-4 p-5" aria-live="polite">
            <div className="flex flex-wrap items-start justify-between gap-3">
              <div>
                <p className="text-xs font-semibold uppercase tracking-wide text-accent-800">Shop account details</p>
                <h2 className="mt-1 text-lg font-semibold">{selectedShop.shopName}</h2>
                <p className="text-sm text-base-500">Owner and staff profiles are grouped under this shop.</p>
              </div>
              <button className="button-secondary min-h-10" onClick={() => setSelectedTenantId(null)}>Close details</button>
            </div>

            <ul className="divide-y divide-base-200 rounded-xl border border-base-200">
              {selectedShop.profiles.map((profile) => {
                const isOwner = profile.id === selectedShop.owner?.id;
                return (
                  <li key={profile.id} className="flex flex-wrap items-center justify-between gap-3 p-4">
                    <div className="flex min-w-0 items-center gap-3">
                      <ProfileAvatar photoUrl={profile.photoUrl} label={`${isOwner ? 'Owner' : profile.role} for ${selectedShop.shopName}`} />
                      <div className="min-w-0">
                        <p className="font-medium text-base-900">{profile.name}</p>
                        <p className="text-sm text-base-500">{isOwner ? 'Owner account' : `${profile.role} profile`}</p>
                        <span className={`mt-2 inline-flex badge ${profile.deletedAt || profile.tenant.deletedAt ? 'badge-high' : profile.active ? 'badge-none' : 'badge-medium'}`}>
                          {profile.tenant.deletedAt ? 'Shop archived' : profile.deletedAt ? 'Archived' : profile.active ? 'Active' : 'Suspended'}
                        </span>
                      </div>
                    </div>
                    {canManageUsers && (
                      <div className="flex flex-wrap items-center gap-2">
                        {profile.deletedAt || profile.tenant.deletedAt ? (
                          profile.tenant.deletedAt && (profile.role !== 'admin' || !profile.hasLoginAccount) ? (
                            <span className="text-sm text-base-500">Restore the linked owner account from Tenants first.</span>
                          ) : profile.tenant.deletedAt && !canManageTenants ? (
                            <span className="text-sm text-base-500">Tenant restoration requires tenants:manage access.</span>
                          ) : !profile.hasLoginAccount && profile.role === 'admin' ? (
                            <span className="text-sm text-base-500">Owner login account was removed; profile cannot be restored.</span>
                          ) : (
                            <button
                              className="button-secondary min-h-10 text-xs"
                              aria-label={`Restore ${isOwner ? 'owner' : 'staff'} profile for ${selectedShop.shopName}`}
                              onClick={() => void restore(profile)}
                            >
                              {profile.tenant.deletedAt ? 'Restore tenant and owner' : 'Restore profile'}
                            </button>
                          )
                        ) : (
                          <>
                            <label className="sr-only" htmlFor={`role-${profile.id}`}>Role for {isOwner ? 'owner' : 'staff'} profile</label>
                            <select
                              id={`role-${profile.id}`}
                              aria-label={`Role for ${isOwner ? 'owner' : 'staff'} profile`}
                              className="input min-h-10 py-1 text-sm"
                              value={profile.role}
                              onChange={(event) => void update(profile, { role: event.target.value })}
                            >
                              {profile.role === 'admin' && !profile.hasLoginAccount
                                ? <option value="admin" disabled>Owner account unavailable</option>
                                : profile.hasLoginAccount && <option value="admin">{isOwner ? 'Owner' : 'Admin staff'}</option>}
                              <option value="manager">Manager</option>
                              <option value="cashier">Cashier</option>
                            </select>
                            <button
                              className="button-secondary min-h-10 text-xs"
                              onClick={() => void update(profile, { active: !profile.active })}
                            >
                              {profile.active ? 'Suspend access' : 'Restore access'}
                            </button>
                            <button
                              className="button-secondary min-h-10 text-xs text-red-700"
                              onClick={() => void remove(profile, selectedShop)}
                            >
                              Delete
                            </button>
                          </>
                        )}
                      </div>
                    )}
                  </li>
                );
              })}
            </ul>
          </section>
        )}
      </div>
    </ShellLayout>
  );
}
