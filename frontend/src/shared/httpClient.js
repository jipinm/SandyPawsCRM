export class HttpError extends Error {
  constructor(status, message, responseCode = '') {
    super(message);
    this.name = 'HttpError';
    this.status = status;
    this.responseCode = responseCode;
  }
}

let accessToken = null;
let onAuthExpired = null;
let refreshPromise = null;
let renewalTimer = null;
let authExpiredSignaled = false;

export const setAccessToken = (token) => {
  accessToken = token || null;
  if (token) authExpiredSignaled = false;
  if (renewalTimer) {
    clearTimeout(renewalTimer);
    renewalTimer = null;
  }
  if (!token) return;
  try {
    const payload = JSON.parse(atob(token.split('.')[1].replace(/-/g, '+').replace(/_/g, '/')));
    const expiresAtMs = Number(payload.exp) * 1000;
    const renewalAtMs = expiresAtMs - 2 * 60 * 1000;
    const delay = Math.max(0, renewalAtMs - Date.now());
    renewalTimer = setTimeout(() => {
      void renewAccessToken().catch(() => {});
    }, delay);
  } catch {
    // Invalid token shape is handled by the backend on the next request.
  }
};

export const setAuthExpiredHandler = (handler) => {
  onAuthExpired = handler;
};

export async function renewAccessToken() {
  if (refreshPromise) return refreshPromise;
  refreshPromise = (async () => {
    const response = await fetch('/api/v1/auth/refresh', {
      method: 'POST',
      credentials: 'include',
      headers: { 'Content-Type': 'application/json' },
      body: '{}',
    });
    let data;
    try {
      data = await response.json();
    } catch {
      throw new HttpError(response.status, 'Unable to renew the session.');
    }
    if (!response.ok || data?.status !== 'success') {
      throw new HttpError(response.status, data?.responseMessage ?? 'Unable to renew the session.', data?.responseCode);
    }
    setAccessToken(data.responseData.access_token);
    return data.responseData;
  })();
  try {
    return await refreshPromise;
  } finally {
    refreshPromise = null;
  }
}

async function request(path, options = {}, allowRenewal = true) {
  const response = await fetch(`/api/v1${path}`, {
    ...options,
    credentials: 'include',
    headers: {
      'Content-Type': 'application/json',
      ...(accessToken ? { Authorization: `Bearer ${accessToken}` } : {}),
      ...(options.headers ?? {}),
    },
  });
  let data;
  try {
    data = await response.json();
  } catch {
    throw new Error(response.ok ? 'The API returned an invalid response.' : `Request failed (${response.status}).`);
  }
  if (!response.ok) {
    if (response.status === 401 && allowRenewal && path !== '/auth/refresh' && path !== '/auth/logout') {
      try {
        await renewAccessToken();
        return request(path, options, false);
      } catch {
        accessToken = null;
        if (renewalTimer) clearTimeout(renewalTimer);
        renewalTimer = null;
        if (!authExpiredSignaled) {
          authExpiredSignaled = true;
          onAuthExpired?.();
        }
      }
    }
    const message = data?.responseMessage ?? `Request failed (${response.status}).`;
    throw new HttpError(response.status, message, data?.responseCode);
  }
  if (data?.status !== 'success' || !data.responseData || typeof data.responseData !== 'object') {
    throw new Error('The API returned an invalid response envelope.');
  }
  return data.responseData;
}

export const httpClient = {
  get: (path) => request(path),
  post: (path, body) => request(path, { method: 'POST', body: JSON.stringify(body) }),
  patch: (path, body) => request(path, { method: 'PATCH', body: JSON.stringify(body) }),
  put: (path, body) => request(path, { method: 'PUT', body: JSON.stringify(body) }),
};
