import { runtimeValue, type RuntimeBindings } from '../../types.js';

export class PaymentError extends Error {
  constructor(message: string, public status: 400 | 409 | 502 | 503 = 502) { super(message); }
}

export function paymentConfiguration(env: RuntimeBindings | undefined) {
  const keyId = runtimeValue(env, 'RAZORPAY_KEY_ID');
  const secret = runtimeValue(env, 'RAZORPAY_KEY_SECRET');
  // This college integration deliberately cannot charge real money.
  if (!keyId || !/^rzp_test_[A-Za-z0-9]+$/.test(keyId) || !secret?.trim()) {
    throw new PaymentError('Razorpay test payments are not configured. Refresh payment status before choosing a payment method.', 503);
  }
  return { keyId, secret };
}

export async function validSignature(message: string, signature: string, secret: string): Promise<boolean> {
  if (!/^[0-9a-f]{64}$/i.test(signature)) return false;
  const key = await crypto.subtle.importKey('raw', new TextEncoder().encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['verify']);
  const bytes = Uint8Array.from(signature.match(/../g)!, (hex) => Number.parseInt(hex, 16));
  return crypto.subtle.verify('HMAC', key, bytes, new TextEncoder().encode(message));
}

export async function razorpayRequest<T>(env: RuntimeBindings | undefined, path: string, body?: unknown, request: typeof fetch = fetch): Promise<T> {
  const { keyId, secret } = paymentConfiguration(env);
  let response: Response;
  try {
    response = await request(`https://api.razorpay.com/v1/${path}`, {
      // 'manual' avoids leaking Basic auth to redirect targets and works on
      // Cloudflare Workers compatibility dates before fetch_redirect_error.
      redirect: 'manual',
      method: body === undefined ? 'GET' : 'POST',
      headers: { Authorization: `Basic ${btoa(`${keyId}:${secret}`)}`, 'Content-Type': 'application/json' },
      ...(body === undefined ? {} : { body: JSON.stringify(body) }),
      signal: AbortSignal.timeout(15000),
    });
  } catch (error) {
    console.error(
      'Razorpay request failed:',
      error instanceof Error ? error.name : 'unknown',
      error instanceof Error ? error.message : '',
    );
    throw new PaymentError('Payment provider is unavailable. Check payment status before retrying.');
  }
  if (!response.ok) {
    console.error('Razorpay request returned HTTP', response.status, 'for', path);
    throw new PaymentError('Payment provider could not confirm this request. Please retry later.');
  }
  const data = await response.json().catch(() => null);
  if (!data || typeof data !== 'object') throw new PaymentError('Invalid response from payment provider.');
  return data as T;
}

export type ProviderPayment = { id: string; order_id: string; amount: number; currency: string; status: string; captured: boolean; amount_refunded?: number };
export function assertCaptured(payment: ProviderPayment, orderId: string, amount: number) {
  if (payment.order_id !== orderId || payment.amount !== amount || payment.currency !== 'INR') {
    throw new PaymentError('Payment does not match this order.', 400);
  }
  if (payment.status !== 'captured' || payment.captured !== true || (payment.amount_refunded ?? 0) !== 0) {
    throw new PaymentError('Payment is not captured yet. Refresh payment status shortly.', 409);
  }
}
