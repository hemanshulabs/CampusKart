import { queryDatabase } from '../../db/pool.js';
import { runtimeValue, type RuntimeBindings } from '../../types.js';

export function validDeviceToken(value: unknown): value is string {
  return typeof value === 'string' && value.length >= 20 && value.length <= 4096 && /^[A-Za-z0-9_:\-]+$/.test(value);
}
export function firebaseAccount(secret?: string) {
  if (!secret) return null;
  try {
    const account = JSON.parse(secret) as { project_id: string; client_email: string; private_key: string };
    if (typeof account.project_id !== 'string' || !/^[a-z0-9-]+$/.test(account.project_id)
      || typeof account.client_email !== 'string' || !account.client_email.includes('@')
      || typeof account.private_key !== 'string' || !account.private_key.startsWith('-----BEGIN PRIVATE KEY-----')) return null;
    return account;
  } catch { return null; }
}

export const genericOrderMessage = { title: 'CampusKart', body: 'There is an update to your order. Open CampusKart to view it.' };
const base64url = (bytes: Uint8Array) => btoa(String.fromCharCode(...bytes)).replaceAll('+', '-').replaceAll('/', '_').replaceAll('=', '');
const encoded = (value: unknown) => base64url(new TextEncoder().encode(JSON.stringify(value)));

export async function firebaseAccessToken(account: { client_email: string; private_key: string }, request: typeof fetch = fetch) {
  const now = Math.floor(Date.now() / 1000);
  const unsigned = `${encoded({ alg: 'RS256', typ: 'JWT' })}.${encoded({ iss: account.client_email, scope: 'https://www.googleapis.com/auth/firebase.messaging', aud: 'https://oauth2.googleapis.com/token', iat: now, exp: now + 3600 })}`;
  const pem = account.private_key.replace(/-----[^-]+-----|\s/g, '');
  const key = await crypto.subtle.importKey('pkcs8', Uint8Array.from(atob(pem), (char) => char.charCodeAt(0)), { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign']);
  const signature = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(unsigned));
  const response = await request('https://oauth2.googleapis.com/token', {
    method: 'POST', redirect: 'manual', headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion: `${unsigned}.${base64url(new Uint8Array(signature))}` }),
    signal: AbortSignal.timeout(10000),
  });
  if (!response.ok) throw new Error('Firebase authentication failed');
  const data = await response.json() as { access_token?: string };
  if (!data.access_token) throw new Error('Firebase access token missing');
  return data.access_token;
}

export async function sendOrderPush(env: RuntimeBindings | undefined, orderId: string, request: typeof fetch = fetch, query: typeof queryDatabase = queryDatabase) {
  const secret = runtimeValue(env, 'FIREBASE_SERVICE_ACCOUNT_JSON');
  const database = runtimeValue(env, 'DATABASE_URL');
  if (!secret || !database) return;
  const account = firebaseAccount(secret);
  if (!account) throw new Error('Invalid Firebase configuration');
  const devices = await query<{ token: string; clerk_user_id: string }>(database, `SELECT d.token, d.clerk_user_id FROM push_devices d
    JOIN orders o ON o.clerk_user_id = d.clerk_user_id JOIN campus_accounts a ON a.clerk_user_id = d.clerk_user_id
    WHERE o.id = $1 AND a.status = 'active' AND a.role = 'staff' ORDER BY d.updated_at DESC LIMIT 10`, [orderId]);
  if (!devices.rows.length) return;
  const token = await firebaseAccessToken(account, request);
  const outcomes = await Promise.allSettled(devices.rows.map(async (device) => {
    const response = await request(`https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`, {
      method: 'POST', redirect: 'manual', headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({ message: { token: device.token, notification: genericOrderMessage, android: { priority: 'normal' } } }),
      signal: AbortSignal.timeout(10000),
    });
    if (response.ok) return;
    const failure = await response.json() as { error?: { details?: Array<{ errorCode?: string }> } };
    if (failure.error?.details?.some((detail) => detail.errorCode === 'UNREGISTERED')) {
      await query(database, 'DELETE FROM push_devices WHERE token = $1 AND clerk_user_id = $2', [device.token, device.clerk_user_id]);
      return;
    }
    throw new Error('Firebase notification was not delivered');
  }));
  if (outcomes.some((outcome) => outcome.status === 'rejected')) {
    throw new Error('One or more device notifications failed');
  }
}
