import 'dotenv/config';
import { paymentConfiguration } from '../src/modules/payments/razorpay.js';

// Offline configuration check only. Do not print key identifiers or values.
let valid = true;
try {
  paymentConfiguration(process.env);
  console.log('Razorpay test key pair present.');
} catch {
  console.error('Missing or invalid RAZORPAY_KEY_ID (test mode) or RAZORPAY_KEY_SECRET.');
  valid = false;
}
const webhook = process.env.RAZORPAY_WEBHOOK_SECRET;
if (!webhook?.trim() || webhook === process.env.RAZORPAY_KEY_SECRET) {
  console.error('Set a separate RAZORPAY_WEBHOOK_SECRET.');
  valid = false;
}
if (!valid) process.exitCode = 1;
else console.log('Local test settings are present. Provider connectivity and webhook delivery are unverified.');
