const MIN_AUTH_SECRET_BYTES = 32;

function assertStrongSecret(name: string, value: string | undefined): asserts value is string {
  if (!value) {
    throw new Error(`${name} must be configured`);
  }
  if (new TextEncoder().encode(value).length < MIN_AUTH_SECRET_BYTES) {
    throw new Error(`${name} must contain at least ${MIN_AUTH_SECRET_BYTES} bytes`);
  }
}

export function getAuthJwtSecret(): string {
  const secret = process.env.AUTH_JWT_SECRET;
  assertStrongSecret('AUTH_JWT_SECRET', secret);
  return secret;
}

export function getAuthJwtSecrets(): string[] {
  const current = getAuthJwtSecret();
  const previous = process.env.AUTH_JWT_SECRET_PREVIOUS;
  if (!previous) return [current];
  assertStrongSecret('AUTH_JWT_SECRET_PREVIOUS', previous);
  return [current, previous];
}
