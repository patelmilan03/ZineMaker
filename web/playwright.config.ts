import { defineConfig, devices } from '@playwright/test';

// M3 print goldens (D14): Chromium only, against the Vite dev server.
const PORT = 5174;

export default defineConfig({
  testDir: 'e2e',
  testMatch: '**/*.spec.ts',
  timeout: 180_000,
  fullyParallel: true,
  workers: process.env.CI ? 2 : 3,
  retries: 0,
  reporter: process.env.CI ? [['list'], ['html', { open: 'never' }]] : 'list',
  outputDir: 'test-results',
  use: { ...devices['Desktop Chrome'], baseURL: `http://localhost:${PORT}` },
  projects: [{ name: 'chromium', use: { ...devices['Desktop Chrome'] } }],
  webServer: {
    command: `npx vite --port ${PORT} --strictPort`,
    url: `http://localhost:${PORT}/e2e/ours.html`,
    reuseExistingServer: !process.env.CI,
    timeout: 60_000,
  },
});
