import { env, exports } from 'cloudflare:workers';
import { afterEach, describe, expect, it } from 'vitest';

declare global {
  namespace Cloudflare {
    interface Env {
      ADMIN_LIVE: DurableObjectNamespace;
    }

    interface GlobalProps {
      mainModule: typeof import('../src/worker.js');
      durableNamespaces: 'AdminLiveHub' | 'LiveRoom';
    }
  }
}

const activeSockets: WebSocket[] = [];

function createTicket(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(32));
  let binary = '';
  bytes.forEach((byte) => { binary += String.fromCharCode(byte); });
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

async function registerTicket(ticket: string, permissions: string[]): Promise<void> {
  const hub = env.ADMIN_LIVE.get(env.ADMIN_LIVE.idFromName('admin'));
  const response = await hub.fetch(new Request('https://admin-live.internal/ticket', {
    method: 'POST',
    headers: { 'x-admin-live-internal': '1', 'content-type': 'application/json' },
    body: JSON.stringify({ ticket, expiresIn: 30, permissions }),
  }));
  expect(response.status).toBe(204);
}

async function connect(ticket: string, origin = 'https://admin.test'): Promise<WebSocket> {
  const response = await exports.default.fetch(new Request(
    `https://backend.test/api/admin/live?ticket=${encodeURIComponent(ticket)}`,
    { headers: { Upgrade: 'websocket', Origin: origin } },
  ));
  expect(response.status).toBe(101);
  const socket = response.webSocket;
  expect(socket).toBeDefined();
  if (!socket) throw new Error('Worker returned no WebSocket client');
  activeSockets.push(socket);
  return socket;
}

function nextMessage(socket: WebSocket): Promise<unknown> {
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => {
      socket.removeEventListener('message', onMessage);
      reject(new Error('Timed out waiting for admin live message'));
    }, 2000);
    const onMessage = (event: MessageEvent) => {
      clearTimeout(timer);
      socket.removeEventListener('message', onMessage);
      resolve(JSON.parse(String(event.data)));
    };
    socket.addEventListener('message', onMessage);
  });
}

afterEach(() => {
  activeSockets.splice(0).forEach((socket) => socket.close());
});

describe('admin live Worker and Durable Object integration', () => {
  it('origin-checks, consumes one-time tickets, and scopes invalidations by permission', async () => {
    const unauthorized = await exports.default.fetch(new Request(
      'https://backend.test/api/admin/live?ticket=invalid',
      { headers: { Upgrade: 'websocket', Origin: 'https://attacker.test' } },
    ));
    expect(unauthorized.status).toBe(403);

    const salesTicket = createTicket();
    const telemetryTicket = createTicket();
    await registerTicket(salesTicket, ['sales:read']);
    await registerTicket(telemetryTicket, ['telemetry:read']);

    const salesSocket = await connect(salesTicket);
    const telemetrySocket = await connect(telemetryTicket);
    await expect(nextMessage(salesSocket)).resolves.toMatchObject({ type: 'connected' });
    await expect(nextMessage(telemetrySocket)).resolves.toMatchObject({ type: 'connected' });

    const reusedTicket = await exports.default.fetch(new Request(
      `https://backend.test/api/admin/live?ticket=${encodeURIComponent(salesTicket)}`,
      { headers: { Upgrade: 'websocket', Origin: 'https://admin.test' } },
    ));
    expect(reusedTicket.status).toBe(401);

    const hub = env.ADMIN_LIVE.get(env.ADMIN_LIVE.idFromName('admin'));
    const published = await hub.fetch(new Request('https://admin-live.internal/broadcast', {
      method: 'POST',
      headers: { 'x-admin-live-internal': '1' },
      body: JSON.stringify({ type: 'admin_data_changed', resources: ['sales'], requiredPermissions: ['sales:read'] }),
    }));
    expect(published.status).toBe(204);
    await expect(nextMessage(salesSocket)).resolves.toMatchObject({
      type: 'admin_data_changed',
      resources: ['sales'],
    });

    await expect(Promise.race([
      nextMessage(telemetrySocket),
      new Promise((resolve) => setTimeout(() => resolve('no-message'), 100)),
    ])).resolves.toBe('no-message');
  });
});
