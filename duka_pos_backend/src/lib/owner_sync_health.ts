export const OWNER_SYNC_DOMAINS = [
  'catalogue',
  'staff',
  'sales',
  'sale_evidence',
  'financial_evidence',
  'customer_credit',
  'laybys',
  'exchanges',
  'shifts',
  'stock_cups',
  'returns',
  'receipts',
  'reordering',
  'stock_movements',
  'expenses_and_till_movements',
  'drawer_events',
  'operational_records',
  'incoming_payments',
  'encrypted_full_backup',
  'cost_pools',
  'owner_transactions',
  'business_context',
] as const;

export const OWNER_SYNC_SUCCESS_EVENT = 'owner_sync_success';
export const OWNER_SYNC_FAILURE_EVENT = 'owner_sync_failure';

export function ownerSyncRoute(domain: typeof OWNER_SYNC_DOMAINS[number]): string {
  return `/sync/${domain}`;
}
