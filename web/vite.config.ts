import { fileURLToPath } from 'node:url';
import { defineConfig } from 'vitest/config';

// Repo root, for the e2e harness pages that read the frozen demo and the
// shared test images through Vite's /@fs/ (dev server only).
const repoRoot = fileURLToPath(new URL('..', import.meta.url)).split('\\').join('/').replace(/\/$/, '');

// Vite builds the web app; Vitest reuses the same config for tests.
export default defineConfig({
  define: { __ZM_REPO__: JSON.stringify(repoRoot) },
  server: { fs: { allow: [repoRoot] } },
  test: {
    include: ['test/**/*.test.ts'],
    environment: 'node',
  },
});
