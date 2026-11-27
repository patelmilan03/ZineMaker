import { defineConfig } from 'vitest/config';

// Vite builds the web app; Vitest reuses the same config for tests.
export default defineConfig({
  test: {
    include: ['test/**/*.test.ts'],
    environment: 'node',
  },
});
