import { createClerkClient } from '@clerk/backend';
import type { MiddlewareHandler } from 'hono';
import { clerkConfig } from '../../config/env.js';
import type { AppEnv } from '../../types.js';

export const requireClerkSession: MiddlewareHandler<AppEnv> = async (
  context,
  next,
) => {
  const runtime = clerkConfig(context.env);
  if (
    !runtime.secretKey ||
    !runtime.publishableKey
  ) {
    return context.json({ error: 'Authentication is not configured' }, 503);
  }

  try {
    const clerkClient = createClerkClient({
      secretKey: runtime.secretKey,
      publishableKey: runtime.publishableKey,
      ...(runtime.jwtKey ? { jwtKey: runtime.jwtKey } : {}),
    });
    // Clerk's native development sessions can omit azp. Only allow this
    // for bearer-only requests outside production, after SDK verification.
    const nativeDemo = runtime.publishableKey.startsWith('pk_test_') &&
      context.env?.APP_ENVIRONMENT !== 'production' &&
      /^Bearer \S+$/i.test(context.req.header('Authorization') ?? '') &&
      !context.req.raw.headers.has('Origin') && !context.req.raw.headers.has('Cookie');
    const state = await clerkClient.authenticateRequest(
      context.req.raw,
      !nativeDemo && runtime.authorizedParties.length > 0
        ? { authorizedParties: runtime.authorizedParties }
        : undefined,
    );

    if (!state.isAuthenticated) {
      return context.json({ error: 'Unauthorized' }, 401);
    }

    const auth = state.toAuth();
    const party = auth.sessionClaims?.azp;
    if (!auth.userId || (nativeDemo && runtime.authorizedParties.length > 0 &&
      party !== undefined && !runtime.authorizedParties.includes(party))) {
      return context.json({ error: 'Unauthorized' }, 401);
    }

    context.set('clerkUserId', auth.userId);
    await next();
  } catch (error) {
    console.error('Clerk token verification failed', error);
    return context.json({ error: 'Unable to verify authentication' }, 401);
  }
};
