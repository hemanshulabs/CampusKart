import dotenv from 'dotenv';
import { neon } from '@neondatabase/serverless';

dotenv.config({ quiet: true });
if (!process.env.DATABASE_URL) throw new Error('DATABASE_URL is required');
const sql = neon(process.env.DATABASE_URL);
await sql.query('ALTER TABLE campus_accounts ADD COLUMN IF NOT EXISTS contact_email TEXT');
const rows = await sql.query(`SELECT column_name FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = 'campus_accounts' AND column_name = 'contact_email'`);
if (rows.length !== 1) throw new Error('Registration schema verification failed');
console.log('Registration schema applied and verified; existing accounts preserved.');
