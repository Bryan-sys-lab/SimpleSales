'use client';

import { useCallback, useEffect, useState, type FormEvent } from 'react';
import { ShellLayout, useAdminAccess } from '@/components/layout';
import { DataTable } from '@/components/data-table';
import { fetchJson } from '@/lib/api';
import { useAdminLiveRefresh } from '@/components/websocket-provider';

type AuthEvent = {
  id: string;
  tenantId: string | null;
  eventType: string;
  outcome: string;
  createdAt: string;
  source: 'server' | 'client_reported';
  reportedAt: string | null;
};
type DeviceAuthorization = {
  id: string;
  tenantId: string;
  status: string;
  enrolledAt: string;
  lastSeenAt: string | null;
  revokedAt: string | null;
  offlineLeaseExpiresAt: string | null;
  credentialVersion: number;
};
type SecurityCursors = { authEvents: string | null; deviceAuthorizations: string | null };

export default function SecurityPage() {
  const { access } = useAdminAccess();
  const [authEvents, setAuthEvents] = useState<AuthEvent[]>([]);
  const [deviceAuthorizations, setDeviceAuthorizations] = useState<DeviceAuthorization[]>([]);
  const [recordsLoading, setRecordsLoading] = useState(true);
  const [recordsError, setRecordsError] = useState<string | null>(null);
  const [nextCursors, setNextCursors] = useState<SecurityCursors>({ authEvents: null, deviceAuthorizations: null });
  const [loadingMore, setLoadingMore] = useState<{ authEvents: boolean; deviceAuthorizations: boolean }>({ authEvents: false, deviceAuthorizations: false });
  const [currentPin, setCurrentPin] = useState('');
  const [newPin, setNewPin] = useState('');
  const [showCurrentPin, setShowCurrentPin] = useState(false);
  const [showNewPin, setShowNewPin] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [message, setMessage] = useState('');

  const loadSecurityRecords = useCallback(async () => {
    setRecordsLoading(true);
    try {
      const response = await fetchJson<{ authEvents: AuthEvent[]; deviceAuthorizations: DeviceAuthorization[]; nextCursors: SecurityCursors }>('/api/admin/security-records?limit=100');
      setAuthEvents(response.authEvents ?? []);
      setDeviceAuthorizations(response.deviceAuthorizations ?? []);
      setNextCursors(response.nextCursors ?? { authEvents: null, deviceAuthorizations: null });
      setRecordsError(null);
    } catch (cause) {
      setRecordsError(cause instanceof Error ? cause.message : 'Failed to load security activity');
    } finally {
      setRecordsLoading(false);
    }
  }, []);
  const loadMore = useCallback(async (collection: keyof SecurityCursors) => {
    const cursor = nextCursors[collection];
    if (!cursor || loadingMore[collection]) return;
    setLoadingMore((current) => ({ ...current, [collection]: true }));
    try {
      const params = new URLSearchParams({ limit: '100', [`${collection}Cursor`]: cursor });
      const response = await fetchJson<{
        authEvents?: AuthEvent[];
        deviceAuthorizations?: DeviceAuthorization[];
        nextCursors: SecurityCursors;
      }>(`/api/admin/security-records?${params}`);
      if (collection === 'authEvents') setAuthEvents((current) => [...current, ...(response.authEvents ?? [])]);
      if (collection === 'deviceAuthorizations') setDeviceAuthorizations((current) => [...current, ...(response.deviceAuthorizations ?? [])]);
      setNextCursors((current) => ({ ...current, [collection]: response.nextCursors[collection] }));
      setRecordsError(null);
    } catch (cause) {
      setRecordsError(cause instanceof Error ? cause.message : `Failed to load more ${collection}`);
    } finally {
      setLoadingMore((current) => ({ ...current, [collection]: false }));
    }
  }, [loadingMore, nextCursors]);
  useAdminLiveRefresh(loadSecurityRecords, ['sessions', 'audit']);
  useEffect(() => { void loadSecurityRecords(); }, [loadSecurityRecords]);

  async function changePin(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError('');
    setMessage('');
    if (currentPin === newPin) {
      setError('Choose a PIN different from your current PIN.');
      return;
    }

    setBusy(true);
    try {
      await fetchJson<{ changed: boolean }>('/api/admin/auth/change-pin', {
        method: 'POST',
        body: JSON.stringify({ currentPin, newPin }),
      });
      setCurrentPin('');
      setNewPin('');
      setMessage('Your administrator PIN has been changed.');
      await loadSecurityRecords();
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : 'Could not change your PIN.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <ShellLayout>
      <section className="mx-auto max-w-xl space-y-5">
        <header>
          <p className="text-sm font-semibold text-accent-800">Account security</p>
          <h1 id="security-pin-heading" className="mt-1 text-2xl font-semibold tracking-tight text-base-900">
            Change your administrator PIN
          </h1>
          <p className="mt-2 text-sm text-base-600">
            Change the six-digit PIN issued to your department administrator account. Use a unique PIN and avoid obvious sequences or repeated digits.
          </p>
        </header>

        {error && <p role="alert" className="rounded-lg border border-red-200 bg-red-50 p-3 text-sm text-red-800">{error}</p>}
        {message && <p role="status" className="rounded-lg border border-green-200 bg-green-50 p-3 text-sm text-green-800">{message}</p>}

        {!access ? (
          <p role="status" className="card p-4 text-sm text-base-600">Loading administrator access…</p>
        ) : access.role === 'super_admin' ? (
          <p className="card p-4 text-sm text-base-700">
            The system administrator signs in with the protected administrator key and does not have a PIN to change.
          </p>
        ) : (
          <form
            aria-labelledby="security-pin-heading"
            className="card space-y-5 p-5"
            onSubmit={changePin}
          >
            <div className="flex flex-col gap-2">
              <label className="label" htmlFor="current-pin">Current PIN</label>
              <div className="flex gap-2">
                <input
                  id="current-pin"
                  name="currentPin"
                  type={showCurrentPin ? 'text' : 'password'}
                  inputMode="numeric"
                  autoComplete="current-password"
                  enterKeyHint="next"
                  pattern="[0-9]{6}"
                  minLength={6}
                  maxLength={6}
                  required
                  value={currentPin}
                  onChange={(event) => setCurrentPin(event.target.value)}
                  aria-describedby="current-pin-hint"
                  className="input min-h-12 flex-1"
                />
                <button
                  type="button"
                  className="button-secondary min-h-12"
                  aria-pressed={showCurrentPin}
                  aria-label={showCurrentPin ? 'Hide current PIN' : 'Show current PIN'}
                  aria-describedby="pin-visibility-warning"
                  onClick={() => setShowCurrentPin((visible) => !visible)}
                >
                  {showCurrentPin ? 'Hide' : 'Show'}
                </button>
              </div>
              <p id="current-pin-hint" className="text-xs text-base-500">Enter the PIN you currently use to sign in.</p>
            </div>

            <div className="flex flex-col gap-2">
              <label className="label" htmlFor="new-pin">New PIN</label>
              <div className="flex gap-2">
                <input
                  id="new-pin"
                  name="newPin"
                  type={showNewPin ? 'text' : 'password'}
                  inputMode="numeric"
                  autoComplete="new-password"
                  enterKeyHint="done"
                  pattern="[0-9]{6}"
                  minLength={6}
                  maxLength={6}
                  required
                  value={newPin}
                  onChange={(event) => setNewPin(event.target.value)}
                  aria-describedby="new-pin-hint"
                  className="input min-h-12 flex-1"
                />
                <button
                  type="button"
                  className="button-secondary min-h-12"
                  aria-pressed={showNewPin}
                  aria-label={showNewPin ? 'Hide new PIN' : 'Show new PIN'}
                  aria-describedby="pin-visibility-warning"
                  onClick={() => setShowNewPin((visible) => !visible)}
                >
                  {showNewPin ? 'Hide' : 'Show'}
                </button>
              </div>
              <p id="new-pin-hint" className="text-xs text-base-500">Use exactly six digits. You can paste a PIN from your password manager.</p>
            </div>
            <span id="pin-visibility-warning" className="sr-only">Reveals the PIN on your screen.</span>

            <button type="submit" className="button-primary min-h-12 w-full" disabled={busy} aria-busy={busy}>
              {busy ? 'Changing PIN…' : 'Change PIN'}
            </button>
          </form>
        )}
        {recordsError && <p role="alert" className="rounded-lg border border-red-200 bg-red-50 p-3 text-sm text-red-800">{recordsError}</p>}
        <section className="card space-y-3 p-5" aria-labelledby="auth-events-heading">
          <div>
            <h2 id="auth-events-heading" className="text-sm font-semibold text-base-900">Authentication activity</h2>
            <p className="text-xs text-base-500">Newest first; load older events on demand. Client-reported events are unverified device reports; their reported times are not server-verified. Actor, device, and network details are withheld.</p>
          </div>
          <DataTable caption="Authentication events across shops" columns={[
            { key: 'createdAt', label: 'Date', sortable: true },
            { key: 'tenantId', label: 'Shop ID', sortable: true },
            { key: 'eventType', label: 'Event', sortable: true },
            { key: 'outcome', label: 'Outcome', sortable: true },
          ]} data={authEvents} rowKey={(event) => event.id} renderCell={(event, key) => {
            if (key === 'createdAt') return <span>{new Date(event.createdAt).toLocaleString()}</span>;
            if (key === 'tenantId') return <span className="font-mono">{event.tenantId ?? '—'}</span>;
            if (key === 'eventType') return (
              <span>
                {event.source === 'client_reported' && (
                  <span className="mr-2 inline-flex rounded-full bg-amber-100 px-2 py-0.5 text-xs font-medium text-amber-900">
                    Client-reported
                  </span>
                )}
                {event.eventType.replaceAll('_', ' ')}
                {event.source === 'client_reported' && event.reportedAt && (
                  <span className="mt-1 block text-xs text-base-500">
                    Device-reported time: {new Date(event.reportedAt).toLocaleString()}
                  </span>
                )}
              </span>
            );
            if (key === 'outcome') return <span>{event.outcome}</span>;
            return null;
          }}
          emptyMessage={recordsLoading ? 'Loading authentication activity…' : 'No authentication events'}
          hasMore={Boolean(nextCursors.authEvents)}
          loadingMore={loadingMore.authEvents}
          onLoadMore={() => void loadMore('authEvents')}
          loadMoreLabel="Load more events"
        />
        </section>
        <section className="card space-y-3 p-5" aria-labelledby="device-authorizations-heading">
          <div>
            <h2 id="device-authorizations-heading" className="text-sm font-semibold text-base-900">Device authorization status</h2>
            <p className="text-xs text-base-500">Device IDs and profile identities are withheld; authorization and offline lease state remain visible.</p>
          </div>
          <DataTable caption="Device authorizations across shops" columns={[
            { key: 'tenantId', label: 'Shop ID', sortable: true },
            { key: 'status', label: 'Status', sortable: true },
            { key: 'enrolledAt', label: 'Enrolled', sortable: true },
            { key: 'lastSeenAt', label: 'Last seen', sortable: true },
            { key: 'offlineLeaseExpiresAt', label: 'Offline lease expires', sortable: true },
            { key: 'credentialVersion', label: 'Credential version', sortable: true, align: 'right' },
          ]} data={deviceAuthorizations} rowKey={(device) => device.id} renderCell={(device, key) => {
            if (key === 'tenantId') return <span className="font-mono">{device.tenantId}</span>;
            if (key === 'status') return <span>{device.status}</span>;
            if (key === 'enrolledAt') return <span>{new Date(device.enrolledAt).toLocaleString()}</span>;
            if (key === 'lastSeenAt') return <span>{device.lastSeenAt ? new Date(device.lastSeenAt).toLocaleString() : '—'}</span>;
            if (key === 'offlineLeaseExpiresAt') return <span>{device.offlineLeaseExpiresAt ? new Date(device.offlineLeaseExpiresAt).toLocaleString() : '—'}</span>;
            if (key === 'credentialVersion') return <span>{device.credentialVersion}</span>;
            return null;
          }}
          emptyMessage={recordsLoading ? 'Loading device authorizations…' : 'No device authorizations'}
          hasMore={Boolean(nextCursors.deviceAuthorizations)}
          loadingMore={loadingMore.deviceAuthorizations}
          onLoadMore={() => void loadMore('deviceAuthorizations')}
          loadMoreLabel="Load more authorizations"
        />
        </section>
      </section>
    </ShellLayout>
  );
}
