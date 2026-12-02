import { defineConfig, devices } from '@playwright/test';
import base from './playwright.config.ts';

// `npm run goldens`: writes shared/goldens/ for the Flutter print tests (F2).
// Own project list: the base projects' testMatch patterns don't cover e2e-goldens/.
export default defineConfig({
  ...base,
  testDir: 'e2e-goldens',
  reporter: 'list',
  projects: [{ name: 'goldens', use: { ...devices['Desktop Chrome'] } }],
});
