import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import {
  addPlatformPaymentMethod,
  getPlatformPaymentMethodConfiguration,
  registerPaymentChannel,
  selectPlatformPaymentMethod,
} from '../services/payhero';
import { payheroReferenceFromCallback } from '../routes/payhero-callback';

const mocks = vi.hoisted(() => ({
  settings: [] as Array<{ key: string; value: string }>,
  findMany: vi.fn(),
  upsert: vi.fn(),
  transaction: vi.fn(),
}));

vi.mock('../lib/prisma', () => ({
  prisma: {
    systemSettings: {
      findMany: mocks.findMany,
      upsert: mocks.upsert,
    },
    $transaction: mocks.transaction,
  },
}));

describe('PayHero merchant channel integration', () => {
  beforeEach(() => {
    mocks.settings.length = 0;
    mocks.findMany.mockImplementation(async () =>
      mocks.settings.map((setting) => ({ ...setting })),
    );
    mocks.upsert.mockImplementation(async (args: {
      where: { key: string };
      update: { value: string };
      create: { key: string; value: string };
    }) => {
      const existing = mocks.settings.find(
        (setting) => setting.key === args.where.key,
      );
      if (existing) {
        existing.value = args.update.value;
        return { ...existing };
      }
      mocks.settings.push({ ...args.create });
      return { ...args.create };
    });
    mocks.transaction.mockImplementation(async (operations: Promise<unknown>[]) =>
      Promise.all(operations),
    );
  });

  afterEach(() => {
    vi.unstubAllGlobals();
    delete process.env.PAYHERO_AUTH_TOKEN;
    delete process.env.PAYHERO_ACCOUNT_ID;
  });

  it('reuses an active channel for the platform account', async () => {
    process.env.PAYHERO_AUTH_TOKEN = 'server-only-token';
    process.env.PAYHERO_ACCOUNT_ID = '42';
    const fetchMock = vi.fn().mockResolvedValue({
      ok: true,
      json: async () => ({
        payment_channels: [{
          id: 9,
          account_id: 42,
          channel_type: 'till',
          short_code: 12345,
          is_active: true,
        }],
      }),
    });
    vi.stubGlobal('fetch', fetchMock);

    await expect(registerPaymentChannel({
      channelType: 'till',
      shortCode: '12345',
    })).resolves.toEqual({ id: 9, channelType: 'till', shortCode: '12345' });
    expect(fetchMock).toHaveBeenCalledTimes(1);
  });

  it('registers a new channel using only the merchant destination', async () => {
    process.env.PAYHERO_AUTH_TOKEN = 'server-only-token';
    process.env.PAYHERO_ACCOUNT_ID = '42';
    const fetchMock = vi.fn()
      .mockResolvedValueOnce({ ok: true, json: async () => ({ payment_channels: [] }) })
      .mockResolvedValueOnce({ ok: true, status: 201, json: async () => ({ id: 10 }) });
    vi.stubGlobal('fetch', fetchMock);

    await expect(registerPaymentChannel({
      channelType: 'paybill',
      shortCode: '54321',
    })).resolves.toEqual({ id: 10, channelType: 'paybill', shortCode: '54321' });

    const request = fetchMock.mock.calls[1][1] as RequestInit;
    expect(JSON.parse(String(request.body))).toMatchObject({
      channel_type: 'paybill',
      account_id: 42,
      short_code: 54321,
      account_number: '',
    });
    expect((request.headers as Record<string, string>).Authorization)
      .toBe('Basic server-only-token');
  });

  it('registers a bank channel with its destination account', async () => {
    process.env.PAYHERO_AUTH_TOKEN = 'Basic server-only-token';
    process.env.PAYHERO_ACCOUNT_ID = '42';
    const fetchMock = vi.fn()
      .mockResolvedValueOnce({ ok: true, json: async () => ({ payment_channels: [] }) })
      .mockResolvedValueOnce({ ok: true, status: 201, json: async () => ({ id: 11 }) });
    vi.stubGlobal('fetch', fetchMock);

    await expect(registerPaymentChannel({
      channelType: 'bank',
      shortCode: '802200',
      accountNumber: '1234567890',
    })).resolves.toEqual({ id: 11, channelType: 'bank', shortCode: '802200' });

    const request = fetchMock.mock.calls[1][1] as RequestInit;
    expect(JSON.parse(String(request.body))).toMatchObject({
      channel_type: 'bank',
      short_code: 802200,
      account_number: '1234567890',
    });
    expect((request.headers as Record<string, string>).Authorization)
      .toBe('Basic server-only-token');
  });

  it('persists multiple payment methods and changes the active destination', async () => {
    await addPlatformPaymentMethod({
      label: 'Main till',
      channelType: 'till',
      channelId: 9,
      shortCode: '12345',
    });
    await addPlatformPaymentMethod({
      label: 'Backup paybill',
      channelType: 'paybill',
      channelId: 10,
      shortCode: '54321',
      accountNumber: '9876',
    });

    const saved = await getPlatformPaymentMethodConfiguration();
    expect(saved.paymentMethods.map((method) => method.label)).toEqual([
      'Backup paybill',
      'Main till',
    ]);
    expect(saved.selectedPaymentMethodId).toBe('9');

    const selected = await selectPlatformPaymentMethod('10');
    expect(selected?.provider?.label).toBe('Backup paybill');
    expect(
      mocks.settings.find((setting) => setting.key === 'billing_channel_id')
        ?.value,
    ).toBe('10');
  });

  it('keeps the existing destination when migrating to the saved-method list', async () => {
    mocks.settings.push(
      { key: 'billing_channel_type', value: 'till' },
      { key: 'billing_channel_id', value: '9' },
      { key: 'billing_short_code', value: '12345' },
      { key: 'billing_account_number', value: '' },
    );

    await addPlatformPaymentMethod({
      channelType: 'paybill',
      channelId: 10,
      shortCode: '54321',
    });

    const saved = await getPlatformPaymentMethodConfiguration();
    expect(saved.paymentMethods.map((method) => method.id)).toEqual([
      '10',
      'legacy-9',
    ]);
    expect(saved.selectedPaymentMethodId).toBe('legacy-9');
    expect(saved.provider?.shortCode).toBe('12345');
  });

  it('extracts the documented nested callback reference without trusting its status', () => {
    expect(payheroReferenceFromCallback({
      status: 'success',
      response: { ExternalReference: 'DUKA-12345678-1234-1234-1234-123456789abc' },
    })).toBe('DUKA-12345678-1234-1234-1234-123456789abc');
    expect(payheroReferenceFromCallback({ reference: 'DUKA-ref' })).toBe('DUKA-ref');
    expect(payheroReferenceFromCallback(null)).toBeUndefined();
  });
});
