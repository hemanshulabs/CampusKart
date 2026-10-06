import { randomUUID } from 'node:crypto';
import dotenv from 'dotenv';
import { neon } from '@neondatabase/serverless';

dotenv.config({ quiet: true });
const [mode, staffId, adminId, supplierUserId] = process.argv.slice(2);
const ids = [staffId, adminId, supplierUserId];
if (!['--check', '--apply'].includes(mode) || ids.some((id) => !/^user_[A-Za-z0-9]+$/.test(id ?? '')) || new Set(ids).size !== 3) {
  console.error('Usage: node scripts/provision-test-accounts.mjs --check|--apply STAFF_CLERK_ID ADMIN_CLERK_ID SUPPLIER_CLERK_ID');
  process.exit(1);
}
const expected = [
  { id: adminId, role: 'administrator', name: 'Test Administrator' },
  { id: staffId, role: 'staff', name: 'Test Staff' },
  { id: supplierUserId, role: 'supplier', name: 'Test Supplier' },
];

try {
  if (!process.env.DATABASE_URL) throw new Error('DATABASE_URL is not configured.');
  const sql = neon(process.env.DATABASE_URL);
  const tables = await sql.query(
    "SELECT table_name FROM information_schema.tables WHERE table_schema = 'public' AND table_name = ANY($1::text[])",
    [['campus_accounts', 'supplier_organizations', 'access_audit_events']],
  );
  if (tables.length !== 3) throw new Error('Required account, supplier, or audit schema is missing; no writes performed.');
  const readAccounts = () => sql.query(
    'SELECT clerk_user_id, role, status, display_name, supplier_id FROM campus_accounts WHERE clerk_user_id = ANY($1::text[]) ORDER BY role', [ids],
  );
  const existing = await readAccounts();
  console.log(JSON.stringify({ existingAccounts: existing }, null, 2));
  for (const account of existing) {
    const target = expected.find((item) => item.id === account.clerk_user_id);
    if (account.role !== target.role || account.status !== 'active' || (target.role === 'supplier' && !account.supplier_id)) {
      throw new Error('An existing account conflicts with the requested active test role; no writes performed.');
    }
  }
  const supplierId = existing.find((item) => item.role === 'supplier')?.supplier_id ?? 'campuskart-test-supplier';
  const organizations = await sql.query('SELECT id, name, status FROM supplier_organizations WHERE id = $1', [supplierId]);
  if (organizations.length && organizations[0].status !== 'active') throw new Error('The supplier organization is not active; no writes performed.');
  console.log(JSON.stringify({ supplierOrganization: organizations, proposedSupplierId: supplierId }, null, 2));
  if (mode === '--apply') {
  const reason = 'Project-owner requested college-demo test setup; provisioned by script, not an authenticated Clerk session.';
  const queries = [];
  for (const target of expected) {
    queries.push(sql.query(`
      WITH inserted AS (
        INSERT INTO campus_accounts (clerk_user_id, role, status, display_name, supplier_id)
        VALUES ($1, $2, 'active', $3, $4)
        ON CONFLICT (clerk_user_id) DO NOTHING
        RETURNING clerk_user_id, role, status, supplier_id
      )
      INSERT INTO access_audit_events (id, actor_clerk_user_id, entity_type, entity_id, action, reason, changed_fields)
      SELECT $5, $6, 'campus_account', clerk_user_id, 'test_account_provisioned', $7,
        jsonb_build_object('role', role, 'status', status, 'supplierId', supplier_id, 'origin', 'project_owner_test_setup')
      FROM inserted RETURNING entity_id`,
    [target.id, target.role, target.name, target.role === 'supplier' ? supplierId : null, randomUUID(), adminId, reason]));
    if (target.role === 'administrator') {
      queries.push(sql.query(`WITH inserted AS (
        INSERT INTO supplier_organizations (id, name, status)
        VALUES ($1, $2, 'active') ON CONFLICT (id) DO NOTHING RETURNING id, status
      )
      INSERT INTO access_audit_events (id, actor_clerk_user_id, entity_type, entity_id, action, reason, changed_fields)
      SELECT $3, $4, 'supplier_organization', id, 'test_supplier_provisioned', $5,
        jsonb_build_object('status', status, 'origin', 'project_owner_test_setup')
      FROM inserted RETURNING entity_id`, [supplierId, 'CampusKart Test Supplier', randomUUID(), adminId, reason]));
    }
  }
  // Bootstrap the administrator first; subsequent audit actors reference it.
  const result = await sql.transaction(queries);
  const verified = await readAccounts();
  const verifiedOrg = await sql.query('SELECT id, name, status FROM supplier_organizations WHERE id = $1', [supplierId]);
  if (verified.length !== 3 || expected.some((target) => !verified.some((row) => row.clerk_user_id === target.id && row.role === target.role && row.status === 'active' && (target.role !== 'supplier' || row.supplier_id === supplierId))) || verifiedOrg[0]?.status !== 'active') {
    throw new Error('Post-write verification did not match the requested accounts.');
  }
  console.log(JSON.stringify({ verifiedAccounts: verified, verifiedSupplierOrganization: verifiedOrg, newAccounts: [result[0], result[2], result[3]].flat().length }, null, 2));
  }
} catch (error) {
  // Never print database connection strings, provider response bodies, or tokens.
  console.error(error instanceof Error && !('code' in error) && !('sourceError' in error)
    ? error.message : `Provisioning failed; database error code: ${error.code ?? 'unknown'}`);
  process.exitCode = 1;
}
