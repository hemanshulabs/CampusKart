import dotenv from 'dotenv';
import { neon } from '@neondatabase/serverless';
import { randomUUID } from 'node:crypto';

// Check by default. Writes require explicit --apply and an existing admin reference.
const args = process.argv.slice(2);
const mode = args[0] ?? '--check';
const actorId = args[1];
if (!['--check', '--apply'].includes(mode) || args.length > 2) {
  throw new Error('Usage: node scripts/seed-categories.mjs [--check | --apply ADMIN_CLERK_USER_ID]');
}
dotenv.config({ quiet: true });
if (!process.env.DATABASE_URL) throw new Error('DATABASE_URL is required');
const sql = neon(process.env.DATABASE_URL);
const names = ['Vegetables', 'Fruits', 'Groceries', 'Beverages', 'Stationery', 'Office Supplies'];
const read = () => sql.query('SELECT id, name, sort_order, is_active FROM catalog_categories ORDER BY sort_order, name');
const existing = await read();
const normalize = (name) => name.trim().toLowerCase();
const missing = names.filter((name) => !existing.some((row) => normalize(row.name) === normalize(name)));
console.log(JSON.stringify({ mode, existingCategories: existing.map((row) => row.name), missingCategories: missing, existingCategoryCount: existing.length }, null, 2));
if (mode === '--apply') {
  if (!actorId) throw new Error('An administrator Clerk user ID is required for the maintenance audit');
  const admins = await sql.query("SELECT clerk_user_id FROM campus_accounts WHERE clerk_user_id = $1 AND role = 'administrator' AND status = 'active'", [actorId]);
  if (admins.length !== 1) throw new Error('The audit administrator must already exist and be active; no writes performed');
  const baseOrder = Math.max(0, ...existing.map((row) => row.sort_order));
  const proposed = missing.map((name, index) => ({ id: randomUUID(), name, sort_order: baseOrder + (index + 1) * 10 }));
  const inserted = await sql.query(`WITH inserted AS (
    INSERT INTO catalog_categories (id, name, sort_order, is_active)
    SELECT c.id, c.name, c.sort_order, TRUE
    FROM jsonb_to_recordset($1::jsonb) AS c(id TEXT, name TEXT, sort_order INTEGER)
    WHERE NOT EXISTS (SELECT 1 FROM catalog_categories e WHERE LOWER(BTRIM(e.name)) = LOWER(BTRIM(c.name)))
      AND EXISTS (SELECT 1 FROM campus_accounts WHERE clerk_user_id = $2 AND role = 'administrator' AND status = 'active')
    ON CONFLICT DO NOTHING
    RETURNING id, name, sort_order, is_active
  ), audited AS (
    INSERT INTO access_audit_events (id, actor_clerk_user_id, entity_type, entity_id, action, reason, changed_fields)
    SELECT 'category-seed:' || id, $2, 'catalog_category', id, 'category_created',
      'Project-owner requested starter category setup via maintenance script, not an authenticated app session',
      jsonb_build_object('name', name, 'sortOrder', sort_order, 'isActive', is_active, 'source', 'seed-categories')
    FROM inserted RETURNING id
  ) SELECT inserted.*, (SELECT COUNT(*) FROM audited) AS audit_count FROM inserted`, [JSON.stringify(proposed), actorId]);
  console.log(JSON.stringify({ insertedCategories: inserted.map((row) => row.name), auditCount: inserted.length }, null, 2));
  const confirmed = await read();
  if (!names.every((name) => confirmed.some((row) => normalize(row.name) === normalize(name)))) {
    throw new Error('Starter category verification failed');
  }
  for (const previous of existing) {
    const current = confirmed.find((row) => row.id === previous.id);
    if (!current || current.name !== previous.name || current.is_active !== previous.is_active || current.sort_order !== previous.sort_order) {
      throw new Error('An existing category changed; inspect concurrent administrator edits');
    }
  }
  console.log('All six starter categories verified; existing categories preserved.');
}
