import { NextRequest, NextResponse } from 'next/server';
import { TOKEN_COOKIE } from '@/lib/auth';

export const dynamic = 'force-dynamic';
type Context = { params: Promise<{ path: string[] }> };
const MAX_PROXY_BODY_BYTES = 8 * 1024 * 1024;
const MAX_SESSION_SECONDS = 30 * 24 * 60 * 60;

class ProxyRequestBodyError extends Error {
  constructor(readonly status: 400 | 413) {
    super('Proxy request body is invalid');
  }
}

function noStoreJson(body: unknown, init: ResponseInit = {}) {
  const headers = new Headers(init.headers);
  headers.set('cache-control', 'no-store');
  headers.set('pragma', 'no-cache');
  return NextResponse.json(body, { ...init, headers });
}

function clearSessionCookie(response: NextResponse): void {
  response.cookies.set(TOKEN_COOKIE, '', {
    httpOnly: true,
    secure: true,
    sameSite: 'lax',
    path: '/',
    maxAge: 0,
  });
}

function backendOrigin(raw: string): string {
  const backend = new URL(raw);
  const localHost = ['localhost', '127.0.0.1', '[::1]'].includes(backend.hostname.toLowerCase());
  const allowsLocalHttp = process.env.NODE_ENV !== 'production' && localHost && backend.protocol === 'http:';
  if (
    (backend.protocol !== 'https:' && !allowsLocalHttp) ||
    backend.username ||
    backend.password ||
    backend.pathname !== '/' ||
    backend.search ||
    backend.hash
  ) {
    throw new Error('Admin backend URL must be a secure origin');
  }
  return backend.origin;
}

async function readBoundedBody(request: NextRequest): Promise<ArrayBuffer | undefined> {
  const contentLength = request.headers.get('content-length');
  if (contentLength !== null) {
    if (!/^(0|[1-9]\d*)$/.test(contentLength)) throw new ProxyRequestBodyError(400);
    if (Number(contentLength) > MAX_PROXY_BODY_BYTES) throw new ProxyRequestBodyError(413);
  }
  if (!request.body) return undefined;

  const reader = request.body.getReader();
  const chunks: Uint8Array[] = [];
  let size = 0;
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      size += value.byteLength;
      if (size > MAX_PROXY_BODY_BYTES) {
        await reader.cancel();
        throw new ProxyRequestBodyError(413);
      }
      chunks.push(value);
    }
  } finally {
    reader.releaseLock();
  }

  const body = new Uint8Array(size);
  let offset = 0;
  for (const chunk of chunks) {
    body.set(chunk, offset);
    offset += chunk.byteLength;
  }
  return body.buffer;
}

function sessionDuration(value: unknown): number | null {
  return typeof value === 'number' &&
    Number.isInteger(value) &&
    value >= 60 &&
    value <= MAX_SESSION_SECONDS
    ? value
    : null;
}

function setSessionCookie(response: NextResponse, token: string, expiresIn: number) {
  response.cookies.set(TOKEN_COOKIE, token, {
    httpOnly: true,
    secure: true,
    sameSite: 'lax',
    path: '/',
    maxAge: Math.min(Math.max(expiresIn, 60), 30 * 24 * 60 * 60),
  });
}

