import { describe, expect, it } from 'vitest';
import { redactPiiText } from '../lib/pii_redaction';

describe('PII redaction', () => {
  it('redacts email addresses, Kenyan phone numbers, and KRA PINs', () => {
    expect(redactPiiText(
      'Contact jane@example.com or +254 712 345 678; PIN A123456789B.',
    )).toBe('Contact [redacted] or [redacted]; PIN [redacted].');
  });

  it('preserves ordinary diagnostic text and handles empty values', () => {
    expect(redactPiiText('Database timeout on /sales')).toBe('Database timeout on /sales');
    expect(redactPiiText(null)).toBeNull();
  });
});
