export type WsMessageHandler = (data: unknown) => void;
export type WsStatusHandler = (connected: boolean) => void;

function liveUrl(configured: string): string {
  const url = new URL(configured);
  url.protocol = url.protocol === 'https:' ? 'wss:' : 'ws:';
  url.pathname = '/api/admin/live';
  url.search = '';
  return url.toString();
}

export class WebSocketClient {
  private ws: WebSocket | null = null;
  private handlers = new Set<WsMessageHandler>();
  private statusHandlers = new Set<WsStatusHandler>();
  private reconnectTimeout: ReturnType<typeof setTimeout> | null = null;
  private reconnectAttempts = 0;
  private manuallyClosed = false;
  private connecting = false;
  private authenticated = false;
  private pingTimer: ReturnType<typeof setInterval> | null = null;

  connect(): void {
    if (this.manuallyClosed || this.connecting || (this.ws && (this.ws.readyState === WebSocket.OPEN || this.ws.readyState === WebSocket.CONNECTING))) return;
    this.connecting = true;
    void Promise.all([
      fetch('/api/admin/auth/ws-ticket', { method: 'POST', credentials: 'same-origin', headers: { 'content-type': 'application/json' }, body: '{}' }),
      fetch('/api/admin/auth/ws-url', { credentials: 'same-origin', cache: 'no-store' }),
    ]).then(async ([ticketResponse, urlResponse]) => {
        if (!ticketResponse.ok || !urlResponse.ok) throw new Error('Live session unavailable');
        const [data, address] = await Promise.all([ticketResponse.json(), urlResponse.json()]) as [{ ticket?: string }, { url?: string }];
        if (!data.ticket || !address.url || this.manuallyClosed) throw new Error('Live ticket unavailable');
        this.ws = new WebSocket(liveUrl(address.url));
        this.ws.onopen = () => {
          this.ws?.send(JSON.stringify({ type: 'authenticate', ticket: data.ticket }));
        };
        this.ws.onmessage = event => {
          try {
            const data = JSON.parse(event.data);
            if (data?.type === 'connected' && !this.authenticated) {
              this.authenticated = true;
              this.reconnectAttempts = 0;
              this.startPing();
              this.notifyStatus(true);
            }
            this.handlers.forEach(handler => handler(data));
          } catch { /* Ignore malformed optional signals. */ }
        };
        this.ws.onclose = () => {
          this.authenticated = false;
          this.stopPing();
          this.ws = null;
          this.notifyStatus(false);
          if (!this.manuallyClosed) this.scheduleReconnect();
        };
        this.ws.onerror = () => this.ws?.close();
      })
      .catch(() => this.scheduleReconnect())
      .finally(() => { this.connecting = false; });
  }

  private scheduleReconnect(): void {
    if (this.manuallyClosed || this.reconnectTimeout) return;
    const delay = Math.min(1000 * 2 ** Math.min(this.reconnectAttempts, 5), 30000);
    this.reconnectAttempts += 1;
    this.reconnectTimeout = setTimeout(() => {
      this.reconnectTimeout = null;
      if (typeof navigator === 'undefined' || navigator.onLine) this.connect();
      else this.scheduleReconnect();
    }, delay);
  }
  private startPing(): void {
    this.stopPing();
    this.pingTimer = setInterval(() => { if (this.ws?.readyState === WebSocket.OPEN) this.ws.send(JSON.stringify({ type: 'ping' })); }, 30000);
  }
  private stopPing(): void { if (this.pingTimer) clearInterval(this.pingTimer); this.pingTimer = null; }
  subscribe(handler: WsMessageHandler): () => void {
    this.manuallyClosed = false; this.handlers.add(handler); this.connect();
    return () => { this.handlers.delete(handler); if (!this.handlers.size) this.disconnect(); };
  }
  subscribeStatus(handler: WsStatusHandler): () => void {
    this.statusHandlers.add(handler);
    handler(this.isConnected());
    return () => this.statusHandlers.delete(handler);
  }
  private notifyStatus(connected: boolean): void {
    this.statusHandlers.forEach((handler) => handler(connected));
  }
  send(message: unknown): void {
    if (this.authenticated && this.ws?.readyState === WebSocket.OPEN) this.ws.send(JSON.stringify(message));
  }
  disconnect(): void {
    this.manuallyClosed = true; this.authenticated = false; this.stopPing();
    if (this.reconnectTimeout) clearTimeout(this.reconnectTimeout);
    this.reconnectTimeout = null; this.ws?.close(); this.ws = null; this.notifyStatus(false);
  }
  isConnected(): boolean { return this.authenticated; }
}

export const wsClient = new WebSocketClient();
