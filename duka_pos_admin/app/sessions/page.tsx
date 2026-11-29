'use client';

import { useCallback, useEffect, useState } from 'react';
import { fetchJson } from '@/lib/api';
import { TelemetrySession } from '@/lib/types';
import { ShellLayout } from '@/components/layout';
import { AccessibleBarChart } from '@/components/accessible-bar-chart';
import { DataTable } from '@/components/data-table';
import { useAdminLiveRefresh } from '@/components/websocket-provider';
import { EmptyState } from '@/components/empty-state';
import Link from 'next/link';

type ReplayEvent = { id: string; name: string; route: string | null; at: string; deviceId: string | null; message: string | null; kind: string | null; action: string | null; actorName: string | null; diagnosticId: string | null };
type Replay = { sessionId: string; tenant: { id: string; shopName: string } | null; deviceId: string | null; events: ReplayEvent[]; nextOffset: number | null };
type AuthSessionSummary = {
  totalActive: number;
  sessions: { tenantId: string | null; actorType: string; activeCount: number; lastSeenAt: string | null }[];
  legacyAppSessions: { tenantId: string; activeCount: number; latestIssuedAt: string | null }[];
};

function localDateStart(value: string): string {
  const [year, month, day] = value.split('-').map(Number);
  return new Date(year, month - 1, day).toISOString();
}

