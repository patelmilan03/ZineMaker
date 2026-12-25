import fs from 'node:fs';
import { afterEach, expect, test, vi } from 'vitest';
import { ANALYTICS_HOST, analyticsBody, count, type AnalyticsEvent } from '../../src/app/analytics.ts';

afterEach(() => {
  vi.unstubAllEnvs();
  vi.unstubAllGlobals();
});

test('an export sends its format and file type, and nothing about the zine', () => {
  // A whole zine passed by mistake: only the named fields may leave.
  const sloppy = { name: 'zine exported', format: 'mini', file: 'pdf', title: 'My secret', pages: ['words'] } as AnalyticsEvent;
  const { distinct_id, ...body } = JSON.parse(analyticsBody('k', sloppy));
  expect(distinct_id).toMatch(/^[0-9a-f-]{36}$/);
  expect(body).toEqual({
    api_key: 'k',
    event: 'zine exported',
    properties: { platform: 'web', format: 'mini', file: 'pdf', $process_person_profile: false, $geoip_disable: true },
  });
});

test('two events cannot be linked to each other', () => {
  const id = () => JSON.parse(analyticsBody('k', { name: 'visit' })).distinct_id;
  expect(id()).not.toBe(id());
});

test('nothing is sent without a key', () => {
  const fetch = vi.fn(() => Promise.resolve());
  vi.stubGlobal('fetch', fetch);
  vi.stubEnv('VITE_POSTHOG_KEY', '');
  count({ name: 'visit' });
  expect(fetch).not.toHaveBeenCalled();
});

test('with a key, one request without cookies; a failure stays quiet', async () => {
  const fetch = vi.fn((_url: string, _init: RequestInit) => Promise.reject(new Error('offline')));
  vi.stubGlobal('fetch', fetch);
  vi.stubEnv('VITE_POSTHOG_KEY', 'k');
  count({ name: 'zine started' });
  await Promise.resolve();
  expect(fetch).toHaveBeenCalledTimes(1);
  expect(fetch.mock.calls[0]![0]).toBe(`${ANALYTICS_HOST}/i/v0/e/`);
  expect(fetch.mock.calls[0]![1].credentials).toBe('omit');
});

test('the site headers let the counts through', () => {
  const headers = fs.readFileSync(new URL('../../public/_headers', import.meta.url), 'utf8');
  const connect = /connect-src ([^;]*)/.exec(headers)?.[1]?.split(' ');
  expect(connect).toContain(ANALYTICS_HOST);
});
