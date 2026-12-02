import { defineConfig, devices } from '@playwright/test';

// Chromium against the Vite dev server.
//   chromium     M3 print goldens (D14): our PDFs vs the frozen demo
//   app-desktop  M5 app flows at desktop size (D16)
//   app-phone    M5 app flows at phone size (touch, Pixel 7)
//   app-prod     M5 app flows on the production build (vite preview with the
//                Cloudflare headers from public/_headers, so the CSP is tested)
const PORT = Number(process.env.ZM_PORT || 5174); // ZM_PORT: reuse a dev server already running
const PROD_PORT = 5176;

// Unhinted fonts: canvas measureText then returns Courier Prime's true
// fractional advance on every OS. Chromium on Linux otherwise rounds it
// (0.6 em), which moves the frozen demo's line breaks (see harness/demo.ts).
const launchOptions = { args: ['--font-render-hinting=none'] };

export default defineConfig({
  testDir: 'e2e',
  timeout: 180_000,
  fullyParallel: true,
  workers: process.env.CI ? 2 : 3,
  retries: 0,
  reporter: process.env.CI ? [['list'], ['html', { open: 'never' }]] : 'list',
  outputDir: 'test-results',
  use: {
    baseURL: `http://localhost:${PORT}`,
    launchOptions,
  },
  projects: [
    { name: 'chromium', testMatch: 'print.spec.ts', use: { ...devices['Desktop Chrome'] } },
    { name: 'app-desktop', testMatch: 'app/**/*.spec.ts', use: { ...devices['Desktop Chrome'], viewport: { width: 1280, height: 800 }, acceptDownloads: true } },
    { name: 'app-phone', testMatch: 'app/**/*.spec.ts', use: { ...devices['Pixel 7'], acceptDownloads: true } },
    {
      name: 'app-prod',
      testMatch: ['app/flows.spec.ts', 'app/signin.spec.ts'],
      use: { ...devices['Desktop Chrome'], baseURL: `http://localhost:${PROD_PORT}`, acceptDownloads: true },
    },
  ],
  webServer: [
    {
      command: `npx vite --port ${PORT} --strictPort`,
      url: `http://localhost:${PORT}/e2e/ours.html`,
      reuseExistingServer: !process.env.CI,
      timeout: 60_000,
    },
    {
      command: `npx vite build && npx vite preview --port ${PROD_PORT} --strictPort`,
      url: `http://localhost:${PROD_PORT}/`,
      reuseExistingServer: !process.env.CI,
      timeout: 120_000,
    },
  ],
});
