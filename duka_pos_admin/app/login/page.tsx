'use client';

import { useSearchParams, useRouter } from 'next/navigation';
import { FormEvent, Suspense, useState } from 'react';
import { BrandLockup, BrandLoader } from '@/components/brand';
import { showToast } from '@/lib/toast';

function LoginContent() {
  const search = useSearchParams();
  const router = useRouter();
  const [email, setEmail] = useState('');
  const [pin, setPin] = useState('');
  const [masterToken, setMasterToken] = useState('');
  const [rememberMe, setRememberMe] = useState(false);
  const [systemLogin, setSystemLogin] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setBusy(true); setError('');
    try {
      const response = await fetch(systemLogin ? '/api/admin/auth/login' : '/api/auth/login', {
        method: 'POST', credentials: 'same-origin',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify(systemLogin ? { email: email.trim(), masterToken: masterToken.trim(), rememberMe } : { email: email.trim(), password: pin, audience: 'admin', rememberMe }),
      });
      const body = await response.json();
      if (!response.ok) throw new Error(body.error ?? 'Sign in failed');
      showToast('success', 'Signed in successfully.');
      const requested = search.get('returnTo') ?? '/dashboard';
      router.replace(requested.startsWith('/') && !requested.startsWith('//') ? requested : '/dashboard');
      router.refresh();
    } catch (cause) {
      const message = cause instanceof Error ? cause.message : 'Sign in failed';
      setError(message);
      showToast('error', message);
    } finally { setBusy(false); }
  }

  return (
    <main className="flex min-h-screen items-center justify-center bg-base-50 px-4 py-10 dark:bg-base-950">
      <div className="w-full max-w-md">
        <div className="mb-7 text-center">
          <BrandLockup stacked className="mb-5" priority />
          <h1 className="text-2xl font-semibold tracking-tight text-base-900 dark:text-base-100">Sign in to SimplerAnalytics</h1>
          <p className="mt-1 text-sm text-base-600 dark:text-base-300">{systemLogin ? 'System administrators use their protected access key.' : 'Department admins use their app email and six-digit password.'}</p>
        </div>
        <form onSubmit={submit} className="card space-y-5 p-6" autoComplete="on">
          <div>
            <label className="label" htmlFor="email">Work email</label>
            <input id="email" name="admin-login-email" className="input" type="email" autoComplete="username" autoCapitalize="none" spellCheck={false} inputMode="email" required value={email} onChange={(e) => setEmail(e.target.value)} />
          </div>
          {systemLogin ? <div>
            <label className="label" htmlFor="master-token">System administrator key</label>
            <input id="master-token" name="system-admin-token" className="input" type="password" autoComplete="current-password" autoCapitalize="none" autoCorrect="off" spellCheck={false} required value={masterToken} onChange={(e) => setMasterToken(e.target.value)} />
          </div> : <div>
            <label className="label" htmlFor="pin">Six-digit password / PIN</label>
            <input id="pin" name="admin-login-password" className="input" type="password" inputMode="numeric" pattern="[0-9]{6}" maxLength={6} autoComplete="current-password" required value={pin} onChange={(e) => setPin(e.target.value)} />
          </div>}
          <label className="flex items-start gap-3 text-sm text-base-700 dark:text-base-200">
            <input
              type="checkbox"
              className="mt-1 accent-accent-700"
              checked={rememberMe}
              onChange={(event) => setRememberMe(event.target.checked)}
            />
            <span>
              <span className="font-medium">Remember this device for 30 days</span>
              <span className="mt-0.5 block text-xs text-base-500 dark:text-base-400">
                Saves a secure session cookie, not {systemLogin ? 'your system administrator key' : 'your app password'}.
              </span>
            </span>
          </label>
          {error && <p className="rounded-lg border border-coral-200 bg-coral-50 px-3 py-2 text-sm text-coral-900" role="alert">{error}</p>}
          <button className="btn btn-accent min-h-11 w-full" type="submit" disabled={busy}>{busy ? 'Signing in…' : 'Sign in securely'}</button>
          <button type="button" className="w-full py-2 text-sm font-medium text-accent-800 underline-offset-4 hover:underline dark:text-electric-300" onClick={() => { setSystemLogin((value) => !value); setError(''); }}>
            {systemLogin ? 'Sign in with app email and password' : 'Use system administrator key'}
          </button>
        </form>
        <p className="mt-4 text-center text-xs text-base-500 dark:text-base-400">Access is logged. Your session renews while the dashboard is open.</p>
      </div>
    </main>
  );
}

export default function LoginPage() {
  return <Suspense fallback={
    <BrandLoader className="min-h-screen bg-base-50 px-4" />
  }><LoginContent /></Suspense>;
}
