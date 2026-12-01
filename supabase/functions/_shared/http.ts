// Small HTTP helpers and the rate limits (docs/pro-accounts-payments.md §8).

export const LIMITS = {
  entitlement: { max: 30, windowSeconds: 3600 },
  deleteAccount: { max: 3, windowSeconds: 86400 },
} as const;

/** How long an account pass is trusted offline (O6 recommendation: 14 days). */
export const ACCOUNT_PASS_SECONDS = 14 * 24 * 3600;

/** Largest request body we read. */
export const MAX_BODY_BYTES = 8 * 1024;

export const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

export function json(status: number, body: unknown): Response {
  if (status === 204) return new Response(null, { status, headers: CORS_HEADERS });
  return new Response(JSON.stringify(body), { status, headers: { ...CORS_HEADERS, 'content-type': 'application/json' } });
}

export function bearer(req: Request): string | null {
  const m = /^Bearer\s+(\S+)$/i.exec(req.headers.get('authorization') ?? '');
  return m ? m[1]! : null;
}

/** The JSON body, {} when empty, null when too big or not JSON. */
export async function readJson(req: Request): Promise<Record<string, unknown> | null> {
  const text = await req.text();
  if (new TextEncoder().encode(text).length > MAX_BODY_BYTES) return null;
  if (!text.trim()) return {};
  try {
    const v = JSON.parse(text);
    return v && typeof v === 'object' && !Array.isArray(v) ? v : null;
  } catch {
    return null;
  }
}
