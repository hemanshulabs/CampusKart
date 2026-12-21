import 'dotenv/config';
import { readFile } from 'node:fs/promises';
import { createPrivateKey } from 'node:crypto';
import { firebaseAccount } from '../src/modules/notifications/push.js';

// Local structural checks only. Never print identifiers, keys or file contents.
const account = firebaseAccount(process.env.FIREBASE_SERVICE_ACCOUNT_JSON);
let ready = true;
try {
  if (!account || createPrivateKey(account.private_key).asymmetricKeyType !== 'rsa') throw new Error();
} catch {
  console.error('Missing or invalid FIREBASE_SERVICE_ACCOUNT_JSON in the server environment.');
  ready = false;
}
try {
  const file = new URL('../../android/app/google-services.json', import.meta.url);
  const android = JSON.parse(await readFile(file, 'utf8'));
  if (!android.project_info?.project_id || !android.client?.some((client: {
    client_info?: { android_client_info?: { package_name?: string } }
  }) => client.client_info?.android_client_info?.package_name === 'edu.kkwagh.campus_kart')) throw new Error();
  if (account && account.project_id !== android.project_info.project_id) {
    console.error('Android and the server target different Firebase projects.');
    ready = false;
  }
} catch {
  console.error('Missing or invalid android/app/google-services.json for the CampusKart package.');
  ready = false;
}
if (!ready) process.exitCode = 1;
else console.log('Local Firebase settings match. Provider access and device delivery are unverified.');
