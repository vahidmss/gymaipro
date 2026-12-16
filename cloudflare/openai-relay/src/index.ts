/**
 * Hardened OpenAI Relay on Cloudflare Workers (server-to-server only).
 * NestJS backend calls POST /v1/chat/completions with X-Relay-Secret; Worker forwards to api.openai.com.
 *
 * Cloudflare Secrets / Vars:
 *   - OPENAI_API_KEY (required secret)
 *   - RELAY_SECRET (required secret)
 *   - ALLOWED_MODELS (optional comma-separated allowlist, defaults to gpt-4o-mini,gpt-4o)
 *   - ALLOWED_BACKEND_IPS (optional comma-separated egress IP allowlist)
 */

const MAX_BODY_BYTES = 250_000;
const MAX_OUTPUT_TOKENS = 8_192;
const UPSTREAM_TIMEOUT_MS = 85_000;

async function constantTimeEqual(a: string, b: string): Promise<boolean> {
  const enc = new TextEncoder();
  const [ha, hb] = await Promise.all([
    crypto.subtle.digest('SHA-256', enc.encode(a)),
    crypto.subtle.digest('SHA-256', enc.encode(b)),
  ]);
  const ba = new Uint8Array(ha);
  const bb = new Uint8Array(hb);
  if (ba.length !== bb.length) return false;
  let diff = 0;
  for (let i = 0; i < ba.length; i++) {
    diff |= ba[i] ^ bb[i];
  }
  return diff === 0;
}

function jsonResponse(payload: unknown, status: number): Response {
  return new Response(JSON.stringify(payload), {
    status,
    headers: {
      'Content-Type': 'application/json',
      'X-Content-Type-Options': 'nosniff',
      'Cache-Control': 'no-store',
    },
  });
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    if (request.method !== 'POST') {
      return jsonResponse({ error: { message: 'method-not-allowed' } }, 405);
    }

    const url = new URL(request.url);
    if (url.pathname !== '/v1/chat/completions' && url.pathname !== '/') {
      return jsonResponse({ error: { message: 'endpoint-not-allowed' } }, 404);
    }

    const relaySecret = env.RELAY_SECRET?.trim();
    const apiKey = env.OPENAI_API_KEY?.trim();
    if (!relaySecret || !apiKey) {
      return jsonResponse({ error: { message: 'Worker secrets not configured' } }, 500);
    }

    const allowedIps = (env.ALLOWED_BACKEND_IPS || '')
      .split(',')
      .map((s) => s.trim())
      .filter(Boolean);
    if (allowedIps.length > 0) {
      const clientIp = request.headers.get('CF-Connecting-IP')?.trim() || '';
      if (!allowedIps.includes(clientIp)) {
        return jsonResponse({ error: { message: 'Forbidden origin IP' } }, 403);
      }
    }

    const incoming = request.headers.get('X-Relay-Secret')?.trim() || '';
    if (!incoming || !(await constantTimeEqual(incoming, relaySecret))) {
      return jsonResponse({ error: { message: 'Unauthorized' } }, 401);
    }

    const rawBody = await request.text();
    if (!rawBody || new TextEncoder().encode(rawBody).byteLength > MAX_BODY_BYTES) {
      return jsonResponse({ error: { message: 'Payload too large or empty' } }, 413);
    }

    let parsed: Record<string, any>;
    try {
      parsed = JSON.parse(rawBody);
    } catch {
      return jsonResponse({ error: { message: 'Invalid JSON payload' } }, 400);
    }

    const allowedModels = (env.ALLOWED_MODELS || 'gpt-4o-mini,gpt-4o')
      .split(',')
      .map((m) => m.trim())
      .filter(Boolean);
    if (typeof parsed.model !== 'string' || !allowedModels.includes(parsed.model)) {
      return jsonResponse({ error: { message: 'Model not allowed' } }, 400);
    }

    const requestedMax = parsed.max_completion_tokens ?? parsed.max_tokens;
    if (requestedMax != null && (!Number.isInteger(requestedMax) || requestedMax < 1 || requestedMax > MAX_OUTPUT_TOKENS)) {
      return jsonResponse({ error: { message: 'Invalid max_completion_tokens' } }, 400);
    }
    if (parsed.stream === true) {
      return jsonResponse({ error: { message: 'Streaming is disabled on relay' } }, 400);
    }

    try {
      const openaiRes = await fetch('https://api.openai.com/v1/chat/completions', {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${apiKey}`,
          'Content-Type': 'application/json',
        },
        body: rawBody,
        signal: AbortSignal.timeout(UPSTREAM_TIMEOUT_MS),
      });

      return new Response(openaiRes.body, {
        status: openaiRes.status,
        headers: {
          'Content-Type': openaiRes.headers.get('Content-Type') ?? 'application/json',
          'X-Content-Type-Options': 'nosniff',
          'Cache-Control': 'no-store',
        },
      });
    } catch {
      return jsonResponse({ error: { message: 'Upstream OpenAI timeout or network error' } }, 502);
    }
  },
};

interface Env {
  OPENAI_API_KEY: string;
  RELAY_SECRET: string;
  ALLOWED_MODELS?: string;
  ALLOWED_BACKEND_IPS?: string;
}
