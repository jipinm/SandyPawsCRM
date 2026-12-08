import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import type { AddressInfo } from 'node:net';
import type { Server } from 'node:http';
import { app } from './app.js';
import { createAccessToken } from './shared/auth/accessToken.js';

let server: Server;
let baseUrl = '';

beforeAll(async () => {
  server = app.listen(0);
  await new Promise<void>((resolve) => server.once('listening', resolve));
  const address = server.address() as AddressInfo;
  baseUrl = `http://127.0.0.1:${address.port}`;
});

afterAll(async () => {
  await new Promise<void>((resolve, reject) => {
    server.close((error) => error ? reject(error) : resolve());
  });
});

describe('API authentication and response envelope', () => {
  it('wraps public health data in the standard success envelope', async () => {
    const response = await fetch(`${baseUrl}/api/health`);
    const body = await response.json();

    expect(response.status).toBe(200);
    expect(body).toMatchObject({
      status: 'success',
      responseCode: '000',
      responseMessage: expect.any(String),
      responseData: { status: 'ok' },
    });
  });

  it('returns a standardized 401 when refresh is requested without a session', async () => {
    const response = await fetch(`${baseUrl}/api/v1/auth/refresh`, { method: 'POST' });
    const body = await response.json();

    expect(response.status).toBe(401);
    expect(body).toMatchObject({
      status: 'failed',
      responseCode: '102',
      responseMessage: 'Session expired or invalid',
      responseData: '',
    });
  });

  it('returns a standard 401 for a protected request without a bearer token', async () => {
    const response = await fetch(`${baseUrl}/api/v1/auth/me`);
    const body = await response.json();

    expect(response.status).toBe(401);
    expect(body).toMatchObject({
      status: 'failed',
      responseCode: '102',
      responseMessage: 'Authentication required',
      responseData: '',
    });
  });

  it('returns a standard 401 for a tampered bearer token', async () => {
    const accessToken = createAccessToken({
      userId: 7,
      email: 'read-only-test@sandypaws.example',
      role: 'Supervisor',
      name: 'Read-only API test',
    });
    const [header, payload, signature] = accessToken.split('.');
    const alteredSignature = `${signature[0] === 'a' ? 'b' : 'a'}${signature.slice(1)}`;
    const response = await fetch(`${baseUrl}/api/v1/auth/me`, {
      headers: { Authorization: `Bearer ${header}.${payload}.${alteredSignature}` },
    });
    const body = await response.json();

    expect(response.status).toBe(401);
    expect(body.responseCode).toBe('102');
  });

  it('rejects invalid Pre-Booking payloads before database access', async () => {
    const accessToken = createAccessToken({
      userId: 7,
      email: 'read-only-test@sandypaws.example',
      role: 'Supervisor',
      name: 'Read-only API test',
    });
    const response = await fetch(`${baseUrl}/api/v1/prebookings`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${accessToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({}),
    });
    const body = await response.json();

    expect(response.status).toBe(422);
    expect(body).toMatchObject({
      status: 'failed',
      responseCode: '106',
      responseMessage: 'Validation failed',
      responseData: '',
    });
  });

  it('returns a standardized 400 for malformed JSON instead of an internal error', async () => {
    const response = await fetch(`${baseUrl}/api/v1/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: '{',
    });
    const body = await response.json();

    expect(response.status).toBe(400);
    expect(body).toMatchObject({
      status: 'failed',
      responseCode: '101',
      responseMessage: 'Malformed JSON request body',
      responseData: '',
    });
  });

  it('rejects request bodies over the configured 1 MiB limit with a standard 413', async () => {
    const response = await fetch(`${baseUrl}/api/v1/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: ' '.repeat(1024 * 1024 + 1),
    });
    const body = await response.json();

    expect(response.status).toBe(413);
    expect(body).toMatchObject({
      status: 'failed',
      responseCode: '109',
      responseMessage: 'Request body exceeds the 1 MiB limit',
      responseData: '',
    });
  });

  it('denies an Operations employee payment confirmation before touching SQL', async () => {
    const accessToken = createAccessToken({
      userId: 7,
      email: 'operations@sandypaws.example',
      role: 'Operations',
      name: 'Operations Tester',
    });
    const response = await fetch(`${baseUrl}/api/v1/postbookings/1/confirm-down-payment`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${accessToken}` },
    });
    const body = await response.json();

    expect(response.status).toBe(403);
    expect(body).toMatchObject({
      status: 'failed',
      responseCode: '103',
      responseData: '',
    });
  });

  it('returns standardized validation and rate-limit failures without caching login responses', async () => {
    const responses = [];
    for (let attempt = 0; attempt < 6; attempt += 1) {
      responses.push(await fetch(`${baseUrl}/api/v1/auth/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email: 'not-an-email', password: 'must-not-be-logged' }),
      }));
    }

    const validationResponse = responses.find((response) => response.status === 422);
    expect(validationResponse?.headers.get('Cache-Control')).toContain('no-store');
    const validationBody = await validationResponse!.json();
    expect(validationBody).toMatchObject({
      status: 'failed',
      responseCode: '106',
      responseMessage: 'Validation failed',
      responseData: '',
    });
    const limitedResponse = responses.find((response) => response.status === 429);
    expect(limitedResponse).toBeDefined();
    const limitedBody = await limitedResponse!.json();
    expect(limitedBody).toMatchObject({
      status: 'failed',
      responseCode: '107',
      responseData: '',
    });
  });
});
