import 'dotenv/config';
import { serve } from '@hono/node-server';
import { app } from './app.js';
import { config } from './config/env.js';

const server = serve({ fetch: app.fetch, hostname: config.host, port: config.port }, (info) => {
  console.log(`CampusKart API listening on http://${info.address}:${info.port}`);
});

function shutdown(signal: string): void {
  console.log(`${signal} received; closing CampusKart API.`);
  server.close((error) => {
    if (error) {
      console.error('Failed to close the API server cleanly.', error);
      process.exitCode = 1;
    }
  });
}

process.once('SIGINT', () => shutdown('SIGINT'));
process.once('SIGTERM', () => shutdown('SIGTERM'));
