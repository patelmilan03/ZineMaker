import fs from 'node:fs';
import { afterEach, expect, test, vi } from 'vitest';
import { ANALYTICS_HOST, analyticsBody, count, setUsageStatsAllowed, setUsageStatsTold, usageStatsAllowed, usageStatsAvailable, usageStatsUntold, type AnalyticsEvent } from '../../src/app/analytics.ts';

afterEach(() => {
  vi.unstubAllEnvs();
  vi.unstubAllGlobals();
});

/** A browser's storage, or one that refuses everything. */
function stubStorage(refuses = false): Map<string, string> {
  const saved = new Map<string, string>();
  const guard = () => {
    if (refuses) throw new Error('blocked');
  };
  vi.stubGlobal('localStorage', {
    getItem: (k: string) => (guard(), saved.get(k) ?? null),
    setItem: (k: string, v: string) => (guard(), void saved.set(k, v)),
    removeItem: (k: string) => (guard(), void saved.delete(k)),
  });
  return saved;
}

function stubFetch() {
  const fetch = vi.fn((_url: string, _init: RequestInit) => Promise.resolve());
  vi.stubGlobal('fetch', fetch);
  return { fetch, sent: () => fetch.mock.calls.map((c) => JSON.parse(c[1].body as string)) };
}

test('an export sends its format and file type, and nothing about the zine', () => {
  // A whole zine passed by mistake: only the named fields may leave.
  const sloppy = { name: 'zine exported', format: 'mini', file: 'pdf', title: 'My secret', pages: ['words'] } as AnalyticsEvent;
  expect(JSON.parse(analyticsBody('k', sloppy, 'some-id', new Date(0)))).toEqual({
    api_key: 'k',
    event: 'zine exported',
    distinct_id: 'some-id',
    timestamp: '1970-01-01T00:00:00.000Z',
    properties: { platform: 'web', format: 'mini', file: 'pdf', $process_person_profile: false, $geoip_disable: true },
  });
});

test('a screen sends its fixed name, never the zine it shows', () => {
  const sloppy = { name: 'screen', screen: 'editor', id: 'z123' } as AnalyticsEvent;
  const body = JSON.parse(analyticsBody('k', sloppy, 'some-id'));
  expect(body.event).toBe('$screen');
  expect(body.properties).toEqual({ platform: 'web', $screen_name: 'editor', $process_person_profile: false, $geoip_disable: true });
});

test('one browser keeps one random id, so its events can be joined up', () => {
  vi.stubEnv('VITE_POSTHOG_KEY', 'k');
  stubStorage();
  const { sent } = stubFetch();
  count({ name: 'visit' });
  count({ name: 'zine started' });
  const ids = sent().map((e) => e.distinct_id);
  expect(ids[0]).toMatch(/^[0-9a-f-]{36}$/);
  expect(ids[1]).toBe(ids[0]);
});

test('turning statistics off deletes the id and stops everything; on again starts a new id', () => {
  vi.stubEnv('VITE_POSTHOG_KEY', 'k');
  const saved = stubStorage();
  const { fetch, sent } = stubFetch();
  expect(usageStatsAllowed()).toBe(true); // on by default
  count({ name: 'visit' });
  const first = sent()[0].distinct_id;

  setUsageStatsAllowed(false);
  expect([...saved.values()]).not.toContain(first);
  count({ name: 'zine started' });
  expect(fetch).toHaveBeenCalledTimes(1);

  setUsageStatsAllowed(true);
  count({ name: 'visit' });
  expect(fetch).toHaveBeenCalledTimes(2);
  expect(sent()[1].distinct_id).not.toBe(first);
});

test('a browser that will not save still counts, and off holds until the page closes', () => {
  vi.stubEnv('VITE_POSTHOG_KEY', 'k');
  stubStorage(true);
  const { fetch, sent } = stubFetch();
  count({ name: 'visit' });
  count({ name: 'zine started' });
  expect(sent()[1].distinct_id).toBe(sent()[0].distinct_id);
  setUsageStatsAllowed(false);
  count({ name: 'visit' });
  expect(fetch).toHaveBeenCalledTimes(2);
  setUsageStatsAllowed(true);
});

test('the notice shows until it is answered, and never without a key or once statistics are off', () => {
  stubStorage();
  vi.stubEnv('VITE_POSTHOG_KEY', '');
  expect(usageStatsUntold()).toBe(false);
  vi.stubEnv('VITE_POSTHOG_KEY', 'k');
  expect(usageStatsUntold()).toBe(true);
  setUsageStatsAllowed(false);
  expect(usageStatsUntold()).toBe(false);
  setUsageStatsAllowed(true);
  setUsageStatsTold();
  expect(usageStatsUntold()).toBe(false);
});

test('nothing is sent or saved without a key', () => {
  const saved = stubStorage();
  const { fetch } = stubFetch();
  vi.stubEnv('VITE_POSTHOG_KEY', '');
  count({ name: 'visit' });
  expect(fetch).not.toHaveBeenCalled();
  expect(saved.size).toBe(0);
  expect(usageStatsAvailable()).toBe(false);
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
