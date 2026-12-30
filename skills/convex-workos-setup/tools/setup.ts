#!/usr/bin/env bun
import { createHmac, randomBytes } from 'node:crypto';
import {
  chmodSync,
  existsSync,
  lstatSync,
  readFileSync,
  readlinkSync,
  rmSync,
  symlinkSync,
  writeFileSync,
} from 'node:fs';
import { homedir } from 'node:os';
import { basename, dirname, join, relative, resolve } from 'node:path';
import { parseArgs } from 'node:util';

type Vars = Record<string, string>;
type Env = 'dev' | 'prod';

const SKILL_DIR = resolve(import.meta.dir, '..');
const CONFIG = join(SKILL_DIR, '.env');
const VAULT_FILE = join(
  process.env.VAULT_DIR ?? join(homedir(), '.vault'),
  'github.com/CGYCGY/autokit/skills/convex-workos-setup/.env',
);
const EVENTS = ['user.created', 'user.updated', 'user.deleted'];

const secrets = new Set<string>();
const redact = (text: string) =>
  [...secrets].reduce((t, s) => t.replaceAll(s, '<hidden>'), text);
const say = (state: string, text: string) =>
  console.log(`${state.padEnd(6)} ${redact(text)}`);

class Stop extends Error {}
const stop = (message: string): never => {
  throw new Stop(message);
};