export default function SessionsPage() {
  const [data, setData] = useState<TelemetrySession[]>([]); const [loading, setLoading] = useState(true); const [error, setError] = useState(''); const [selected, setSelected] = useState<Replay | null>(null); const [replayLoading, setReplayLoading] = useState(false);
  const [from, setFrom] = useState('');
  const [nextOffset, setNextOffset] = useState<number | null>(null);
  const [loadingMore, setLoadingMore] = useState(false);
  const [replayLoadingMore, setReplayLoadingMore] = useState(false);
  const [authSessionSummary, setAuthSessionSummary] = useState<AuthSessionSummary>({ totalActive: 0, sessions: [], legacyAppSessions: [] });
  const load = useCallback(async (offset = 0, append = false) => {
    if (append) setLoadingMore(true);
    else setLoading(true);
    try {
      const params = new URLSearchParams({ limit: '100', offset: String(offset) });
      if (from) params.set('from', localDateStart(from));
      const [result, authResult] = await Promise.all([
        fetchJson<{ sessions: TelemetrySession[]; nextOffset: number | null }>(`/api/admin/sessions?${params}`),
        fetchJson<AuthSessionSummary>('/api/admin/auth-sessions/summary'),
      ]);
      setData((current) => append ? [...current, ...result.sessions] : result.sessions);
      setNextOffset(result.nextOffset);
      setAuthSessionSummary(authResult);
      setError('');
    }
    catch (cause) { setError(cause instanceof Error ? cause.message : 'Failed to load sessions'); }
    finally { setLoading(false); setLoadingMore(false); }
  }, [from]);
  useAdminLiveRefresh(load, ['sessions']);
  useEffect(() => { void load(); }, [load]);
  async function openReplay(id: string) {
    setReplayLoading(true); setSelected(null);
    try { setSelected(await fetchJson<Replay>(`/api/admin/sessions/${encodeURIComponent(id)}/replay?limit=100&offset=0`)); }
    catch (cause) { setError(cause instanceof Error ? cause.message : 'Replay is unavailable'); }
    finally { setReplayLoading(false); }
  }
  async function loadMoreReplay() {
    if (!selected || selected.nextOffset === null || replayLoadingMore) return;
    const current = selected;
    setReplayLoadingMore(true);
    try {
      const page = await fetchJson<Replay>(`/api/admin/sessions/${encodeURIComponent(current.sessionId)}/replay?limit=100&offset=${current.nextOffset}`);
      setSelected((latest) => latest?.sessionId === current.sessionId
        ? { ...latest, events: [...latest.events, ...page.events], nextOffset: page.nextOffset }
        : latest);
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : 'Failed to load more replay events');
    } finally {
      setReplayLoadingMore(false);
    }
  }
  const sessionChartData = [...data]
    .sort((a, b) => b.eventCount - a.eventCount)
    .slice(0, 8)
    .map((session, index) => ({
      label: `${index + 1}. ${session.tenant?.shopName ?? 'Unassigned shop'}`,
      value: session.eventCount,
    }));
  const replayEventCounts = new Map<string, number>();
  for (const event of selected?.events ?? []) {
    replayEventCounts.set(event.name, (replayEventCounts.get(event.name) ?? 0) + 1);
  }
  const replayChartData = [...replayEventCounts.entries()]
    .sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0]))
    .slice(0, 8)
    .map(([name, value]) => ({ label: name.replaceAll('_', ' '), value }));

  return <ShellLayout><div className="space-y-6">
    <header><p className="text-sm font-semibold text-accent-800">Security and activity</p><h1 className="mt-1 text-2xl font-semibold tracking-tight">App activity sessions</h1><p className="mt-1 max-w-3xl text-sm text-base-600">These activity sessions are inferred from telemetry grouped by access-token ID; they are not a complete sign-in/logout history. By default, activity covers the last 30 days; choose an earlier From date to include older events. Devices must be online and authenticated for events to reach the server. Browse individual events in <Link className="font-medium text-accent-800 underline" href="/telemetry">App telemetry</Link>. No form contents, PINs, or customer details are included.</p></header>
    {error && <p role="alert" className="rounded-lg border border-red-200 bg-red-50 p-3 text-sm text-red-800">{error}</p>}
    <div className="card max-w-sm p-4">
      <label className="label" htmlFor="sessions-from">Activity from</label>
      <input id="sessions-from" name="from" type="date" value={from} onChange={(event) => setFrom(event.target.value)} className="input" />
    </div>
    <AccessibleBarChart
      title="Activity by session"
      description="Top eight sessions by received event count in the currently loaded results."
      data={sessionChartData}
    />
    <section className="card space-y-3 p-5" aria-labelledby="authenticated-sessions-heading">
      <div>
        <h2 id="authenticated-sessions-heading" className="text-sm font-semibold text-base-900">Authenticated app sessions</h2>
        <p className="text-xs text-base-500">Counts from active, unexpired AuthSession records. User, device, network, and token details are withheld; legacy app sessions are shown separately below.</p>
      </div>
      <p className="text-sm text-base-700" role="status">{loading ? 'Loading…' : `${authSessionSummary.totalActive.toLocaleString()} active authenticated sessions`}</p>
      <DataTable caption="Authenticated app sessions by shop and actor type" columns={[
        { key: 'tenantId', label: 'Shop ID', sortable: true },
        { key: 'actorType', label: 'Actor type', sortable: true },
        { key: 'activeCount', label: 'Active sessions', sortable: true, align: 'right' },
        { key: 'lastSeenAt', label: 'Last seen', sortable: true },
      ]} data={authSessionSummary.sessions} rowKey={(row) => `${row.tenantId ?? 'unassigned'}-${row.actorType}`} renderCell={(row, key) => {
        if (key === 'tenantId') return <span className="font-mono">{row.tenantId ?? 'Unassigned'}</span>;
        if (key === 'actorType') return <span>{row.actorType}</span>;
        if (key === 'activeCount') return <span>{row.activeCount.toLocaleString()}</span>;
        if (key === 'lastSeenAt') return <span>{row.lastSeenAt ? new Date(row.lastSeenAt).toLocaleString() : '—'}</span>;
        return null;
      }} emptyMessage={loading ? 'Loading authenticated sessions…' : 'No active authenticated sessions'} />
    </section>
    <section className="card space-y-3 p-5" aria-labelledby="legacy-app-sessions-heading">
      <div>
        <h2 id="legacy-app-sessions-heading" className="text-sm font-semibold text-base-900">Legacy app session records</h2>
        <p className="text-xs text-base-500">Unexpired legacy sessions grouped by shop. Latest issue time is shown; access and refresh tokens are withheld.</p>
      </div>
      <DataTable caption="Legacy app session records by shop" columns={[
        { key: 'tenantId', label: 'Shop ID', sortable: true },
        { key: 'activeCount', label: 'Unexpired sessions', sortable: true, align: 'right' },
        { key: 'latestIssuedAt', label: 'Latest issued', sortable: true },
      ]} data={authSessionSummary.legacyAppSessions} rowKey={(row) => row.tenantId} renderCell={(row, key) => {
        if (key === 'tenantId') return <span className="font-mono">{row.tenantId}</span>;
        if (key === 'activeCount') return <span>{row.activeCount.toLocaleString()}</span>;
        if (key === 'latestIssuedAt') return <span>{row.latestIssuedAt ? new Date(row.latestIssuedAt).toLocaleString() : '—'}</span>;
        return null;
      }} emptyMessage={loading ? 'Loading legacy app sessions…' : 'No unexpired legacy app sessions'} />
    </section>
    <DataTable caption="Administrator activity sessions" columns={[{key:'tenant',label:'Shop'},{key:'deviceId',label:'Device'},{key:'eventCount',label:'Events',sortable:true},{key:'createdAt',label:'First event',sortable:true},{key:'lastActivityAt',label:'Last event',sortable:true},{key:'expiresAt',label:'Activity window'}]} data={data} rowKey={row=>row.id} onRowClick={row=>void openReplay(row.id)} renderCell={(row,key)=>{
      if(key==='tenant') return <span className="font-medium">{row.tenant?.shopName??row.tenantId}</span>;
      if(key==='deviceId') return <span className="font-mono text-xs">{row.deviceId??'Unknown device'}</span>;
      if(key==='eventCount') return <span>{row.eventCount} events</span>;
      if(key==='createdAt'||key==='lastActivityAt') return <span className="text-sm">{new Date(row[key]).toLocaleString()}</span>;
      if(key==='expiresAt') return <span className={`badge ${new Date(row.expiresAt)>new Date()?'badge-none':'badge-low'}`}>{new Date(row.expiresAt)>new Date()?'Recent activity':'Idle'}</span>;
      return null;
    }} emptyMessage={loading?'Loading activity…':'No app activity has been received since the selected start date.'} />
    {nextOffset !== null && <div className="flex justify-center">
      <button type="button" className="button-secondary min-h-10" disabled={loadingMore} onClick={() => void load(nextOffset, true)}>
        {loadingMore ? 'Loading…' : 'Load more activity sessions'}
      </button>
    </div>}
    {replayLoading&&<div className="card p-5 text-sm text-base-600">Loading activity replay…</div>}
    {selected&&<section className="card overflow-hidden" aria-live="polite"><div className="flex flex-wrap items-start justify-between gap-3 border-b border-base-200 p-4 sm:p-5"><div><p className="text-xs font-semibold uppercase tracking-wide text-accent-800">Activity replay</p><h2 className="mt-1 text-lg font-semibold">{selected.tenant?.shopName??'Shop session'}</h2><p className="mt-1 font-mono text-xs text-base-500">Device {selected.deviceId??'unknown'}</p></div><button className="button-secondary min-h-10" onClick={()=>setSelected(null)}>Close replay</button></div>
      <div className="p-4 sm:p-5">
        <AccessibleBarChart
          title="Replay events by type"
          description="Event counts in the loaded replay; this is activity telemetry, not a complete user-action recording."
          data={replayChartData}
        />
      </div>
      <ol className="divide-y divide-base-100">{selected.events.map((event,index)=><li key={event.id} className="flex gap-4 p-4 sm:px-5"><span className={`flex h-7 w-7 shrink-0 items-center justify-center rounded-full text-xs font-semibold ${event.kind?'bg-red-100 text-red-900':'bg-accent-100 text-accent-900'}`}>{index+1}</span><div className="min-w-0 flex-1"><p className={`font-medium ${event.kind?'text-red-800':'text-base-900'}`}>{event.name.replaceAll('_',' ')}</p>{event.message&&<p className="mt-1 break-words text-sm text-base-800">{event.message}</p>}<p className="mt-0.5 text-sm text-base-600">{event.route??'App activity'}{event.action?` · ${event.action}`:''}{event.actorName?` · ${event.actorName}`:''}</p>{event.diagnosticId&&<a className="mt-2 inline-block min-h-10 py-2 text-sm font-medium text-accent-800 underline" href="/diagnostics">Open device diagnostics</a>}</div><time className="shrink-0 text-right text-xs text-base-500">{new Date(event.at).toLocaleString()}</time></li>)}</ol>
      {selected.events.length===0&&<EmptyState message="No replay events available for this session." />}
      {selected.nextOffset!==null&&<div className="flex justify-center p-4"><button type="button" className="button-secondary min-h-10" disabled={replayLoadingMore} onClick={() => void loadMoreReplay()}>{replayLoadingMore?'Loading…':'Load more replay events'}</button></div>}
    </section>}
  </div></ShellLayout>;
}
