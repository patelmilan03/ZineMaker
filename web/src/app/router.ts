// URL routing (D16a). Path URLs, so links can be shared and the browser's
// Back button works. Cloudflare Pages serves index.html for
// the paths listed in public/_redirects and 404.html for the rest, so a new
// route needs a line there too.
//   /                         landing page
//   /library                  library (explore)
//   /new                      new zine
//   /zine/:id[?page=n]        editor
//   /zine/:id/preview[?page=n&from=editor]
//   /zine/:id/export[?from=editor|preview]

export type From = 'home' | 'editor' | 'preview';

export type Route =
  | { name: 'landing' }
  | { name: 'home' }
  | { name: 'new' }
  | { name: 'editor'; id: string; page?: number }
  | { name: 'preview'; id: string; page?: number; from?: From }
  | { name: 'export'; id: string; from?: From };

const FROMS: readonly From[] = ['home', 'editor', 'preview'];

function pageOf(q: URLSearchParams): number | undefined {
  const raw = q.get('page');
  if (!raw || !/^\d+$/.test(raw)) return undefined;
  const n = Number(raw);
  return n >= 1 ? n : undefined;
}

function fromOf(q: URLSearchParams): From | undefined {
  const raw = q.get('from');
  return FROMS.includes(raw as From) ? (raw as From) : undefined;
}

export function parseRoute(pathname: string, search: string): Route {
  const parts = pathname.split('/').filter(Boolean);
  const q = new URLSearchParams(search);
  if (parts.length === 0 || (parts.length === 1 && parts[0] === 'index.html')) return { name: 'landing' };
  if (parts.length === 1 && parts[0] === 'library') return { name: 'home' };
  if (parts.length === 1 && parts[0] === 'new') return { name: 'new' };
  if (parts[0] !== 'zine' || parts.length < 2 || parts.length > 3) return { name: 'landing' };
  let id: string;
  try {
    id = decodeURIComponent(parts[1]!);
  } catch {
    return { name: 'landing' };
  }
  const page = pageOf(q);
  const from = fromOf(q);
  if (parts.length === 2) return page ? { name: 'editor', id, page } : { name: 'editor', id };
  if (parts[2] === 'preview') {
    const r: Route = { name: 'preview', id };
    if (page) r.page = page;
    if (from) r.from = from;
    return r;
  }
  if (parts[2] === 'export') return from ? { name: 'export', id, from } : { name: 'export', id };
  return { name: 'landing' };
}

export function formatRoute(r: Route): string {
  if (r.name === 'landing') return '/';
  if (r.name === 'home') return '/library';
  if (r.name === 'new') return '/new';
  const base = `/zine/${encodeURIComponent(r.id)}`;
  const q = new URLSearchParams();
  if ((r.name === 'editor' || r.name === 'preview') && r.page) q.set('page', String(r.page));
  if ((r.name === 'preview' || r.name === 'export') && r.from) q.set('from', r.from);
  const path = r.name === 'editor' ? base : `${base}/${r.name}`;
  const qs = q.toString();
  return qs ? `${path}?${qs}` : path;
}
