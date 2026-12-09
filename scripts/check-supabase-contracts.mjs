import fs from 'node:fs';
import path from 'node:path';
import process from 'node:process';

const root = process.cwd();
const sourceDirs = ['app', 'components', 'lib'];
const sourceFiles = [];
function walk(dir) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) walk(full);
    else if (/\.(tsx?|jsx?)$/.test(entry.name)) sourceFiles.push(full);
  }
}
for (const dir of sourceDirs) walk(path.join(root, dir));
const source = sourceFiles.map(file => fs.readFileSync(file, 'utf8')).join('\n');
const frontendRpcs = new Set([...source.matchAll(/\.rpc\(['\"]([a-zA-Z0-9_]+)/g)].map(match => match[1]));
const migrationDir = path.join(root, 'supabase/migrations');
const migrationFiles = fs.readdirSync(migrationDir).filter(file => file.endsWith('.sql'));
const sql = migrationFiles.map(file => fs.readFileSync(path.join(migrationDir, file), 'utf8')).join('\n');
const sqlFunctions = new Set([...sql.matchAll(/create\s+(?:or\s+replace\s+)?function\s+([\w.]+)/gi)].map(match => match[1].split('.').at(-1)));
const missing = [...frontendRpcs].filter(name => !sqlFunctions.has(name));
const checks = [
  ['Every frontend RPC has a SQL function definition', missing.length === 0],
  ['Active frontend has no browser account/site storage', !/\b(localStorage|sessionStorage|indexedDB)\b/.test(source)],
  ['Interest rate is scheduled for next Kenya-local day', sql.includes("interval '1 day'") && sql.includes("timezone('Africa/Nairobi'") && source.includes('following day')],
  ['Publishable key only in browser client', !/SERVICE_ROLE|service_role/i.test(fs.readFileSync(path.join(root, 'lib/supabase.ts'), 'utf8'))],
];
for (const [label, passed] of checks) console.log(`${passed ? 'PASS' : 'FAIL'}  ${label}`);
if (missing.length) console.error('Unmatched frontend RPCs:', missing.join(', '));
console.log(`\n${checks.filter(([, passed]) => passed).length}/${checks.length} Supabase contract checks passed; ${frontendRpcs.size} frontend RPC names scanned.`);
if (checks.some(([, passed]) => !passed)) process.exit(1);
