import { z } from 'zod';
import { prisma } from '../lib/prisma';

const PAYHERO_BASE = process.env.PAYHERO_BASE_URL || 'https://backend.payhero.co.ke/api/v2';
const PAYHERO_TIMEOUT_MS = 15_000;

export type PayHeroChannelType = 'till' | 'paybill' | 'bank';

const paymentMethodKeyPrefix = 'billing_payment_method:';
const selectedPaymentMethodKey = 'billing_selected_payment_method_id';
const legacyKeys = [
  'billing_channel_type',
  'billing_channel_id',
  'billing_short_code',
  'billing_account_number',
] as const;

const platformPaymentMethodSchema = z.object({
  id: z.string().trim().min(1).max(64),
  label: z.string().trim().min(1).max(120),
  channelType: z.enum(['till', 'paybill', 'bank']),
  channelId: z.number().int().positive(),
  shortCode: z.string().regex(/^\d{5,12}$/),
  accountNumber: z.string().nullable(),
}).strict();

export type PlatformPaymentMethod = z.infer<typeof platformPaymentMethodSchema>;

export type PlatformPaymentMethodConfiguration = {
  paymentMethods: PlatformPaymentMethod[];
  selectedPaymentMethodId: string | null;
  provider: PlatformPaymentMethod | null;
};

function paymentMethodSettingUpserts(values: Record<string, string>) {
  return Object.entries(values).map(([key, value]) =>
    prisma.systemSettings.upsert({
      where: { key },
      update: { value },
      create: { key, value },
    }),
  );
}

function activePaymentMethodSettings(
  method: PlatformPaymentMethod,
): Record<string, string> {
  return {
    [selectedPaymentMethodKey]: method.id,
    billing_channel_type: method.channelType,
    billing_channel_id: String(method.channelId),
    billing_short_code: method.shortCode,
    billing_account_number: method.accountNumber ?? '',
  };
}

function parseStoredPaymentMethod(value: string): PlatformPaymentMethod {
  let decoded: unknown;
  try {
    decoded = JSON.parse(value);
  } catch (error) {
    throw new Error('Stored platform payment method is not valid JSON', {
      cause: error,
    });
  }
  return platformPaymentMethodSchema.parse(decoded);
}

export async function getPlatformPaymentMethodConfiguration(): Promise<PlatformPaymentMethodConfiguration> {
  const rows = await prisma.systemSettings.findMany({
    where: {
      OR: [
        { key: { startsWith: paymentMethodKeyPrefix } },
        { key: { in: [...legacyKeys, selectedPaymentMethodKey] } },
      ],
    },
  });
  const values = new Map(rows.map((row) => [row.key, row.value]));
  const paymentMethods = rows
    .filter((row) => row.key.startsWith(paymentMethodKeyPrefix))
    .map((row) => parseStoredPaymentMethod(row.value));

  if (paymentMethods.length === 0 && values.has('billing_channel_id')) {
    const channelId = Number(values.get('billing_channel_id'));
    if (!Number.isSafeInteger(channelId) || channelId <= 0) {
      throw new Error('Stored platform payment channel ID is invalid');
    }
    const channelType = values.get('billing_channel_type');
    const typeLabel = channelType === 'bank'
      ? 'Bank'
      : channelType === 'till'
        ? 'M-Pesa till'
        : 'M-Pesa paybill';
    paymentMethods.push(platformPaymentMethodSchema.parse({
      id: `legacy-${channelId}`,
      label: `${typeLabel} ${values.get('billing_short_code') ?? ''}`.trim(),
      channelType,
      channelId,
      shortCode: values.get('billing_short_code'),
      accountNumber: values.get('billing_account_number') || null,
    }));
  }

  paymentMethods.sort((left, right) =>
    left.label.localeCompare(right.label) || left.id.localeCompare(right.id),
  );

  const storedSelection = values.get(selectedPaymentMethodKey);
  if (storedSelection && !paymentMethods.some((method) => method.id === storedSelection)) {
    throw new Error('Selected platform payment method does not exist');
  }
  const selectedPaymentMethodId =
    storedSelection ?? paymentMethods[0]?.id ?? null;

  return {
    paymentMethods,
    selectedPaymentMethodId,
    provider:
      paymentMethods.find((method) => method.id === selectedPaymentMethodId) ??
      null,
  };
}

