// Runs the migrations and pgTAP tests on PGlite, a Postgres that runs inside
// Node. It replaces only the two parts of Supabase that the SQL touches: the
// roles, and the auth schema. `supabase test db` stays the reference.
//
//   npm install --no-save @electric-sql/pglite@0.6.4 @electric-sql/pglite-pgtap@0.1.4
//   node supabase/tests/run_without_docker.mjs
import { readFileSync, readdirSync } from 'node:fs';
import { createRequire } from 'node:module';
import { pathToFileURL } from 'node:url';
import { join, resolve } from 'node:path';

const require = createRequire(join(process.cwd(), 'package.json'));
const load = (name) => import(pathToFileURL(require.resolve(name)).href);
const { PGlite } = await load('@electric-sql/pglite');
const { pgtap } = await load('@electric-sql/pglite-pgtap');

export const stub = `
  create role anon nologin;
  create role authenticated nologin;
  create role service_role nologin bypassrls;
  create schema extensions;
  grant usage on schema extensions to public;
  create schema auth;
  grant usage on schema auth to anon, authenticated;
  create table auth.users (id uuid primary key, email text);
  create function auth.uid() returns uuid language sql stable as $$
    select (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')::uuid
  $$;
  -- Supabase grants new tables and functions to the API roles by default.
  alter default privileges in schema public grant all on tables to anon, authenticated;
  alter default privileges in schema public grant all on functions to anon, authenticated;
`;

const root = resolve(import.meta.dirname, '..');
const db = new PGlite({ extensions: { pgtap } });
await db.exec(stub);
for (const file of readdirSync(join(root, 'migrations')).sort()) {
  await db.exec(readFileSync(join(root, 'migrations', file), 'utf8'));
}

let failed = 0;
let passed = 0;
for (const file of readdirSync(join(root, 'tests')).filter((f) => f.endsWith('.sql'))) {
  const results = await db.exec(readFileSync(join(root, 'tests', file), 'utf8'));
  for (const row of results.flatMap((r) => r.rows)) {
    for (const value of Object.values(row)) {
      if (typeof value !== 'string') continue;
      if (value.startsWith('ok ')) passed++;
      if (value.startsWith('not ok ') || value.startsWith('# Looks')) {
        failed++;
        console.log(`${file}: ${value}`);
      }
    }
  }
}
console.log(`${passed} passed, ${failed} failed`);
process.exit(failed === 0 && passed > 0 ? 0 : 1);
