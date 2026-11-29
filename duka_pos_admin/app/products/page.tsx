'use client';

import { useCallback, useEffect, useState } from 'react';
import { fetchJson } from '@/lib/api';
import { ShellLayout } from '@/components/layout';
import { DataTable } from '@/components/data-table';
import { useAdminLiveRefresh } from '@/components/websocket-provider';

type InventoryVariant = {
  id: string;
  tenantId: string;
  productId: string;
  productName: string;
  category: string;
  name: string;
  sku: string;
  unit: string;
  sizeMl: number;
  sellPrice: number;
  costPrice: number;
  stockQty: number;
  reservedQty: number;
  reorderLevel: number;
  active: boolean;
  updatedAt: string;
};

type StockAdjustment = {
  id: string;
  tenantId: string;
  productId: string;
  productName: string;
  category: string;
  delta: number;
  createdAt: string;
};

type AggProduct = {
  key: string;
  name: string;
  category: string;
  shops: number;
  minPrice: number;
  maxPrice: number;
  totalStock: number;
};
type Coverage = {
  activeProducts: number;
  verifiedGtinProducts: number;
  itemKinds: Record<'good' | 'service' | 'fee' | 'unknown', number>;
  gpcMapping: Record<'mapped' | 'unmapped' | 'unknown' | 'notApplicable' | 'rejected', number>;
  unitMapping: Record<'mapped' | 'unmapped' | 'unknown' | 'notApplicable' | 'rejected', number>;
};
type InventoryCursors = { variants: string | null; adjustments: string | null };

const fmt = (n: number) => new Intl.NumberFormat('en-KE', { style: 'currency', currency: 'KES' }).format(n / 100);

