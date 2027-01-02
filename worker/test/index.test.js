import test from 'node:test';
import assert from 'node:assert/strict';

import worker from '../src/index.js';

function request(path) {
  return new Request(`https://app.example${path}`);
}

function mockEnv(body, status = 200) {
  return {
    cache: null,
    fetch: async () => new Response(body, {
      status,
      headers: { 'Content-Type': 'application/json' },
    }),
  };
}

test('health reports a metadata-only Worker', async () => {
  const response = await worker.fetch(request('/api/health'), {}, {});
  assert.equal(response.status, 200);
  assert.equal(response.headers.get('access-control-allow-origin'), '*');
  assert.deepEqual(await response.json(), {
    ok: true,
    service: 'peerattv-worker',
    videoProxy: false,
  });
});

test('catalog routes use the fixed iptv-org upstream', async () => {
  let upstreamUrl;
  const env = {
    cache: null,
    fetch: async (url) => {
      upstreamUrl = url;
      return new Response('[{"id":"BR.test"}]', {
        headers: { 'Content-Type': 'application/json' },
      });
    },
  };

  const response = await worker.fetch(
    request('/api/iptv/channels.json'),
    env,
    {},
  );

  assert.equal(upstreamUrl, 'https://iptv-org.github.io/api/channels.json');
  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), [{ id: 'BR.test' }]);
});

test('direct HLS URLs are returned unchanged', async () => {
  const hls = 'https://cdn.example.com/live/channel.m3u8?token=abc';
  const env = mockEnv(JSON.stringify([{ channel: 'BR.test', url: hls }]));
  const response = await worker.fetch(
    request('/api/iptv/streams.json'),
    env,
    {},
  );

  assert.equal(response.status, 200);
  assert.match(await response.text(), new RegExp(hls.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')));
});

test('unknown routes and arbitrary proxy URLs are rejected', async () => {
  let called = false;
  const env = {
    cache: null,
    fetch: async () => {
      called = true;
      return new Response('[]');
    },
  };

  const response = await worker.fetch(
    request('/api/proxy?url=https://example.com/private'),
    env,
    {},
  );

  assert.equal(response.status, 404);
  assert.equal(called, false);
});

test('upstream failures become a safe JSON error', async () => {
  const response = await worker.fetch(
    request('/api/iptv/logos.json'),
    mockEnv('unavailable', 503),
    {},
  );

  assert.equal(response.status, 502);
  assert.deepEqual(await response.json(), {
    error: 'Upstream returned HTTP 503',
  });
});

test('CORS preflight does not call the upstream', async () => {
  let called = false;
  const env = {
    cache: null,
    fetch: async () => {
      called = true;
      return new Response('[]');
    },
  };
  const response = await worker.fetch(
    new Request('https://app.example/api/iptv/channels.json', {
      method: 'OPTIONS',
    }),
    env,
    {},
  );

  assert.equal(response.status, 204);
  assert.equal(response.headers.get('access-control-allow-origin'), '*');
  assert.equal(called, false);
});
