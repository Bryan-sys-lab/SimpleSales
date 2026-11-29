import { cloudflareTest } from '@cloudflare/vitest-plugin';
import { defineConfig } from 'vitest/config';

export default defineConfig({
  plugins: [
    cloudflareTest({
      wrangler: { configPath: './wrangler.jsonc' },
      miniflare: {
        vars: { ADMIN_APP_ORIGIN: 'https://admin.test' },
      },
    }),
  ],
  test: {
    include: ['worker-tests/**/*.test.ts'],
    testTimeout: 10000,
  },
});
