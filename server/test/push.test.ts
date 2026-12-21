import assert from 'node:assert/strict';
import test from 'node:test';
import { generateKeyPairSync, verify } from 'node:crypto';
import { firebaseAccessToken, genericOrderMessage, sendOrderPush, validDeviceToken } from '../src/modules/notifications/push.js';
import { app } from '../src/app.js';
import { createNotificationRoutes } from '../src/modules/notifications/notification.routes.js';
import type { queryDatabase } from '../src/db/pool.js';
import type { CampusRole } from '../src/modules/auth/account.middleware.js';

test('device token validation and lockscreen payload do not expose order or user details', () => {
  assert.equal(validDeviceToken('valid-device_token:0123456789'), true);
  for (const token of [null, 42, 'short', 'x'.repeat(4097), 'device token with spaces', "token';DELETE FROM orders"]) assert.equal(validDeviceToken(token), false);
  assert.deepEqual(Object.keys(genericOrderMessage), ['title', 'body']);
  assert.equal(JSON.stringify(genericOrderMessage).includes('orderId'), false);
});
test('missing Firebase settings is an optional no-op without provider calls', async () => {
  let calls = 0;
  await sendOrderPush({}, 'order', async () => { calls++; return Response.json({}); });
  assert.equal(calls, 0);
});
test('Firebase OAuth assertion uses signed short-lived service-account JWT', async () => {
  const keys = generateKeyPairSync('rsa', { modulusLength: 2048 });
  const account = { client_email: 'fixture@example.test', private_key: keys.privateKey.export({ type: 'pkcs8', format: 'pem' }).toString() };
  const token = await firebaseAccessToken(account, async (url, init) => {
    assert.equal(url, 'https://oauth2.googleapis.com/token');
    const params = init!.body as URLSearchParams;
    const parts = params.get('assertion')!.split('.');
    assert.equal(verify('RSA-SHA256', Buffer.from(`${parts[0]}.${parts[1]}`), keys.publicKey, Buffer.from(parts[2]!, 'base64url')), true);
    const claim = JSON.parse(Buffer.from(parts[1]!, 'base64url').toString());
    assert.equal(claim.iss, account.client_email);
    assert.equal(claim.exp - claim.iat, 3600);
    assert.equal(claim.scope, 'https://www.googleapis.com/auth/firebase.messaging');
    return Response.json({ access_token: 'fixture-access' });
  });
  assert.equal(token, 'fixture-access');
});
test('production device registration/removal require authenticated campus access', async () => {
  for (const method of ['POST', 'DELETE']) {
    const response = await app.request('/api/v1/notifications/devices', { method, body: '{}' });
    assert.ok([401, 503].includes(response.status));
  }
});

const credentials = () => ({
  DATABASE_URL: 'fixture',
  FIREBASE_SERVICE_ACCOUNT_JSON: JSON.stringify({
    client_email: 'fixture@example.test', project_id: 'fixture-project',
    private_key: generateKeyPairSync('rsa', { modulusLength: 2048 }).privateKey.export({ type: 'pkcs8', format: 'pem' }).toString(),
  }),
});

test('only approved staff can rotate devices and the API derives ownership from the session', async () => {
  let role: CampusRole = 'staff';
  const writes: unknown[][] = [];
  const query: typeof queryDatabase = async (_db, _sql, params) => {
    writes.push(params ?? []);
    return { rows: [] };
  };
  const routes = createNotificationRoutes({
    query,
    authenticate: async (c,next) => { c.set('clerkUserId','staff-one'); await next(); },
    authorize: async (c,next) => {
      c.set('campusAccount',{ clerk_user_id:'staff-one', role, status:'active', display_name:null, supplier_id:null });
      await next();
    },
  });
  const env = credentials();
  const token = 'fixture-new-device-1234567890';
  const old = 'fixture-old-device-1234567890';
  const call = (method: string, previousToken = old) => routes.request('/devices', {
    method, body: JSON.stringify({ token, previousToken, clerkUserId: 'ignored' }),
    headers: { 'Content-Type':'application/json' },
  }, env);
  assert.equal((await call('POST','bad')).status, 400);
  assert.equal((await call('POST')).status, 200);
  assert.equal((await call('DELETE')).status, 200);
  role = 'supplier';
  assert.equal((await call('POST')).status, 403);
  role = 'administrator';
  assert.equal((await call('DELETE')).status, 403);
  assert.deepEqual(writes, [[token,'staff-one',old],[token,'staff-one']]);
});

test('FCM delivery keeps the lock screen generic and removes only unregistered devices', async () => {
  const removed: unknown[][] = [];
  const sent: string[] = [];
  const query: typeof queryDatabase = async <T>(_db:string, sql:string, params:unknown[] = []) => {
    if (sql.includes('DELETE FROM')) {
      removed.push(params);
      return {rows:[]};
    }
    assert.match(sql, /a.status = 'active' AND a.role = 'staff'/);
    assert.deepEqual(params,['private-order']);
    return {rows:['valid','gone','offline'].map(token=>({token,clerk_user_id:'private-owner'})) as T[]};
  };
  const request: typeof fetch = async (url,init) => {
    assert.equal(init?.redirect,'manual');
    if(String(url).includes('oauth2.googleapis.com')) return Response.json({access_token:'fake'});
    assert.equal(String(url),'https://fcm.googleapis.com/v1/projects/fixture-project/messages:send');
    const { message } = JSON.parse(init!.body as string);
    assert.deepEqual(message.notification,genericOrderMessage);
    assert.doesNotMatch(JSON.stringify(message),/private-owner|private-order/);
    sent.push(message.token);
    if(message.token === 'gone') return Response.json({error:{details:[{errorCode:'UNREGISTERED'}]}},{status:404});
    if(message.token === 'offline') return Response.json({error:{}},{status:503});
    return Response.json({name:'accepted'});
  };
  await assert.rejects(sendOrderPush(credentials(),'private-order',request,query),/device notifications failed/);
  assert.deepEqual(sent.sort(),['gone','offline','valid']);
  assert.deepEqual(removed,[['gone','private-owner']]);
});
