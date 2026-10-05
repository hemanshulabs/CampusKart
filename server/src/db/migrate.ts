import 'dotenv/config';
import { neon } from '@neondatabase/serverless';
import { readFile } from 'node:fs/promises';
import { resolve } from 'node:path';

const databaseUrl = process.env.DATABASE_URL;
if (!databaseUrl) {
  throw new Error('DATABASE_URL is required to apply the CampusKart schema.');
}

const schemaPath = resolve(process.cwd(), 'src', 'db', 'schema.sql');
const schema = await readFile(schemaPath, 'utf8');
const statements = schema
  .split(/;\s*(?=\n|$)/)
  .map((statement) => statement.trim())
  .filter(Boolean);
const sql = neon(databaseUrl);

for (const statement of statements) {
  await sql.query(statement);
}

const placementFunction = await readFile(
  resolve(process.cwd(), 'src', 'db', 'order_placement.sql'),
  'utf8',
);
await sql.query(placementFunction);

console.log(`CampusKart schema applied: ${statements.length} statements and order placement function.`);
