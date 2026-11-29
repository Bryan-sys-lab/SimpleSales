const emailPattern = /\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}\b/gi;
const kenyaPhonePattern = /(?<!\d)(?:\+?254|0)[ -]?(?:1|7)(?:[ -]?\d){8}(?!\d)/g;
const kraPinPattern = /\b[A-Z]\d{9}[A-Z]\b/gi;

export function redactPiiText(value: string | null | undefined): string | null {
  if (!value) return null;
  return value
    .replace(emailPattern, '[redacted]')
    .replace(kenyaPhonePattern, '[redacted]')
    .replace(kraPinPattern, '[redacted]');
}
