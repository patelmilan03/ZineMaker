// POST /api/v1/redeem  { key, deviceId }  ->  { pass, keyId, devicesUsed, maxDevices }
import { redeem, type Env } from '../../_lib/keys.ts';

interface Ctx {
  request: Request;
  env: Env;
}

const JSON_HEADERS = { 'content-type': 'application/json', 'cache-control': 'no-store' };

export async function onRequestPost({ request, env }: Ctx): Promise<Response> {
  const len = Number(request.headers.get('content-length') ?? '0');
  if (len > 2048) return new Response(JSON.stringify({ error: 'bad-request' }), { status: 413, headers: JSON_HEADERS });
  let body: unknown = null;
  try {
    body = await request.json();
  } catch {
    // falls through as a bad request
  }
  const who = request.headers.get('cf-connecting-ip') ?? 'unknown';
  const r = await redeem(env, body, who).catch(() => ({ ok: false as const, status: 500, error: 'server' as const }));
  if (r.ok) {
    return new Response(JSON.stringify({ pass: r.pass, keyId: r.keyId, devicesUsed: r.devicesUsed, maxDevices: r.maxDevices }), { headers: JSON_HEADERS });
  }
  return new Response(JSON.stringify({ error: r.error }), { status: r.status, headers: JSON_HEADERS });
}
