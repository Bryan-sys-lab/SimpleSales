import type { NextFunction, Request, Response } from 'express';
import { createHmac } from 'node:crypto';
import { getD1DatabaseBinding } from './prisma';
import { safeErrorType } from './observability';
import { getAuthJwtSecret } from './auth_secret';

type KeyFn = (req: Request) => string;

type Options = {
  windowMs: number;
  limit: number;
  keyGenerator?: KeyFn;
  skip?: (req: Request) => boolean;
  skipSuccessfulRequests?: boolean;
  standardHeaders?: boolean | 'draft-7';
  legacyHeaders?: boolean;
  message?: Record<string, unknown>;
  validate?: unknown;
  sharedStore?: boolean;
};

type Entry = { count: number; resetAt: number };
type SharedLimitResult = { count: number; resetAt: number; keyHash: string };

const stores = new Map<string, Map<string, Entry>>();
let sharedRequests = 0;
const sharedStateRetentionMs = 24 * 60 * 60 * 1000;

function getStore(name: string): Map<string, Entry> {
  let store = stores.get(name);
  if (!store) {
    store = new Map<string, Entry>();
    stores.set(name, store);
  }
  return store;
}

function defaultKey(req: Request): string {
  return req.get('cf-connecting-ip')?.trim() || req.ip || req.socket?.remoteAddress || 'unknown';
}

function hashKey(name: string, key: string): string {
  return createHmac('sha256', getAuthJwtSecret()).update(`${name}\0${key}`).digest('hex');
}

async function consumeSharedLimit(
  name: string,
  key: string,
  now: number,
  windowMs: number,
): Promise<SharedLimitResult> {
  const keyHash = hashKey(name, key);
  const windowStart = Math.floor(now / windowMs) * windowMs;
  const expiresAt = now + sharedStateRetentionMs;
  const state = await getD1DatabaseBinding().prepare(`
    INSERT INTO security_rate_limit_state (
      key_hash, window_start_ms, request_count, expires_at_ms
    ) VALUES (?, ?, 1, ?)
    ON CONFLICT(key_hash) DO UPDATE SET
      request_count = CASE
        WHEN security_rate_limit_state.window_start_ms = excluded.window_start_ms
          THEN security_rate_limit_state.request_count + 1
        ELSE 1
      END,
      window_start_ms = excluded.window_start_ms,
      expires_at_ms = excluded.expires_at_ms
    RETURNING request_count
  `).bind(keyHash, windowStart, expiresAt).first<{ request_count: number }>();
  if (!state || !Number.isSafeInteger(state.request_count) || state.request_count < 1) {
    throw new Error('Shared rate-limit counter returned an invalid value');
  }

  sharedRequests += 1;
  if (sharedRequests % 256 === 0) {
    await getD1DatabaseBinding().prepare(`
      DELETE FROM security_rate_limit_state
      WHERE key_hash IN (
        SELECT key_hash
        FROM security_rate_limit_state
        WHERE expires_at_ms <= ?
        LIMIT 250
      )
    `).bind(now).run();
  }
  return { count: state.request_count, resetAt: windowStart + windowMs, keyHash };
}

async function undoSuccessfulSharedLimit(
  keyHash: string,
  windowStart: number,
): Promise<void> {
  await getD1DatabaseBinding().prepare(`
    UPDATE security_rate_limit_state
    SET request_count = MAX(request_count - 1, 0)
    WHERE key_hash = ? AND window_start_ms = ?
  `).bind(keyHash, windowStart).run();
}

export function simpleRateLimit(name: string, options: Options) {
  const store = getStore(name);
  const keyFn = options.keyGenerator ?? defaultKey;
  return (req: Request, res: Response, next: NextFunction): void => {
    if (options.skip?.(req)) return next();
    const now = Date.now();
    const key = keyFn(req) || 'unknown';
    void (async () => {
      let count: number;
      let resetAt: number;
      let sharedKeyHash: string | null = null;
      const windowStart = Math.floor(now / options.windowMs) * options.windowMs;
      if (options.sharedStore) {
        const shared = await consumeSharedLimit(name, key, now, options.windowMs);
        count = shared.count;
        resetAt = shared.resetAt;
        sharedKeyHash = shared.keyHash;
      } else {
        let entry = store.get(key);
        if (!entry || entry.resetAt <= now) {
          entry = { count: 0, resetAt: now + options.windowMs };
          store.set(key, entry);
        }
        // Opportunistic cleanup to bound memory in long-lived isolates.
        if (store.size > 5000) {
          for (const [k, v] of store) {
            if (v.resetAt <= now) store.delete(k);
          }
        }
        entry.count += 1;
        count = entry.count;
        resetAt = entry.resetAt;
      }
      const remaining = Math.max(0, options.limit - count);
      if (options.standardHeaders) {
        res.setHeader('RateLimit-Limit', String(options.limit));
        res.setHeader('RateLimit-Remaining', String(remaining));
        res.setHeader('RateLimit-Reset', String(Math.ceil(resetAt / 1000)));
      }
      if (count > options.limit) {
        const retryAfter = Math.max(1, Math.ceil((resetAt - now) / 1000));
        res.setHeader('Retry-After', String(retryAfter));
        res.status(429).json(options.message ?? { error: 'Too many requests', code: 'RATE_LIMITED' });
        return;
      }
      if (options.skipSuccessfulRequests) {
        res.on('finish', () => {
          if (res.statusCode < 400) {
            if (sharedKeyHash) {
              void undoSuccessfulSharedLimit(sharedKeyHash, windowStart).catch((error: unknown) => {
                console.error('[rate-limit] failed to release successful request count', {
                  limiter: name,
                  errorType: safeErrorType(error),
                });
              });
              return;
            }
            const cur = store.get(key);
            if (cur && cur.count > 0) cur.count -= 1;
          }
        });
      }
      next();
    })().catch(next);
  };
}

export function _resetSimpleRateLimitStoresForTests(): void {
  stores.clear();
  sharedRequests = 0;
}
