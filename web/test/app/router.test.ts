// URL routing for the web app (M5, D16a).
import { describe, expect, it } from 'vitest';
import { formatRoute, parseRoute, type Route } from '../../src/app/router.ts';

describe('router', () => {
  const cases: Array<[string, Route]> = [
    ['/', { name: 'landing' }],
    ['/library', { name: 'home' }],
    ['/new', { name: 'new' }],
    ['/zine/z123', { name: 'editor', id: 'z123' }],
    ['/zine/z123?page=5', { name: 'editor', id: 'z123', page: 5 }],
    ['/zine/z123/preview', { name: 'preview', id: 'z123' }],
    ['/zine/z123/preview?page=4&from=editor', { name: 'preview', id: 'z123', page: 4, from: 'editor' }],
    ['/zine/z123/export?from=preview', { name: 'export', id: 'z123', from: 'preview' }],
  ];

  it.each(cases)('%s round-trips', (url, route) => {
    const u = new URL(url, 'https://example.test');
    expect(parseRoute(u.pathname, u.search)).toEqual(route);
    expect(formatRoute(route)).toBe(url);
  });

  it('unknown paths go home', () => {
    expect(parseRoute('/nope', '')).toEqual({ name: 'landing' });
    expect(parseRoute('/zine', '')).toEqual({ name: 'landing' });
    expect(parseRoute('/zine/a/b/c', '')).toEqual({ name: 'landing' });
  });

  it('a trailing slash and index.html are home', () => {
    expect(parseRoute('/index.html', '')).toEqual({ name: 'landing' });
    expect(parseRoute('/new/', '')).toEqual({ name: 'new' });
  });

  it('ignores bad page numbers and unknown "from" values', () => {
    expect(parseRoute('/zine/z1', '?page=abc')).toEqual({ name: 'editor', id: 'z1' });
    expect(parseRoute('/zine/z1', '?page=0')).toEqual({ name: 'editor', id: 'z1' });
    expect(parseRoute('/zine/z1/export', '?from=evil')).toEqual({ name: 'export', id: 'z1' });
  });

  it('encodes ids safely', () => {
    const r: Route = { name: 'editor', id: 'a b/c' };
    expect(formatRoute(r)).toBe('/zine/a%20b%2Fc');
    expect(parseRoute('/zine/a%20b%2Fc', '')).toEqual(r);
  });
});
