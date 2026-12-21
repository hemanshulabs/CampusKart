import 'dotenv/config';
import { neon } from '@neondatabase/serverless';
import { readFile } from 'node:fs/promises';

const mode = process.argv[2] ?? '--check';
if (!['--check', '--apply'].includes(mode)) throw new Error('Usage: node scripts/apply-integration-schema.mjs [--check|--apply]');
if (!process.env.DATABASE_URL) throw new Error('DATABASE_URL is required');
const sql = neon(process.env.DATABASE_URL);
if (mode === '--apply') {
  const base = await sql.query("SELECT to_regclass('public.payment_records') IS NOT NULL AS ready");
  if (!base[0].ready) throw new Error('Base payment schema is missing. Run npm run db:migrate first.');
  const schema = await readFile(new URL('../src/db/integrations.sql', import.meta.url), 'utf8');
  const claim = await readFile(new URL('../src/db/payment_claim.sql', import.meta.url), 'utf8');
  const statements = schema.split(/;\s*(?=\n|$)/).map((value) => value.trim()).filter(Boolean);
  await sql.transaction((txn) => [...statements.map((statement) => txn.query(statement)), txn.query(claim)]);
  console.log('Payment/push schema applied atomically; no accounts, orders or catalog records replaced.');
}
const rows = await sql.query(`SELECT
  to_regclass('public.push_devices') IS NOT NULL AS devices_ready,
  to_regclass('public.provider_payment_events') IS NOT NULL AS payment_events_ready,
  (SELECT count(*) = 2 FROM information_schema.columns WHERE table_schema = 'public'
    AND table_name = 'support_requests' AND column_name IN ('resolution', 'resolved_at')) AS support_ready,
  EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public'
    AND table_name = 'orders' AND column_name = 'pickup_date') AS pickup_ready,
  to_regprocedure('campus_place_order(text,text,text,text,text,text,text,date)') IS NOT NULL AS placement_ready,
  to_regprocedure('campus_claim_online_payment(text,text,text)') IS NOT NULL AS claim_ready,
  EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'payment_records' AND column_name = 'provider_order_id') AS payment_columns_ready`);
console.log(JSON.stringify(rows[0]));
if (Object.values(rows[0]).some((value) => value !== true)) throw new Error('Integration schema verification failed; apply the complete schema with npm run db:migrate');
