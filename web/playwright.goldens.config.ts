import { defineConfig } from '@playwright/test';
import base from './playwright.config.ts';

// `npm run goldens`: writes shared/goldens/ for the Flutter print tests (F2).
export default defineConfig({ ...base, testDir: 'e2e-goldens', reporter: 'list' });
