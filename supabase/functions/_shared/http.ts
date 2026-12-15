// Deno HTTP wrapper: CORS limited to the app's origin(s), JSON in/out,
// body size cap, no caching.
import type { Req, Res } from './handlers.ts';

const DEFAULT_ORIGINS = 'https://ahmedmedhat-dotcom.github.io';
const MAX_BODY_CHARS = 8_000_000;

export function serve(handler: (req: Req) => Promise<Res>): void {
  const origins = (Deno.env.get('ALLOWED_ORIGINS') ?? DEFAULT_ORIGINS)
    .split(',').map((s) => s.trim()).filter(Boolean);

  Deno.serve(async (request: Request) => {
    const origin = request.headers.get('origin') ?? '';
    const headers: Record<string, string> = {
      'Access-Control-Allow-Origin': origins.includes(origin) ? origin : origins[0],
      'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
      'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
      'Access-Control-Max-Age': '600',
      'Vary': 'Origin',
      'Content-Type': 'application/json; charset=utf-8',
      'Cache-Control': 'no-store',
      'X-Content-Type-Options': 'nosniff',
      'Referrer-Policy': 'no-referrer',
    };
    const reply = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers });
    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers });

    let body: unknown = null;
    if (request.method === 'POST') {
      const text = await request.text();
      if (text.length > MAX_BODY_CHARS) return reply(413, { error: 'request too large' });
      try {
        body = text ? JSON.parse(text) : null;
      } catch {
        return reply(400, { error: 'invalid JSON' });
      }
    }
    const res = await handler({
      method: request.method,
      url: request.url,
      header: (n) => request.headers.get(n),
      body,
    });
    return reply(res.status, res.body);
  });
}
