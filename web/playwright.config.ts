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
  use: {
    ...devices['Desktop Chrome'],
    baseURL: `http://localhost:${PORT}`,
    // Unhinted fonts: canvas measureText then returns Courier Prime's true
    // fractional advance on every OS. Chromium on Linux otherwise rounds it
    // (0.6 em), which moves the frozen demo's line breaks (see harness/demo.ts).
    launchOptions: { args: ['--font-render-hinting=none'] },
  },
  projects: [{ name: 'chromium' }],
  webServer: {
    command: `npx vite --port ${PORT} --strictPort`,
    url: `http://localhost:${PORT}/e2e/ours.html`,
    reuseExistingServer: !process.env.CI,
    timeout: 60_000,
  },
});
