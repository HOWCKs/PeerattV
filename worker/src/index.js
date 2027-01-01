const DEFAULT_TIMEOUT_MS = 10_000;

// Fixed allowlist: incoming request URLs are never used as upstream targets.
const ROUTES = new Map([
  ['/api/iptv/channels.json', 'https://iptv-org.github.io/api/channels.json'],
  ['/api/iptv/streams.json', 'https://iptv-org.github.io/api/streams.json'],
  ['/api/iptv/logos.json', 'https://iptv-org.github.io/api/logos.json'],
  ['/api/iptv/guides.json', 'https://iptv-org.github.io/api/guides.json'],
  ['/api/iptv/index.m3u', 'https://iptv-org.github.io/iptv/index.m3u'],
]);

function corsHeaders() {
  const headers = new Headers();
  headers.set('Access-Control-Allow-Origin', '*');
  headers.set('Access-Control-Allow-Methods', 'GET, OPTIONS');
  headers.set('Access-Control-Allow-Headers', 'Content-Type');
  headers.set('Access-Control-Max-Age', '86400');
  headers.set('X-Content-Type-Options', 'nosniff');
  headers.set('Referrer-Policy', 'no-referrer');
  return headers;
}

function jsonResponse(payload, status = 200) {
  const headers = corsHeaders();
  headers.set('Content-Type', 'application/json; charset=utf-8');
  headers.set('Cache-Control', 'no-store');
  return new Response(JSON.stringify(payload), { status, headers });
}

function withCors(response) {
  const headers = new Headers(response.headers);
  const cors = corsHeaders();
  cors.forEach((value, key) => headers.set(key, value));
  return new Response(response.body, {
    status: response.status,
    statusText: response.statusText,
    headers,
  });
}

function contentTypeFor(upstreamUrl) {
  return upstreamUrl.endsWith('.m3u')
    ? 'application/vnd.apple.mpegurl; charset=utf-8'
    : 'application/json; charset=utf-8';
}

async function proxyMetadata(request, upstreamUrl, env, ctx) {
  const cache = env.cache === undefined
    ? globalThis.caches?.default
    : env.cache;
  const cacheKey = new Request(upstreamUrl, { method: 'GET' });

  if (cache) {
    try {
      const cached = await cache.match(cacheKey);
      if (cached) return withCors(cached);
    } catch {
      // A cache failure must not prevent the metadata request.
    }
  }

  const fetcher = typeof env.fetch === 'function' ? env.fetch : globalThis.fetch;
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), DEFAULT_TIMEOUT_MS);
  let upstream;

  try {
    upstream = await fetcher(upstreamUrl, {
      headers: { Accept: contentTypeFor(upstreamUrl) },
      signal: controller.signal,
    });
  } catch {
    return jsonResponse({ error: 'Upstream metadata unavailable' }, 502);
  } finally {
    clearTimeout(timeout);
  }

  if (!upstream.ok) {
    return jsonResponse({ error: `Upstream returned HTTP ${upstream.status}` }, 502);
  }

  const headers = corsHeaders();
  headers.set(
    'Content-Type',
    upstream.headers.get('Content-Type') || contentTypeFor(upstreamUrl),
  );
  headers.set('Cache-Control', 'public, max-age=300');

  // Metadata and direct HLS URLs are passed through unchanged. There is no
  // video, playlist, or segment proxy in this Worker.
  const response = new Response(upstream.body, { status: 200, headers });

  if (cache) {
    const pending = Promise.resolve()
      .then(() => cache.put(cacheKey, response.clone()))
      .catch(() => {});
    if (typeof ctx?.waitUntil === 'function') {
      ctx.waitUntil(pending);
    } else {
      await pending;
    }
  }

  return response;
}

export default {
  async fetch(request, env = {}, ctx = {}) {
    const url = new URL(request.url);

    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: corsHeaders() });
    }

    if (request.method !== 'GET') {
      const headers = corsHeaders();
      headers.set('Allow', 'GET, OPTIONS');
      return new Response(JSON.stringify({ error: 'Method not allowed' }), {
        status: 405,
        headers,
      });
    }

    if (url.pathname === '/api/health') {
      return jsonResponse({
        ok: true,
        service: 'peerattv-worker',
        videoProxy: false,
      });
    }

    const upstreamUrl = ROUTES.get(url.pathname);
    if (!upstreamUrl) {
      return jsonResponse({ error: 'Not found' }, 404);
    }

    return proxyMetadata(request, upstreamUrl, env, ctx);
  },
};
