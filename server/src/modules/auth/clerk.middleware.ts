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
    const state = await clerkClient.authenticateRequest(
      context.req.raw,
      runtime.authorizedParties.length > 0
        ? { authorizedParties: runtime.authorizedParties }
        : undefined,
    );

    if (!state.isAuthenticated) {
      return context.json({ error: 'Unauthorized' }, 401);
    }

    const auth = state.toAuth();
    if (!auth.userId) {
      return context.json({ error: 'Unauthorized' }, 401);
    }

    context.set('clerkUserId', auth.userId);
    await next();
  } catch (error) {
    console.error('Clerk token verification failed', error);
    return context.json({ error: 'Unable to verify authentication' }, 401);
  }
};