async function proxy(request: NextRequest, context: Context) {
  const { path: segments } = await context.params;
  if (segments.some((segment) => segment === '.' || segment === '..' || /[\\/\u0000-\u001f]/.test(segment))) {
    return noStoreJson({ error: 'Invalid API path' }, { status: 400 });
  }
  const path = segments.join('/');
  if (path === 'auth/login' && request.method === 'POST') {
    return noStoreJson({ error: 'Use administrator sign-in' }, { status: 404 });
  }
  const isLogin = path === 'admin/auth/login' && request.method === 'POST';
  const isRefresh = path === 'admin/auth/refresh' && request.method === 'POST';
  const isLogout = path === 'admin/auth/logout' && request.method === 'POST';
  const isWsUrl = path === 'admin/auth/ws-url' && request.method === 'GET';
  const token = request.cookies.get(TOKEN_COOKIE)?.value;
  if (!isLogin && !isLogout && !request.cookies.get(TOKEN_COOKIE)?.value) {
    return noStoreJson({ error: 'Authentication required' }, { status: 401 });
  }
  if (!['GET', 'HEAD', 'OPTIONS'].includes(request.method)) {
    const origin = request.headers.get('origin');
    if (!origin || origin !== new URL(request.url).origin) {
      return noStoreJson({ error: 'Invalid request origin' }, { status: 403 });
    }
  }
  if (isLogout) {
    if (!token) {
      const response = noStoreJson({ ok: true });
      clearSessionCookie(response);
      return response;
    }
  }

  const base = process.env.ADMIN_BACKEND_URL;
  if (!base) {
    const response = noStoreJson({ error: 'Admin backend is not configured' }, { status: 503 });
    if (isLogout) clearSessionCookie(response);
    return response;
  }
  let origin: string;
  try {
    origin = backendOrigin(base);
  } catch {
    const response = noStoreJson({ error: 'Admin backend URL is invalid' }, { status: 503 });
    if (isLogout) clearSessionCookie(response);
    return response;
  }
  if (isWsUrl) {
    return noStoreJson({ url: origin });
  }
  const headers = new Headers();
  const contentType = request.headers.get('content-type');
  if (contentType) headers.set('content-type', contentType);
  if (token) headers.set('authorization', `Bearer ${token}`);
  const incomingUrl = new URL(request.url);
  const target = new URL(`/api/${segments.map(encodeURIComponent).join('/')}${incomingUrl.search}`, origin);
  let body: ArrayBuffer | undefined;
  try {
    body = ['GET', 'HEAD'].includes(request.method) ? undefined : await readBoundedBody(request);
  } catch (error) {
    if (error instanceof ProxyRequestBodyError) {
      const response = noStoreJson(
        { error: error.status === 413 ? 'Request body is too large' : 'Invalid request body' },
        { status: error.status },
      );
      if (isLogout) clearSessionCookie(response);
      return response;
    }
    const response = noStoreJson({ error: 'Unable to read request body' }, { status: 400 });
    if (isLogout) clearSessionCookie(response);
    return response;
  }
  let upstream: Response;
  try {
    upstream = await fetch(target, {
      method: request.method,
      headers,
      body,
      cache: 'no-store',
      redirect: 'manual',
    });
  } catch {
    const response = noStoreJson({ error: 'Admin backend is unavailable' }, { status: 502 });
    if (isLogout) clearSessionCookie(response);
    return response;
  }
  const responseBody = await upstream.arrayBuffer();
  let response = new NextResponse(responseBody, {
    status: upstream.status,
    headers: { 'content-type': upstream.headers.get('content-type') ?? 'application/json', 'cache-control': 'no-store' },
  });
  if (isLogout) clearSessionCookie(response);
  if ((upstream.status === 401 || (isRefresh && upstream.status === 403)) && token) {
    response.cookies.set(TOKEN_COOKIE, '', { httpOnly: true, secure: true, sameSite: 'lax', path: '/', maxAge: 0 });
  }
  if (isRefresh && upstream.status === 403) {
    response = noStoreJson({ error: 'Administrator access is no longer active' }, { status: 401 });
    response.cookies.set(TOKEN_COOKIE, '', { httpOnly: true, secure: true, sameSite: 'lax', path: '/', maxAge: 0 });
    return response;
  }
  if (isLogin && upstream.ok) {
    try {
      const payload = JSON.parse(new TextDecoder().decode(responseBody)) as {
        access_token?: string;
        expires_in?: number;
        expires_in_seconds?: number;
        email?: string;
        role?: string;
      };
      const expiresIn = sessionDuration(payload.expires_in_seconds ?? payload.expires_in);
      if (
        !payload.access_token ||
        !expiresIn ||
        !['super_admin', 'department_admin'].includes(payload.role ?? '')
      ) {
        return noStoreJson({ error: 'Login response did not include the expected administrator session' }, { status: 502 });
      }
      response = noStoreJson({ email: payload.email, role: payload.role }, { status: upstream.status });
      setSessionCookie(response, payload.access_token, expiresIn);
      return response;
    } catch {
      return noStoreJson({ error: 'Invalid login response' }, { status: 502 });
    }
  }
  if (isRefresh && upstream.ok) {
    try {
      const payload = JSON.parse(new TextDecoder().decode(responseBody)) as {
        access_token?: string;
        expires_in?: number;
      };
      const expiresIn = sessionDuration(payload.expires_in);
      if (!payload.access_token || !expiresIn) {
        return noStoreJson({ error: 'Session refresh did not include a valid administrator session' }, { status: 502 });
      }
      response = noStoreJson({ ok: true }, { status: upstream.status });
      setSessionCookie(response, payload.access_token, expiresIn);
      return response;
    } catch {
      return noStoreJson({ error: 'Invalid session refresh response' }, { status: 502 });
    }
  }
  return response;
}

export const GET = proxy;
export const POST = proxy;
export const PUT = proxy;
export const PATCH = proxy;
export const DELETE = proxy;
export const HEAD = proxy;
