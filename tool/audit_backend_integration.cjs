// Read-only source/database audit. Inventory goes under backend/.local;
// --render-report refreshes the generated appendices of the Markdown report.
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname, '..');
const backend = path.join(root, 'backend');
const out = path.join(backend, '.local', 'integration-audit');
fs.mkdirSync(out, { recursive: true });
if (process.argv.includes('--render-report')) {
  const data = JSON.parse(fs.readFileSync(path.join(out, 'inventory.json'), 'utf8'));
  const probes = JSON.parse(fs.readFileSync(path.join(out, 'read-only-probes.json'), 'utf8'));
  const destination = path.join(root, 'docs/BACKEND_INTEGRATION_AUDIT.md');
  const marker = '## پیوست‌های موجودی و شواهد خواندنی';
  const document = fs.readFileSync(destination, 'utf8');
  const start = document.indexOf(marker);
  if (start < 0) throw new Error('Report appendix marker is missing');
  const sections = [];
  sections.push('### A. کنترل فقط‌خواندنی API زنده\n');
  sections.push('| روش | مسیر | پاسخ بدون توکن |', '|---|---|---:|');
  for (const p of probes) sections.push(`| ${p.method} | \`${p.path}\` | ${p.status} |`);
  sections.push('\nپاسخ ۴۰۱ چت در این جدول طبیعی است چون درخواست بدون توکن بوده؛ وجود مسیر و guard را نشان می‌دهد. پاسخ ۲۰۰ دو کاتالوگ به معنی پر بودن آن‌ها نیست؛ شمارش دیتابیس صفر است.\n');
  sections.push('### B. شمارش مدل‌ها در دیتابیس محلی\n', '| مدل | جدول | تعداد رکورد |', '|---|---|---:|');
  for (const m of data.database.models) sections.push(`| ${m.model} | \`${m.table || '—'}\` | ${m.count ?? m.error} |`);
  sections.push(`\nحساب سیستمی AI یافت شد: **${data.database.aiTrainer.exists ? 'بله' : 'خیر'}**. گفتگوی PUBLIC: **${data.database.publicConversations}**.\n`);
  sections.push('### C. روش‌های مورد انتظار برای همه منابع داده شناسایی‌شده\n');
  sections.push('ستون «روش دارای route» فقط تطابق ساختاری مسیر و روش را نشان می‌دهد. صحت قرارداد و مجوزها در متن گزارش ارزیابی شده است. مسیرهای پارامتری مثل `/trainers/{id}` به‌اشتباه معادل collection فرض نشده‌اند.\n');
  sections.push(fs.readFileSync(path.join(out, 'table-matrix.md'), 'utf8'));
  sections.push('\n### D. نام‌های RPC بدون endpoint متناظر\n');
  for (const r of data.rpcNames) { const loc = r.locations[0]; sections.push(`- \`${r.name}\` — نمونه: \`${loc.file}:${loc.line}\``); }
  sections.push('\n### E. توابع قدیمی بدون endpoint متناظر\n');
  for (const f of data.functionNames) { const loc = f.locations[0]; sections.push(`- \`${f.name}\` — نمونه: \`${loc.file}:${loc.line}\``); }
  sections.push('\n### F. خلاصه خطاهای لاگ پیوست\n', '| کد، روش و مسیر | تعداد رخداد در همین فایل |', '|---|---:|');
  for (const item of data.logSummary) sections.push(`| \`${item.key}\` | ${item.count} |`);
  sections.push('\nQueryها و شناسه‌های شخصی از این خلاصه کنار گذاشته شده‌اند. تکرارها تعداد باگ مستقل نیستند.\n');
  fs.writeFileSync(destination, document.slice(0, start) + marker + '\n\n' + sections.join('\n') + '\n', 'utf8');
  console.log('UTF8_REPORT_APPENDICES_RENDERED');
  process.exit(0);
}
const relative = (p) => path.relative(root, p).replaceAll('\\', '/');
function files(dir, extension) {
  return fs.readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
    const name = path.join(dir, entry.name);
    return entry.isDirectory() ? files(name, extension) : name.endsWith(extension) ? [name] : [];
  });
}
const location = (file, text, index) => ({ file: relative(file), line: text.slice(0, index).split('\n').length });
const read = (p) => fs.readFileSync(p, 'utf8');
const comments = (s) => s.replace(/^\s*\/\/[^\n]*/gm, (m) => m.replace(/[^\n]/g, ' '))
  .replace(/\/\*[\s\S]*?\*\//g, (m) => m.replace(/[^\n]/g, ' '));
const bridge = read(path.join(root, 'lib/core/app_api_bridge.dart'));
const mapping = {};
const switchBody = bridge.slice(bridge.indexOf('String _mapTableToEndpoint()'), bridge.indexOf('Future<T> execute()'));
let pending = [];
for (const match of switchBody.matchAll(/case\s+['"]([^'"]+)['"]\s*:|return\s+['"]([^'"]+)['"]/g)) {
  if (match[1]) pending.push(match[1]);
  else { for (const table of pending) mapping[table] = match[2]; pending = []; }
}
const calls = [], unresolved = [], rpcs = [], functions = [], buckets = [], direct = [];
for (const file of files(path.join(root, 'lib'), '.dart')) {
  const original = read(file), text = comments(original);
  const constants = new Map();
  for (const match of text.matchAll(/(?:const|final)\s+(?:String\s+)?([A-Za-z_]\w*)\s*=\s*(['"])([^'"]+)\2/g)) {
    const values = constants.get(match[1]) || new Set(); values.add(match[3]); constants.set(match[1], values);
  }
  for (const match of text.matchAll(/\.from\s*\(\s*(?:(['"])([^'"]+)\1|([A-Za-z_]\w*))\s*\)/g)) {
    const prefix = text.slice(Math.max(0, match.index - 100), match.index);
    if (/\b(?:Map|List|Set|Uint8List)(?:<[^()]*>)?\s*$/.test(prefix)) continue;
    const storage = /(?:\bstorage|\.storage)\s*$/.test(prefix);
    const values = match[3] ? constants.get(match[3]) : null;
    const name = match[2] || (values?.size === 1 ? [...values][0] : null);
    const loc = location(file, original, match.index);
    if (!name) {
      if (match[3]?.toLowerCase().includes('table')) unresolved.push({ ...loc, expression: match[3] });
      continue;
    }
    if (storage) { buckets.push({ ...loc, name }); continue; }
    const end = text.indexOf(';', match.index);
    const chain = text.slice(match.index, end < 0 ? match.index + 1800 : Math.min(end, match.index + 2400));
    const action = chain.match(/\.(insert|upsert|update|delete)\s*\(/)?.[1] || 'select';
    const method = { select: 'GET', insert: 'POST', upsert: 'POST', update: 'PATCH', delete: 'DELETE' }[action];
    calls.push({ ...loc, table: name, resolvedFrom: match[3] || undefined, action, method, endpoint: '/api' + (mapping[name] || '/' + name) });
  }
  for (const match of text.matchAll(/\.rpc(?:<[^()]*>)?\s*\(\s*(['"])([^'"]+)\1/g)) rpcs.push({ ...location(file, original, match.index), name: match[2] });
  for (const match of text.matchAll(/\.invoke\s*\(\s*(['"])([^'"]+)\1/g)) functions.push({ ...location(file, original, match.index), name: match[2] });
  for (const match of text.matchAll(/\.(get|post|patch|put|delete)(?:<[^()]*>)?\s*\(\s*(['"])(\/[^'"]+)\2/g)) direct.push({ ...location(file, original, match.index), method: match[1].toUpperCase(), endpoint: '/api' + match[3].split('?')[0] });
}

const privateSource = read(path.join(backend, 'src/modules/client/personal-data.service.ts')).split('export const PRIVATE_RESOURCES:')[1].split('};')[0];
const privateKinds = new Set([...privateSource.matchAll(/\b([a-z][a-z_]+):\s*\[/g)].map(m => m[1]));
const communityKinds = new Set([...read(path.join(backend, 'src/modules/client/community-data.service.ts')).split('const KINDS = new Set(')[1].split(');')[0].matchAll(/'([^']+)'/g)].map(m => m[1]));
function routeMatches(route, method, endpoint) {
  if (route.method !== method) return false;
  const a = route.path.split('/'), b = endpoint.split('/');
  // A collection like /trainers/reviews must not count as implemented merely
  // because /trainers/{id} catches the word "reviews" as a trainer ID.
  return a.length === b.length && a.every((part, i) => /^\{.+\}$/.test(part)
    ? /^(\{|\$)/.test(b[i]) || (part === '{kind}' && a.slice(0, i).join('/') === '/api/finance/resources' && ['wallets', 'wallet_transactions', 'payment_transactions', 'payment_sessions', 'subscriptions', 'trainer_subscriptions', 'payout_requests', 'ai_coach_plan_prices', 'commission_settings', 'discount_codes', 'discount_usages', 'user_feature_usage', 'platform_revenue', 'admin_wallet_actions', 'trainer_escrow_admin_actions', 'subscription_history'].includes(b[i])) || (part === '{kind}' && a.slice(0, i).join('/') === '/api/client/catalog-likes' && ['exercise', 'food'].includes(b[i])) || (part === '{kind}' && a.slice(0, i).join('/') === '/api/client/data' && privateKinds.has(b[i])) || (part === '{kind}' && a.slice(0, i).join('/') === '/api/client/community' && communityKinds.has(b[i])) : part === b[i]);
}
function sourceRoutes() {
  const result = [];
  for (const file of files(path.join(backend, 'src'), '.ts').filter((f) => f.endsWith('.controller.ts'))) {
    const text = read(file), prefix = text.match(/@Controller\(['"]([^'"]+)['"]\)/)?.[1];
    if (!prefix) continue;
    for (const match of text.matchAll(/@(Get|Post|Patch|Put|Delete)\(\s*(?:['"]([^'"]*)['"])?\s*\)/g)) {
      const route = '/api/' + prefix + (match[2] ? '/' + match[2].replace(/:([^/]+)/g, '{$1}') : '');
      result.push({ method: match[1].toUpperCase(), path: route, ...location(file, text, match.index) });
    }
  }
  return result;
}
(async () => {
  let routes = sourceRoutes(), swagger = 'source-only';
  try {
    const response = await fetch('http://127.0.0.1:3001/api/docs-json', { signal: AbortSignal.timeout(5000) });
    if (response.ok) {
      const document = await response.json();
      routes = Object.entries(document.paths).flatMap(([route, methods]) => Object.keys(methods)
        .filter((m) => ['get', 'post', 'patch', 'put', 'delete'].includes(m))
        .map((method) => ({ method: method.toUpperCase(), path: route })));
      swagger = 'live';
    }
  } catch {}
  const matched = (call) => routes.some((route) => routeMatches(route, call.method, call.endpoint) ||
    (['PATCH', 'DELETE'].includes(call.method) && routeMatches(route, call.method, call.endpoint + '/{id}')));
  for (const call of calls) call.routeExists = matched(call);
  const tables = Object.entries(Object.groupBy(calls, (call) => call.table)).map(([table, entries]) => ({
    table, endpoint: entries[0].endpoint, calls: entries.length,
    methods: [...new Set(entries.map((c) => c.method))],
    matchedMethods: [...new Set(entries.filter((c) => c.routeExists).map((c) => c.method))],
    missingMethods: [...new Set(entries.filter((c) => !c.routeExists).map((c) => c.method))],
    locations: entries.map(({ file, line, action }) => ({ file, line, action })),
  })).sort((a, b) => a.table.localeCompare(b.table));
  const groupNames = (items) => Object.entries(Object.groupBy(items, (i) => i.name)).map(([name, entries]) => ({ name, locations: entries.map(({ file, line }) => ({ file, line })) })).sort((a, b) => a.name.localeCompare(b.name));
  let logSummary = [];
  const attachment = process.argv[2];
  if (attachment && fs.existsSync(attachment)) {
    const counts = new Map();
    for (const match of read(attachment).matchAll(/\[(GET|POST|PATCH|PUT|DELETE)\]\s+(\/api\/[^\s?]+)(?:\?[^\s]*)?\s+-\s+Status:\s+(\d+)/g)) {
      const key = `${match[3]} ${match[1]} ${match[2]}`;
      counts.set(key, (counts.get(key) || 0) + 1);
    }
    logSummary = [...counts].map(([key, count]) => ({ key, count })).sort((a, b) => b.count - a.count);
  }
  const database = { models: [], aiTrainer: {}, publicConversations: null };
  const dotenv = require(path.join(backend, 'node_modules/dotenv'));
  const env = dotenv.parse(read(path.join(backend, '.env')));
  const dbUrl = new URL(env.DATABASE_URL);
  if (['127.0.0.1', 'localhost'].includes(dbUrl.hostname) && decodeURIComponent(dbUrl.pathname) === '/GymAI') {
    const { PrismaClient, Prisma } = require(path.join(backend, 'node_modules/@prisma/client'));
    const { PrismaPg } = require(path.join(backend, 'node_modules/@prisma/adapter-pg'));
    const p = new PrismaClient({ adapter: new PrismaPg({ connectionString: dbUrl.toString() }), log: [] });
    try {
      for (const model of Prisma.dmmf.datamodel.models) {
        try {
          const delegate = model.name[0].toLowerCase() + model.name.slice(1);
          database.models.push({ model: model.name, table: model.dbName || model.name, count: await p[delegate].count() });
        } catch (e) { database.models.push({ model: model.name, error: e.code || e.errorCode || e.name }); }
      }
      const candidates = await p.user.findMany({
        where: { OR: [{ id: env.AI_TRAINER_USER_ID || 'ddb977b5-0d39-4d9f-9a11-8dabbf301c02' }, { username: { in: ['gymai_coach', 'gymai_trainer'] } }] },
        select: { username: true, role: true, profile: { select: { id: true } }, trainerDetail: { select: { id: true } } },
      });
      database.aiTrainer = { exists: candidates.length > 0, candidates: candidates.map((u) => ({ username: u.username, role: u.role, hasProfile: !!u.profile, hasTrainerDetail: !!u.trainerDetail })) };
      database.publicConversations = await p.chatConversation.count({ where: { type: 'PUBLIC' } });
      database.backendConfigPresence = Object.fromEntries(['OPENAI_API_KEY', 'SMS_API_USERNAME', 'SMS_API_PASSWORD', 'ZIBAL_MERCHANT_ID'].map((key) => [key, Boolean(env[key]) && env[key] !== 'CHANGE_ME']));
    } catch (e) { database.error = e.code || e.errorCode || e.name; }
    finally { await p.$disconnect(); }
  } else database.error = 'Non-local or unexpected database skipped';
  const rpcNames = groupNames(rpcs), functionNames = groupNames(functions);
  const summary = {
    dartFiles: files(path.join(root, 'lib'), '.dart').length, swagger,
    backendOperations: routes.length, uniqueTableNames: tables.length,
    tableCallSites: calls.length, tablesWithNoMatchingOperation: tables.filter((t) => t.matchedMethods.length === 0).length,
    tableCallSitesWithoutMatchingRoute: calls.filter((c) => !c.routeExists).length,
    unresolvedTableCallSites: unresolved.length,
    rpcNames: rpcNames.length, rpcRouteOperations: routes.filter((r) => r.path.startsWith('/api/rpc/')).length,
    functionNames: functionNames.length, functionRouteOperations: routes.filter((r) => r.path.startsWith('/api/functions/')).length,
    loggedDistinctErrors: logSummary.length,
  };
  const report = { summary, mapping, routes, tables, calls, unresolved, rpcNames, functionNames, storageBuckets: groupNames(buckets), directCalls: direct, logSummary, database };
  fs.writeFileSync(path.join(out, 'inventory.json'), JSON.stringify(report, null, 2));
  const tableMd = ['| منبع داده در Flutter | مسیر مقصد | روش‌های موردنیاز | روش دارای route | روش فاقد route | تعداد محل استفاده |', '|---|---|---|---|---|---|',
    ...tables.map((t) => `| \`${t.table}\` | \`${t.endpoint}\` | ${t.methods.join(', ')} | ${t.matchedMethods.join(', ') || '—'} | ${t.missingMethods.join(', ') || '—'} | ${t.calls} |`)];
  fs.writeFileSync(path.join(out, 'table-matrix.md'), tableMd.join('\n') + '\n');
  console.log(JSON.stringify({ summary, database, logSummary, rpcNames: rpcNames.map((r) => r.name), functionNames: functionNames.map((r) => r.name) }, null, 2));
})().catch((e) => { console.error(e.name + ': audit failed'); process.exitCode = 1; });
