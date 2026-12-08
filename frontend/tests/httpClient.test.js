import assert from 'node:assert/strict';
import { test } from 'node:test';
import { httpClient, setAccessToken, setAuthExpiredHandler } from '../src/shared/httpClient.js';

test('sends the in-memory access token as Bearer auth and unwraps the response envelope', async () => {
  const originalFetch = globalThis.fetch;
  setAccessToken('test-access-token');
  globalThis.fetch = async (url, options) => {
    assert.equal(url, '/api/v1/auth/me');
    assert.equal(options.headers.Authorization, 'Bearer test-access-token');
    return new Response(JSON.stringify({
      status: 'success',
      responseCode: '000',
      responseMessage: 'OK',
      responseData: { user: { userId: 7 } },
    }), { status: 200 });
  };

  try {
    assert.deepEqual(await httpClient.get('/auth/me'), { user: { userId: 7 } });
  } finally {
    setAccessToken(null);
    globalThis.fetch = originalFetch;
  }
});

test('reads the standardized failure message and clears memory token on 401', async () => {
  const originalFetch = globalThis.fetch;
  let expiredCount = 0;
  let requestCount = 0;
  setAuthExpiredHandler(() => { expiredCount += 1; });
  setAccessToken('expired-token');
  globalThis.fetch = async (url) => {
    requestCount += 1;
    return new Response(JSON.stringify({
      status: 'failed',
      responseCode: '102',
      responseMessage: url === '/api/v1/auth/refresh' ? 'Session expired or invalid' : 'Authentication required',
      responseData: '',
    }), { status: 401 });
  };

  try {
    await assert.rejects(httpClient.get('/auth/me'), (error) => {
      assert.equal(error.status, 401);
      assert.equal(error.responseCode, '102');
      assert.equal(error.message, 'Authentication required');
      return true;
    });
    assert.equal(expiredCount, 1);
    assert.equal(requestCount, 2);

    globalThis.fetch = async (_url, options) => {
      assert.equal(options.headers.Authorization, undefined);
      return new Response(JSON.stringify({
        status: 'failed',
        responseCode: '102',
        responseMessage: 'Authentication required',
        responseData: '',
      }), { status: 401 });
    };
    await assert.rejects(httpClient.get('/auth/me'));
    assert.equal(expiredCount, 1);
  } finally {
    setAccessToken(null);
    setAuthExpiredHandler(null);
    globalThis.fetch = originalFetch;
  }
});