function parseEnv(text: string): Vars {
  const out: Vars = {};
  for (const line of text.split('\n')) {
    const m = line.match(/^\s*(?:export\s+)?([A-Za-z_]\w*)=(.*)$/);
    if (!m) continue;
    const raw = m[2]!.trim();
    const quoted = raw.match(/^(["'])(.*?)\1/);
    out[m[1]!] = quoted ? quoted[2]! : raw.replace(/\s+#.*$/, '');
  }
  return out;
}

function loadConfig(): Vars {
  if (!existsSync(CONFIG)) stop('No config. Run `setup.ts link` first.');
  const text = readFileSync(CONFIG);
  if (text.subarray(1, 9).toString() === 'GITCRYPT')
    stop('The vault is locked. The user needs to run `git-crypt unlock` in it.');
  const vars = parseEnv(text.toString());
  for (const [name, value] of Object.entries(vars))
    if (value && /API_KEY|SECRET/.test(name)) secrets.add(value);
  return vars;
}

function workosKeys(config: Vars, env: Env) {
  const get = (name: string) =>
    config[`WORKOS_${env.toUpperCase()}_${name}`] ||
    stop(`WORKOS_${env.toUpperCase()}_${name} is empty in the config.`);
  return { clientId: get('CLIENT_ID'), apiKey: get('API_KEY') };
}

async function workos<T>(key: string, path: string, body?: unknown) {
  const res = await fetch(`https://api.workos.com/${path}`, {
    method: body ? 'POST' : 'GET',
    headers: {
      Authorization: `Bearer ${key}`,
      'Content-Type': 'application/json',
    },
    body: body ? JSON.stringify(body) : undefined,
    signal: AbortSignal.timeout(20_000),
  });
  if (!res.ok)
    stop(`WorkOS ${path.split('?')[0]}: ${res.status} ${await res.text()}`);
  return (await res.json()) as T;
}

type Page<T> = { data: T[]; list_metadata?: { after?: string | null } };
async function workosList<T>(key: string, path: string): Promise<T[]> {
  const all: T[] = [];
  let after: string | null | undefined;
  do {
    const page = await workos<Page<T>>(
      key,
      `${path}?limit=100${after ? `&after=${after}` : ''}`,
    );
    all.push(...page.data);
    after = page.list_metadata?.after;
  } while (after);
  return all;
}
type Redirect = { uri: string };
type Webhook = {
  endpoint_url: string;
  secret: string;
  status: string;
  events: string[];
};

function convex(dir: string, args: string[], input = '') {
  // Inherited CONVEX_* would silently point the command at another project.
  const env = Object.fromEntries(
    Object.entries(process.env).filter(([k]) => !k.startsWith('CONVEX_')),
  );
  const run = Bun.spawnSync(['bunx', 'convex', ...args], {
    cwd: dir,
    env,
    stdin: Buffer.from(input),
  });
  return {
    ok: run.exitCode === 0,
    out: run.stdout.toString(),
    err: run.stderr.toString(),
  };
}
function convexOrStop(dir: string, args: string[], input = '') {
  const run = convex(dir, args, input);
  if (!run.ok) stop(`convex ${args.slice(0, 2).join(' ')}: ${run.err.trim()}`);
  return run.out;
}

const isIgnored = (file: string) =>
  Bun.spawnSync(['git', 'check-ignore', '-q', basename(file)], {
    cwd: dirname(file),
  }).exitCode === 0;

function link() {
  if (!existsSync(VAULT_FILE)) stop(`No vault config at ${VAULT_FILE}`);
  const found = lstatSync(CONFIG, { throwIfNoEntry: false });
  if (found?.isSymbolicLink() && readlinkSync(CONFIG) === VAULT_FILE)
    return say('ok', 'config already linked');
  if (found) stop(`${CONFIG} exists and is not the vault link. Left alone.`);
  symlinkSync(VAULT_FILE, CONFIG);
  say('done', `linked ${CONFIG} -> ${VAULT_FILE}`);
}

// WorkOS has no API listing the providers; it answers 404 for one that is off.
async function providerIsOn(clientId: string, uri: string, provider: string) {
  const query = new URLSearchParams({
    client_id: clientId,
    redirect_uri: uri,
    response_type: 'code',
    provider,
  });
  const res = await fetch(
    `https://api.workos.com/user_management/authorize?${query}`,
    { redirect: 'manual', signal: AbortSignal.timeout(20_000) },
  );
  if (res.status !== 302 && res.status !== 404)
    stop(`${provider} check: ${res.status}`);
  return res.status === 302;
}

async function doctor() {
  const config = loadConfig();
  say('ok', 'config readable');
  if (!config.CONVEX_TEAM) say('FAIL', 'CONVEX_TEAM is empty');
  for (const env of ['dev', 'prod'] as const) {
    try {
      const { clientId, apiKey } = workosKeys(config, env);
      const redirects = await workosList<Redirect>(
        apiKey,
        'user_management/redirect_uris',
      );
      const hooks = await workosList<Webhook>(apiKey, 'webhook_endpoints');
      say(
        'ok',
        `WorkOS ${env}: ${redirects.length} redirects, ${hooks.length} webhooks`,
      );
      if (redirects[0])
        for (const provider of ['AppleOAuth', 'GoogleOAuth']) {
          const on = await providerIsOn(clientId, redirects[0].uri, provider);
          say(on ? 'ok' : 'off', `WorkOS ${env} ${provider}`);
        }
    } catch (err) {
      say('FAIL', `WorkOS ${env}: ${(err as Error).message}`);
      process.exitCode = 1;
    }
  }
  const login = existsSync(join(homedir(), '.convex/config.json'));
  say(login ? 'ok' : 'FAIL', `Convex login ${login ? 'present' : 'missing'}`);
  if (!login) process.exitCode = 1;
}

function compare(files: string[]) {
  const config = loadConfig();
  const salt = randomBytes(16);
  const digest = (v: string) =>
    createHmac('sha256', salt).update(v).digest('hex');
  const shared = new Map(
    Object.entries(config)
      .filter(([k, v]) => k.startsWith('WORKOS_') && v)
      .map(([k, v]) => [digest(v), k]),
  );
  for (const file of files)
    for (const [name, value] of Object.entries(
      parseEnv(readFileSync(file, 'utf8')),
    )) {
      if (!/WORKOS_(CLIENT_ID|API_KEY)$/.test(name)) continue;
      const match = value && shared.get(digest(value));
      say(
        value ? (match ? 'same' : 'differ') : 'empty',
        `${file} ${name}${match ? ` = ${match}` : ''}`,
      );
    }
}

function upsertEnvFile(file: string, vars: Vars, apply: boolean) {
  let text = existsSync(file) ? readFileSync(file, 'utf8') : '';
  const current = parseEnv(text);
  for (const [name, value] of Object.entries(vars)) {
    if (current[name] === value) {
      say('ok', `${file} ${name}`);
      continue;
    }
    say(apply ? 'done' : 'plan', `${file} ${name}`);
    const row = `${name}=${value}`;
    const at = new RegExp(`^${name}=.*$`, 'm');
    text = at.test(text)
      ? text.replace(at, () => row)
      : `${text}${text && !text.endsWith('\n') ? '\n' : ''}${row}\n`;
  }
  if (!apply) return;
  const isNew = !existsSync(file);
  writeFileSync(file, text);
  if (isNew) chmodSync(file, 0o600);
}

function ensureDeployment(
  dir: string,
  env: Env,
  team: string,
  project: string | undefined,
  apply: boolean,
): string | null {
  const envFile = join(dir, '.env.local');
  const selected = () =>
    existsSync(envFile)
      ? parseEnv(readFileSync(envFile, 'utf8')).CONVEX_DEPLOYMENT
      : undefined;

  if (!selected()) {
    const slug = project ?? stop('No Convex project here yet: pass --project.');
    if (!apply) {
      say('plan', `create Convex project ${slug} in ${team}, with a dev deployment`);
      return null;
    }
    const ignoreFile = join(dir, '.gitignore');
    const hadIgnore = existsSync(ignoreFile);
    const wasIgnored = isIgnored(envFile);
    const made = convex(dir, ['project', 'create', slug, '--team', team]);
    if (!made.ok) stop(`convex project create: ${made.err.trim()}`);
    // A taken slug gets a suffix, so read back the one that was given.
    const real =
      `${made.out}${made.err}`.match(/dashboard\.convex\.dev\/t\/[^/]+\/([\w-]+)/)?.[1] ??
      stop('Project created, but its slug was not in the output. Check the dashboard.');
    const user = (process.env.USER ?? 'main').toLowerCase().replace(/[^a-z0-9-]/g, '-');
    convexOrStop(dir, [
      'deployment', 'create', `${team}:${real}:dev/${user}`,
      '--type', 'dev', '--default', '--select', '--region', 'us',
    ]);
    // The CLI adds a .gitignore even when a parent one already covers the file.
    if (!hadIgnore && wasIgnored) rmSync(ignoreFile, { force: true });
    say('done', `created Convex project ${real} with a dev deployment`);
  }

  const deployment = selected()!;
  if (!deployment.startsWith('dev:'))
    stop(`${envFile} selects "${deployment.split(':')[0]}", not a cloud dev deployment.`);
  const url = () => {
    const spec = convex(dir, ['function-spec', ...(env === 'prod' ? ['--prod'] : [])]);
    return spec.ok ? (JSON.parse(spec.out) as { url: string }).url : null;
  };
  let found = url();
  if (!found && env === 'prod') {
    const owner = readFileSync(envFile, 'utf8').match(/team: ([\w-]+), project: ([\w-]+)/);
    if (!owner) stop('No production deployment, and .env.local does not name the project.');
    if (!apply) {
      say('plan', 'create the production deployment');
      return null;
    }
    convexOrStop(dir, [
      'deployment', 'create', `${owner![1]}:${owner![2]}:production`,
      '--type', 'prod', '--default', '--region', 'us',
    ]);
    say('done', 'created the production deployment');
    found = url();
  }
  if (!found) stop(`Could not reach the ${env} deployment.`);
  say('ok', `Convex ${env}: ${found}`);
  return found;
}

async function run(argv: string[]) {
  const { values: opt } = parseArgs({
    args: argv,
    options: {
      env: { type: 'string' },
      project: { type: 'string' },
      'convex-dir': { type: 'string' },
      redirect: { type: 'string', multiple: true, default: [] },
      'app-env': { type: 'string' },
      prefix: { type: 'string' },
      'webhook-path': { type: 'string', default: '/workos/webhook' },
      'no-webhook': { type: 'boolean', default: false },
      apply: { type: 'boolean', default: false },
      force: { type: 'boolean', default: false },
    },
  });
  if (opt.env !== 'dev' && opt.env !== 'prod') stop('Pass --env dev or --env prod.');
  const env = opt.env as Env;
  const apply = opt.apply!;
  if (opt['app-env'] && !/^(EXPO_PUBLIC_|NEXT_PUBLIC_|VITE_)$/.test(opt.prefix ?? ''))
    stop('--app-env needs --prefix EXPO_PUBLIC_, NEXT_PUBLIC_ or VITE_.');
  if (opt['app-env'] && !isIgnored(resolve(opt['app-env'])))
    stop(`${opt['app-env']} is not git-ignored; not writing to it.`);
  const dir = resolve(
    opt['convex-dir'] ??
      ['packages/convex', 'packages/backend', '.'].find((d) =>
        existsSync(join(d, 'convex')),
      ) ??
      stop('No convex/ directory found: pass --convex-dir.'),
  );
  const config = loadConfig();
  const { clientId, apiKey } = workosKeys(config, env);
  const team = config.CONVEX_TEAM || stop('CONVEX_TEAM is empty in the config.');

  const url = ensureDeployment(dir, env, team, opt.project, apply);

  const redirects = await workosList<Redirect>(apiKey, 'user_management/redirect_uris');
  for (const uri of opt.redirect!) {
    if (redirects.some((r) => r.uri === uri)) {
      say('ok', `WorkOS redirect ${uri}`);
      continue;
    }
    if (apply) await workos(apiKey, 'user_management/redirect_uris', { uri });
    say(apply ? 'done' : 'plan', `add WorkOS redirect ${uri}`);
  }

  let webhookSecret: string | undefined;
  if (!opt['no-webhook']) {
    const endpoint = url && `${url.replace(/\.convex\.cloud$/, '.convex.site')}${opt['webhook-path']}`;
    const hooks = endpoint ? await workosList<Webhook>(apiKey, 'webhook_endpoints') : [];
    let hook = hooks.find((h) => h.endpoint_url === endpoint);
    if (hook) {
      const missing = EVENTS.filter((e) => !hook!.events.includes(e));
      const good = hook.status === 'enabled' && !missing.length;
      say(good ? 'ok' : 'FAIL', `WorkOS webhook ${endpoint}${good ? '' : ` is ${hook.status}, missing events: ${missing.join(', ') || 'none'}`}`);
      if (!good) process.exitCode = 1;
    } else {
      if (apply && endpoint)
        hook = await workos<Webhook>(apiKey, 'webhook_endpoints', {
          endpoint_url: endpoint,
          events: EVENTS,
        });
      say(apply ? 'done' : 'plan', `add WorkOS webhook ${endpoint ?? '(after the deployment exists)'}`);
    }
    webhookSecret = hook?.secret;
    if (webhookSecret) secrets.add(webhookSecret);
    else if (apply) stop('WorkOS returned no webhook secret.');
  }

  const target = env === 'prod' ? ['--prod'] : [];
  const current = url
    ? parseEnv(convexOrStop(dir, ['env', 'list', '--include-values', ...target]))
    : {};
  const pkg = join(dir, 'package.json');
  const usesAuthKit =
    existsSync(pkg) && readFileSync(pkg, 'utf8').includes('@convex-dev/workos-authkit');
  const wanted: Vars = { WORKOS_CLIENT_ID: clientId };
  if (!opt['no-webhook']) wanted.WORKOS_WEBHOOK_SECRET = webhookSecret ?? '';
  // Only the AuthKit component reads these two; leaving the key out elsewhere
  // keeps it off backends that never call WorkOS.
  if (usesAuthKit) {
    wanted.WORKOS_API_KEY = apiKey;
    wanted.WORKOS_ACTION_SECRET =
      current.WORKOS_ACTION_SECRET || randomBytes(32).toString('hex');
    secrets.add(wanted.WORKOS_ACTION_SECRET);
  }
  const changed = Object.entries(wanted).filter(([k, v]) => !v || current[k] !== v);
  const clash = changed.filter(([k, v]) => v && current[k]).map(([k]) => k);
  for (const k of Object.keys(wanted))
    if (!changed.some(([c]) => c === k)) say('ok', `Convex ${env} ${k}`);
  if (clash.length && !opt.force)
    stop(`Convex ${env} already has a different ${clash.join(', ')}. Nothing overwritten; --force replaces.`);
  if (changed.length && apply)
    convexOrStop(
      dir,
      ['env', 'set', ...target, ...(opt.force ? ['--force'] : [])],
      changed.map(([k, v]) => `${k}=${v}`).join('\n'),
    );
  for (const [k] of changed) say(apply ? 'done' : 'plan', `set Convex ${env} ${k}`);

  if (opt['app-env']) {
    const p = opt.prefix!;
    const file = resolve(opt['app-env']);
    const vars: Vars = { [`${p}WORKOS_CLIENT_ID`]: clientId };
    if (url) vars[`${p}CONVEX_URL`] = url;
    else say('plan', `${file} ${p}CONVEX_URL (after the deployment exists)`);
    if (opt.redirect![0]) vars[`${p}WORKOS_REDIRECT_URI`] = opt.redirect![0];
    if (p === 'NEXT_PUBLIC_') {
      const old = existsSync(file) ? parseEnv(readFileSync(file, 'utf8')) : {};
      vars.WORKOS_CLIENT_ID = clientId;
      vars.WORKOS_API_KEY = apiKey;
      vars.WORKOS_COOKIE_PASSWORD =
        old.WORKOS_COOKIE_PASSWORD || randomBytes(32).toString('hex');
    }
    upsertEnvFile(relative(process.cwd(), file), vars, apply);
  }
  if (!apply) console.log('\nNothing changed. Add --apply to carry out the plan.');
}

const [command, ...rest] = process.argv.slice(2);
try {
  if (command === 'link') link();
  else if (command === 'doctor') await doctor();
  else if (command === 'compare') compare(rest);
  else if (command === 'run') await run(rest);
  else stop('Usage: setup.ts link | doctor | compare <file>... | run --env dev|prod ...');
} catch (err) {
  console.error(redact(`STOP   ${(err as Error).message}`));
  process.exit(1);
}
