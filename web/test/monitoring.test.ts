import { describe, expect, it } from 'vitest';
import type { ErrorEvent } from '@sentry/browser';
import { cleanMessage, cleanUrl, monitoringOptions, scrubEvent } from '../src/core/monitoring.ts';

describe('cleanMessage', () => {
  it.each([
    // What the browsers really say when JSON.parse fails on a zine.
    [`Unexpected token 'D', "Dear diary, it's me" is not valid JSON`, 'Unexpected token […] is not valid JSON'],
    ['JSON Parse error: Unexpected identifier "diary"', 'JSON Parse error: Unexpected identifier […]'],
    ["Cannot create property 'x' on string 'My summer'", 'Cannot create property […]'],
    ['Unexpected token "Dear\ndiary', 'Unexpected token […]'],
    ['Non-Error promise rejection captured with value: my diary', 'Non-Error promise rejection captured with value: […]'],
    ['bad image data:image/png;base64,AAAA end', 'bad image [link] end'],
    ['cannot read blob:https://x.test/123', 'cannot read [link]'],
    ['no room for beach-trip.HEIC', 'no room for [file]'],
    ['open failed /data/user/0/app/cache/beach', 'open failed [path]'],
    ['bad address milan@example.test', 'bad address [email]'],
    ['first line\nDear diary', 'first line'],
  ])('%s', (raw, clean) => {
    expect(cleanMessage(raw)).toBe(clean);
  });

  it('leaves an ordinary message alone', () => {
    expect(cleanMessage("IndexedDB didn't open and/or timed out")).toBe("IndexedDB didn't open and/or timed out");
  });

  it('limits the length', () => {
    expect(cleanMessage('x '.repeat(500)).length).toBeLessThanOrEqual(200);
  });
});

describe('cleanUrl', () => {
  it('drops the query, the fragment and the zine id', () => {
    expect(cleanUrl('https://x.test/zine/z_abc/export?from=editor#access_token=1')).toBe('https://x.test/zine/:id/export');
    expect(cleanUrl('https://x.test/assets/index-1.js')).toBe('https://x.test/assets/index-1.js');
  });
});

describe('scrubEvent', () => {
  it('keeps only what is on the list', () => {
    const event = {
      type: undefined,
      event_id: 'e1',
      release: '0.10.0',
      user: { id: 'u1', email: 'a@example.test', ip_address: '1.2.3.4' },
      request: {
        url: 'https://x.test/zine/z_1?page=2',
        cookies: { a: 'b' },
        headers: { 'User-Agent': 'Browser 1', Referer: 'https://x.test/secret' },
        data: 'secret',
        query_string: 'q=secret',
      },
      breadcrumbs: [{ message: 'secret' }],
      extra: { __serialized__: { title: 'secret' } },
      contexts: { culture: { timezone: 'secret' } },
      tags: { t: 'secret' },
      exception: {
        values: [{
          type: 'Error',
          value: 'oops "secret"',
          mechanism: { type: 'onerror', handled: false, data: { x: 'secret' } },
          stacktrace: { frames: [{ filename: 'https://x.test/assets/a.js', function: 'f', lineno: 1, colno: 2, vars: { x: 'secret' }, context_line: 'secret' }] },
        }],
      },
    } as unknown as ErrorEvent;
    const out = scrubEvent(event);
    expect(JSON.stringify(out)).not.toContain('secret');
    expect(out).toEqual({
      type: undefined,
      event_id: 'e1',
      release: '0.10.0',
      request: { url: 'https://x.test/zine/:id', headers: { 'User-Agent': 'Browser 1' } },
      exception: {
        values: [{
          type: 'Error',
          value: 'oops […]',
          mechanism: { type: 'onerror', handled: false },
          stacktrace: { frames: [{ filename: 'https://x.test/assets/a.js', function: 'f', lineno: 1, colno: 2 }] },
        }],
      },
    });
  });
});

describe('monitoringOptions', () => {
  it('turns off the IP address, sessions, breadcrumbs and locale', () => {
    const o = monitoringOptions('https://k@o1.ingest.sentry.io/1');
    expect(o.dataCollection?.userInfo).toBe(false);
    expect(o.defaultIntegrations).toBe(false);
    const names = (o.integrations as { name: string }[]).map((i) => i.name);
    expect(names).not.toContain('BrowserSession');
    expect(names).not.toContain('Breadcrumbs');
    expect(names).not.toContain('CultureContext');
    expect(o.beforeSend).toBe(scrubEvent);
  });
});
