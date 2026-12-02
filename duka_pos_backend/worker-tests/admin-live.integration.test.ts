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

async function connect(origin = 'https://admin.test'): Promise<WebSocket> {
  const response = await exports.default.fetch(new Request(
    'https://backend.test/api/admin/live',
    { headers: { Upgrade: 'websocket', Origin: origin } },
  ));
  expect(response.status).toBe(101);
  const socket = response.webSocket;
  expect(socket).toBeDefined();
  if (!socket) throw new Error('Worker returned no WebSocket client');
  activeSockets.push(socket);
  return socket;
}

function nextClose(socket: WebSocket, timeoutMs = 2000): Promise<CloseEvent> {
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => {
      socket.removeEventListener('close', onClose);
      reject(new Error('Timed out waiting for admin live close'));
    }, timeoutMs);
    const onClose = (event: CloseEvent) => {
      clearTimeout(timer);
      socket.removeEventListener('close', onClose);
      resolve(event);
    };
    socket.addEventListener('close', onClose);
  });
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

    const salesSocket = await connect();
    const salesConnected = nextMessage(salesSocket);
    salesSocket.send(JSON.stringify({ type: 'authenticate', ticket: salesTicket }));
    await expect(salesConnected).resolves.toMatchObject({ type: 'connected' });

    const telemetrySocket = await connect();
    const telemetryConnected = nextMessage(telemetrySocket);
    telemetrySocket.send(JSON.stringify({ type: 'authenticate', ticket: telemetryTicket }));
    await expect(telemetryConnected).resolves.toMatchObject({ type: 'connected' });

    const reusedSocket = await connect();
    const reusedClosed = nextClose(reusedSocket);
    reusedSocket.send(JSON.stringify({ type: 'authenticate', ticket: salesTicket }));
    await expect(reusedClosed).resolves.toMatchObject({ code: 1008 });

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

    const pendingSocket = await connect();
    const pendingClosed = nextClose(pendingSocket, 7000);
    await expect(pendingClosed).resolves.toMatchObject({ code: 1008 });
  });
});