export default function ProductsPage() {
  const [products, setProducts] = useState<AggProduct[]>([]);
  const [variants, setVariants] = useState<InventoryVariant[]>([]);
  const [adjustments, setAdjustments] = useState<StockAdjustment[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [coverage, setCoverage] = useState<Coverage | null>(null);
  const [nextCursors, setNextCursors] = useState<InventoryCursors>({ variants: null, adjustments: null });
  const [loadingMore, setLoadingMore] = useState<{ variants: boolean; adjustments: boolean }>({ variants: false, adjustments: false });

  const load = useCallback(async () => {
    setLoading(true);
    try {
      const [res, inventory] = await Promise.all([
        fetchJson<{ products: AggProduct[]; total: number; identityCoverage?: Coverage }>('/api/admin/products'),
        fetchJson<{ variants: InventoryVariant[]; adjustments: StockAdjustment[]; nextCursors: InventoryCursors }>('/api/admin/inventory-records?limit=100'),
      ]);
      setProducts(res.products);
      setCoverage(res.identityCoverage ?? null);
      setVariants(inventory.variants ?? []);
      setAdjustments(inventory.adjustments ?? []);
      setNextCursors(inventory.nextCursors ?? { variants: null, adjustments: null });
      setError(null);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load products');
    } finally {
      setLoading(false);
    }
  }, []);
  const loadMoreVariants = useCallback(async () => {
    const cursor = nextCursors.variants;
    if (!cursor || loadingMore.variants) return;
    setLoadingMore((current) => ({ ...current, variants: true }));
    try {
      const params = new URLSearchParams({ limit: '100', variantsCursor: cursor });
      const response = await fetchJson<{ variants: InventoryVariant[]; nextCursors: InventoryCursors }>(`/api/admin/inventory-records?${params}`);
      setVariants((current) => [...current, ...response.variants]);
      setNextCursors((current) => ({ ...current, variants: response.nextCursors.variants }));
      setError(null);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load more product variants');
    } finally {
      setLoadingMore((current) => ({ ...current, variants: false }));
    }
  }, [loadingMore.variants, nextCursors.variants]);
  const loadMoreAdjustments = useCallback(async () => {
    const cursor = nextCursors.adjustments;
    if (!cursor || loadingMore.adjustments) return;
    setLoadingMore((current) => ({ ...current, adjustments: true }));
    try {
      const params = new URLSearchParams({ limit: '100', adjustmentsCursor: cursor });
      const response = await fetchJson<{ adjustments: StockAdjustment[]; nextCursors: InventoryCursors }>(`/api/admin/inventory-records?${params}`);
      setAdjustments((current) => [...current, ...response.adjustments]);
      setNextCursors((current) => ({ ...current, adjustments: response.nextCursors.adjustments }));
      setError(null);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load more stock adjustments');
    } finally {
      setLoadingMore((current) => ({ ...current, adjustments: false }));
    }
  }, [loadingMore.adjustments, nextCursors.adjustments]);
  useAdminLiveRefresh(load, ['products']);
  useEffect(() => { void load(); }, [load]);

  return (
    <ShellLayout>
      <div className="space-y-6">
        <div>
          <h1 className="text-2xl font-semibold tracking-tight text-base-900">Products (aggregated)</h1>
          <p className="text-sm text-base-500">Deduplicated catalog across all shops. Counts show how many shops stock each item.</p>
        </div>
        {error && <div className="rounded-md border border-red-200 bg-red-50 p-4 text-sm text-red-800">{error}</div>}
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
          <div className="card p-4"><p className="text-xs font-medium text-base-500">Unique products</p><p className="text-lg font-semibold text-base-900">{loading ? '…' : products.length}</p></div>
          <div className="card p-4"><p className="text-xs font-medium text-base-500">Total shops stocking</p><p className="text-lg font-semibold text-base-900">{loading ? '…' : products.reduce((a, p) => a + p.shops, 0)}</p></div>
          <div className="card p-4"><p className="text-xs font-medium text-base-500">Total stock units</p><p className="text-lg font-semibold text-base-900">{loading ? '…' : products.reduce((a, p) => a + p.totalStock, 0)}</p></div>
        </div>
        <section aria-labelledby="identity-coverage-heading" className="space-y-3">
          <div>
            <h2 id="identity-coverage-heading" className="text-base font-semibold text-base-900">Identity and unit coverage</h2>
            <p className="text-sm text-base-500">Tenant-free counts across active catalogue records. Unmapped entries remain available for review.</p>
          </div>
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-4">
            <div className="card p-4"><p className="text-xs font-medium text-base-500">Goods / services / fees / unknown</p><p className="mt-2 text-sm tabular-nums">{loading ? '…' : coverage ? `${coverage.itemKinds.good} / ${coverage.itemKinds.service} / ${coverage.itemKinds.fee} / ${coverage.itemKinds.unknown}` : 'Unavailable'}</p></div>
            <div className="card p-4"><p className="text-xs font-medium text-base-500">Product taxonomy mapped</p><p className="mt-2 text-sm tabular-nums">{loading ? '…' : coverage ? `${coverage.gpcMapping.mapped} mapped · ${coverage.gpcMapping.unmapped} unmapped` : 'Unavailable'}</p></div>
            <div className="card p-4"><p className="text-xs font-medium text-base-500">External units mapped</p><p className="mt-2 text-sm tabular-nums">{loading ? '…' : coverage ? `${coverage.unitMapping.mapped} mapped · ${coverage.unitMapping.unmapped} unmapped` : 'Unavailable'}</p></div>
            <div className="card p-4"><p className="text-xs font-medium text-base-500">Valid supplier GTINs</p><p className="mt-2 text-sm tabular-nums">{loading ? '…' : coverage ? coverage.verifiedGtinProducts : 'Unavailable'}</p></div>
          </div>
        </section>
        <DataTable
          caption="Products across all shops"
          columns={[
            { key: 'name', label: 'Product', sortable: true },
            { key: 'category', label: 'Category', sortable: true },
            { key: 'shops', label: 'Shops stocking', sortable: true, align: 'right' },
            { key: 'priceRange', label: 'Price range', align: 'right' },
            { key: 'totalStock', label: 'Total stock', sortable: true, align: 'right' },
          ]}
          data={products}
          rowKey={(p) => p.key}
          renderCell={(row, key) => {
            if (key === 'name') return <span className="text-base-900 font-medium">{row.name}</span>;
            if (key === 'category') return <span className="text-base-600">{row.category}</span>;
            if (key === 'shops') return <span className="font-mono tabular-nums">{row.shops}</span>;
            if (key === 'priceRange') return <span className="font-mono tabular-nums text-base-600">{fmt(row.minPrice)} – {fmt(row.maxPrice)}</span>;
            if (key === 'totalStock') return <span className="font-mono tabular-nums">{row.totalStock}</span>;
            return null;
          }}
          emptyMessage={loading ? 'Loading products…' : 'No products found'}
        />
        <section className="card space-y-3 p-5" aria-labelledby="product-variants-heading">
          <div>
            <h2 id="product-variants-heading" className="text-sm font-semibold text-base-900">Product variants and stock</h2>
            <p className="text-xs text-base-500">Newest first, with older variants available on demand. Shop IDs are shown; staff and free-form notes are withheld.</p>
          </div>
          <DataTable
            caption="Product variants across shops"
            columns={[
              { key: 'tenantId', label: 'Shop ID', sortable: true },
              { key: 'productName', label: 'Product', sortable: true },
              { key: 'name', label: 'Variant', sortable: true },
              { key: 'sku', label: 'SKU' },
              { key: 'stockQty', label: 'Stock', sortable: true, align: 'right' },
              { key: 'reservedQty', label: 'Reserved', sortable: true, align: 'right' },
              { key: 'reorderLevel', label: 'Reorder at', sortable: true, align: 'right' },
              { key: 'sellPrice', label: 'Price', sortable: true, align: 'right' },
              { key: 'active', label: 'Status', sortable: true },
            ]}
            data={variants}
            rowKey={(variant) => variant.id}
            renderCell={(variant, key) => {
              if (key === 'tenantId') return <span className="font-mono">{variant.tenantId}</span>;
              if (key === 'productName') return <span>{variant.productName}</span>;
              if (key === 'name') return <span>{variant.name}</span>;
              if (key === 'sku') return <span className="font-mono">{variant.sku || '—'}</span>;
              if (key === 'stockQty') return <span>{variant.stockQty.toLocaleString()}</span>;
              if (key === 'reservedQty') return <span>{variant.reservedQty.toLocaleString()}</span>;
              if (key === 'reorderLevel') return <span>{variant.reorderLevel.toLocaleString()}</span>;
              if (key === 'sellPrice') return <span>{fmt(Math.round(variant.sellPrice * 100))}</span>;
              if (key === 'active') return <span className={`badge ${variant.active ? 'badge-none' : 'badge-low'}`}>{variant.active ? 'Active' : 'Inactive'}</span>;
              return null;
            }}
            emptyMessage={loading ? 'Loading product variants…' : 'No product variants'}
            hasMore={Boolean(nextCursors.variants)}
            loadingMore={loadingMore.variants}
            onLoadMore={() => void loadMoreVariants()}
            loadMoreLabel="Load more variants"
          />
        </section>
        <section className="card space-y-3 p-5" aria-labelledby="stock-adjustments-heading">
          <div>
            <h2 id="stock-adjustments-heading" className="text-sm font-semibold text-base-900">Stock adjustment history</h2>
            <p className="text-xs text-base-500">Newest first, with older adjustments available on demand. Free-form reasons and staff identifiers are withheld.</p>
          </div>
          <DataTable
            caption="Stock adjustments across shops"
            columns={[
              { key: 'createdAt', label: 'Date', sortable: true },
              { key: 'tenantId', label: 'Shop ID', sortable: true },
              { key: 'productName', label: 'Product', sortable: true },
              { key: 'category', label: 'Category', sortable: true },
              { key: 'delta', label: 'Quantity change', sortable: true, align: 'right' },
            ]}
            data={adjustments}
            rowKey={(adjustment) => adjustment.id}
            renderCell={(adjustment, key) => {
              if (key === 'createdAt') return <span>{new Date(adjustment.createdAt).toLocaleString()}</span>;
              if (key === 'tenantId') return <span className="font-mono">{adjustment.tenantId}</span>;
              if (key === 'productName') return <span>{adjustment.productName}</span>;
              if (key === 'category') return <span>{adjustment.category}</span>;
              if (key === 'delta') return <span>{adjustment.delta.toLocaleString()}</span>;
              return null;
            }}
            emptyMessage={loading ? 'Loading stock adjustments…' : 'No stock adjustments'}
            hasMore={Boolean(nextCursors.adjustments)}
            loadingMore={loadingMore.adjustments}
            onLoadMore={() => void loadMoreAdjustments()}
            loadMoreLabel="Load more adjustments"
          />
        </section>
      </div>
    </ShellLayout>
  );
}
