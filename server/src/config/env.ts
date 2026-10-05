import type { RuntimeBindings } from '../types.js';

function readPort(value: string | undefined): number {
  const port = Number(value ?? 3000);
  if (!Number.isInteger(port) || port < 1 || port > 65535) {
    throw new Error('PORT must be an integer between 1 and 65535.');
  }
  return port;
}

export const config = {
  host: typeof process !== 'undefined' ? process.env.HOST ?? '127.0.0.1' : '127.0.0.1',
  port: readPort(typeof process !== 'undefined' ? process.env.PORT : undefined),
};

const nodeEnv = typeof process !== 'undefined' ? process.env : {};

export function clerkConfig(bindings: RuntimeBindings | undefined) {
  return {
    publishableKey: bindings?.CLERK_PUBLISHABLE_KEY ?? nodeEnv.CLERK_PUBLISHABLE_KEY,
    secretKey: bindings?.CLERK_SECRET_KEY ?? nodeEnv.CLERK_SECRET_KEY,
    jwtKey: bindings?.CLERK_JWT_KEY ?? nodeEnv.CLERK_JWT_KEY,
    authorizedParties: (bindings?.CLERK_AUTHORIZED_PARTIES ?? nodeEnv.CLERK_AUTHORIZED_PARTIES ?? '')
      .split(',')
      .map((party) => party.trim())
      .filter(Boolean),
  };
}
