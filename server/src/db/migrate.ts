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

const placementFunction = await readFile(
  resolve(process.cwd(), 'src', 'db', 'order_placement.sql'),
  'utf8',
);
const integrations = await readFile(resolve(process.cwd(), 'src', 'db', 'integrations.sql'), 'utf8');
const integrationStatements = integrations.split(/;\s*(?=\n|$)/).map((value) => value.trim()).filter(Boolean);
const claimFunction = await readFile(resolve(process.cwd(), 'src', 'db', 'payment_claim.sql'), 'utf8');
const fulfillment = await readFile(resolve('src/db/fulfillment.sql'), 'utf8');
await sql.transaction((txn) => [
  ...statements.map((statement) => txn.query(statement)),
  txn.query(placementFunction),
  ...integrationStatements.map((statement) => txn.query(statement)),
  txn.query(claimFunction),
  txn.query(fulfillment),
]);

console.log(`CampusKart schema applied atomically: ${statements.length + integrationStatements.length} statements and order/payment functions.`);
