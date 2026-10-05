import { Hono } from 'hono';
import { queryDatabase } from '../../db/pool.js';
import { runtimeValue } from '../../types.js';
import type { AppEnv } from '../../types.js';

export const healthRoutes = new Hono<AppEnv>().get('/', (context) => {
  context.header('Cache-Control', 'no-store');
  return context.json({
    status: 'ok',
    service: 'campuskart-api',
    checkedAt: new Date().toISOString(),
  });
});

healthRoutes.get('/ready', async (context) => {
  context.header('Cache-Control', 'no-store');
  const databaseUrl = runtimeValue(context.env, 'DATABASE_URL');
  if (!databaseUrl) {
    return context.json({
      status: 'not_ready',
      dependency: 'neon',
      checkedAt: new Date().toISOString(),
    }, 503);
  }

  try {
    await queryDatabase(databaseUrl, 'select 1');
    return context.json({
      status: 'ready',
      dependency: 'neon',
      checkedAt: new Date().toISOString(),
    });
  } catch (error) {
    console.error('Neon readiness check failed', error);
    return context.json({
      status: 'not_ready',
      dependency: 'neon',
      checkedAt: new Date().toISOString(),
    }, 503);
  }
});