export async function addPlatformPaymentMethod(input: {
  label?: string;
  channelType: PayHeroChannelType;
  channelId: number;
  shortCode: string;
  accountNumber?: string;
}): Promise<{ added: boolean; method: PlatformPaymentMethod }> {
  const current = await getPlatformPaymentMethodConfiguration();
  const existing = current.paymentMethods.find(
    (method) => method.channelId === input.channelId,
  );
  if (existing) return { added: false, method: existing };

  const typeLabel = input.channelType === 'bank'
    ? 'Bank'
    : input.channelType === 'till'
      ? 'M-Pesa till'
      : 'M-Pesa paybill';
  const method = platformPaymentMethodSchema.parse({
    id: String(input.channelId),
    label: input.label?.trim() || `${typeLabel} ${input.shortCode}`,
    channelType: input.channelType,
    channelId: input.channelId,
    shortCode: input.shortCode,
    accountNumber: input.accountNumber ?? null,
  });
  const methodSettings = Object.fromEntries(
    [...current.paymentMethods, method].map((item) => [
      `${paymentMethodKeyPrefix}${item.id}`,
      JSON.stringify(item),
    ]),
  );
  await prisma.$transaction(paymentMethodSettingUpserts({
    ...methodSettings,
    ...activePaymentMethodSettings(current.provider ?? method),
  }));
  return { added: true, method };
}

export async function selectPlatformPaymentMethod(
  id: string,
): Promise<PlatformPaymentMethodConfiguration | null> {
  const current = await getPlatformPaymentMethodConfiguration();
  const method = current.paymentMethods.find((item) => item.id === id);
  if (!method) return null;

  await prisma.$transaction(
    paymentMethodSettingUpserts(activePaymentMethodSettings(method)),
  );
  return getPlatformPaymentMethodConfiguration();
}

export class PayHeroError extends Error {
  constructor(
    message: string,
    readonly statusCode?: number,
  ) {
    super(message);
    this.name = 'PayHeroError';
  }
}

function payHeroHeaders(): Record<string, string> {
  const configured = process.env.PAYHERO_AUTH_TOKEN?.trim();
  if (!configured) throw new PayHeroError('PAYHERO_AUTH_TOKEN not configured');
  const authorization = /^Basic\s+/i.test(configured)
    ? configured
    : `Basic ${configured}`;
  return {
    Authorization: authorization,
    'Content-Type': 'application/json',
  };
}

async function fetchWithTimeout(
  input: string,
  init: RequestInit,
  timeoutMs = PAYHERO_TIMEOUT_MS,
): Promise<Response> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    return await fetch(input, { ...init, signal: controller.signal });
  } catch (error) {
    throw new PayHeroError(
      error instanceof Error ? error.message : 'PayHero request failed',
    );
  } finally {
    clearTimeout(timer);
  }
}

/**
 * Finds or registers the merchant's destination using the platform's PayHero
 * account. Merchant-facing clients send only the Till/Paybill details; the
 * PayHero credential and account id never leave this backend.
 */
