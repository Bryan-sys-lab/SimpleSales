import { describe, expect, it } from 'vitest';
import {
  parseStaffPinHash,
  STAFF_PIN_MIN_ITERATIONS,
  verifyStaffPinHash,
} from '../lib/auth_v2_crypto';

describe('staff PIN hash work-factor floor', () => {
  it('rejects legacy PBKDF2 hashes below the supported minimum', async () => {
    const weakHash = `pbkdf2$1$${Buffer.alloc(16, 1).toString('base64url')}$${Buffer.alloc(32).toString('base64url')}`;

    expect(STAFF_PIN_MIN_ITERATIONS).toBe(100_000);
    expect(parseStaffPinHash(weakHash)).toBeNull();
    expect(await verifyStaffPinHash('123456', weakHash)).toBe(false);
  });
});
