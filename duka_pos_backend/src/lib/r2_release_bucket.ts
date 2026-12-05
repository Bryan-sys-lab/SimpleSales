
type R2BucketBinding = {
  list: (options?: { prefix?: string; limit?: number; cursor?: string }) => Promise<{ objects: { key: string }[]; truncated: boolean; cursor?: string }>;
};

const globalForReleaseBucket = globalThis as typeof globalThis & { appReleaseBucket?: R2BucketBinding };

export function setAppReleaseBucketBinding(binding: R2BucketBinding | undefined): void {
  if (binding && !globalForReleaseBucket.appReleaseBucket) {
    globalForReleaseBucket.appReleaseBucket = binding;
  }
}

export function getAppReleaseBucketBinding(): R2BucketBinding | undefined {
  return globalForReleaseBucket.appReleaseBucket;
}