export async function registerPaymentChannel(params: {
  channelType: PayHeroChannelType;
  shortCode: string;
  accountNumber?: string;
  description?: string;
}): Promise<{ id: number; channelType: PayHeroChannelType; shortCode: string }> {
  const accountId = Number(process.env.PAYHERO_ACCOUNT_ID);
  if (!Number.isSafeInteger(accountId) || accountId <= 0) {
    throw new Error('PAYHERO_ACCOUNT_ID not configured');
  }
  const shortCode = params.shortCode.trim();
  const accountNumber = params.accountNumber?.trim() ?? '';
  const headers = payHeroHeaders();

  const existingResponse = await fetchWithTimeout(
    `${PAYHERO_BASE}/payment_channels?is_active=true`,
    { headers },
  );
  if (!existingResponse.ok) {
    throw new PayHeroError(
      `PayHero channel lookup failed (${existingResponse.status})`,
      existingResponse.status,
    );
  }
  const existing = (await existingResponse.json()) as { payment_channels?: unknown };
  const channels = Array.isArray(existing.payment_channels)
    ? existing.payment_channels
    : [];
  const match = channels.find((raw): raw is Record<string, unknown> => {
    if (!raw || typeof raw !== 'object') return false;
    const row = raw as Record<string, unknown>;
    return Number(row.account_id) === accountId &&
        row.channel_type === params.channelType &&
        String(row.short_code ?? '') === shortCode &&
        String(row.account_number ?? '') === accountNumber &&
        row.is_active === true;
  });
  if (match && Number.isSafeInteger(Number(match.id))) {
    return {
      id: Number(match.id),
      channelType: params.channelType,
      shortCode,
    };
  }

  const response = await fetchWithTimeout(`${PAYHERO_BASE}/payment_channels`, {
    method: 'POST',
    headers,
    body: JSON.stringify({
      channel_type: params.channelType,
      account_id: accountId,
      short_code: Number(shortCode),
      // PayHero requires this field for both channel types; Till collections
      // do not use an account number, so an empty string is intentional. Bank
      // channels use it as the destination account.
      account_number: accountNumber,
      description: params.description?.trim() || `SimpleSales ${params.channelType} ${shortCode}`,
    }),
  });
  const body = await response.json().catch(() => ({})) as Record<string, unknown>;
  const id = Number(body.id);
  if (!response.ok || !Number.isSafeInteger(id) || id <= 0) {
    throw new PayHeroError(`PayHero channel registration failed: ${response.status}`, response.status);
  }
  return { id, channelType: params.channelType, shortCode };
}

export async function initiateStkPush(params: {
  amount: number;
  phoneNumber: string;
  channelId: number;
  externalReference: string;
  customerName?: string;
  callbackUrl: string;
  credentialId?: string;
}) {
  const headers = payHeroHeaders();
  const res = await fetchWithTimeout(`${PAYHERO_BASE}/payments`, {
    method: 'POST',
    headers,
    body: JSON.stringify({
      amount: Math.round(params.amount),
      phone_number: params.phoneNumber,
      channel_id: params.channelId,
      provider: 'm-pesa',
      external_reference: params.externalReference,
      customer_name: params.customerName,
      callback_url: params.callbackUrl,
      ...(params.credentialId && { credential_id: params.credentialId }),
    }),
  });
  // PayHero's shape varies by deployment: the field arrives camelCased on some
  // accounts and snake_cased on others. Both spellings are checked before the
  // response is considered valid.
  const body = await res.json().catch(() => ({})) as Record<string, unknown>;
  if (!res.ok) {
    throw new PayHeroError(`PayHero STK push failed: ${res.status}`, res.status);
  }
  const checkoutRequestId = body?.CheckoutRequestID ?? body?.checkout_request_id;
  if (typeof checkoutRequestId !== 'string' || checkoutRequestId.length > 160) {
    throw new PayHeroError('PayHero response did not contain a valid checkout request ID');
  }
  return {
    raw: body,
    reference: params.externalReference,
    checkoutRequestId,
  };
}

export async function queryTransactionStatus(
  reference: string,
) {
  const headers = payHeroHeaders();
  const res = await fetchWithTimeout(`${PAYHERO_BASE}/transaction-status?reference=${encodeURIComponent(reference)}`, {
    headers,
  });
  const body = await res.json().catch(() => ({})) as Record<string, unknown>;
  if (!res.ok) {
    throw new PayHeroError(`PayHero status query failed: ${res.status}`, res.status);
  }
  return body;
}
