import { neon } from '@neondatabase/serverless';

export type QueryResult<T> = { rows: T[] };

export async function queryDatabase<T>(
  connectionString: string,
  text: string,
  params: unknown[] = [],
): Promise<QueryResult<T>> {
  const sql = neon(connectionString);
  const rows = await sql.query(text, params);
  return { rows: rows as T[] };
}
