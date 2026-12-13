#!/usr/bin/env node
// Turns a fresh clone of this template into a named project, once, then deletes itself.
//   node scripts/init-template.mjs <name> <groupId> <basePackage> <javaMajor> [--description "<text>"] [--repo <owner/name>]
// The template is a working project named "devtemplate"; its identity (TEMPLATE below) is replaced in file
// contents and paths, the Java version is written to .java-version and the pom, and an age keypair is made for
// the Hindsight memory export: the public key goes to .hindsight/recipient.txt, the private key is printed once.
import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync, readdirSync, readFileSync, realpathSync, renameSync, rmdirSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { parseArgs } from 'node:util';

const USAGE = 'usage: init-template.mjs <name> <groupId> <basePackage> <javaMajor ≥21> [--description "<text>"] [--repo <owner/name>]';
const TEMPLATE = {
  BASE_PKG_PATH: 'io/github/psm8/devtemplate',
  BASE_PKG: 'io.github.psm8.devtemplate',
  GH_REPO: 'psm8/dev-template',
  PROJECT: 'devtemplate',
  DESCRIPTION: 'A Java, Maven and Spring Boot service.',
};
// Not project files: git, build output, third-party skills, and the hook/script tests whose fixtures are generic.
const SKIP = new Set(['.git', 'node_modules', 'target', '.tmp', '.claude/skills', 'scripts/test', '.claude/hooks/test', '.githooks/test']);
const SELF = 'scripts/init-template.mjs';
const TEMPLATE_ONLY_BLOCK = /<!-- template-only -->[\s\S]*?<!-- \/template-only -->\n*/g;
const JDK24_ONLY_FLAG = '--sun-misc-unsafe-memory-access=allow';

let parsed;
try {
  parsed = parseArgs({ allowPositionals: true, options: { description: { type: 'string' }, repo: { type: 'string' } } });
} catch (e) {
  fail(`${e.message}\n${USAGE}`, 2);
}
const { values: opts, positionals } = parsed;
const [name, groupId, basePackage, javaMajor] = positionals;
const javaPackage = /^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)*$/;
if (positionals.length !== 4 || !/^[a-z][a-z0-9-]*$/.test(name) || !javaPackage.test(groupId)
    || !javaPackage.test(basePackage) || !/^\d+$/.test(javaMajor) || Number(javaMajor) < 21
    || (opts.repo !== undefined && !/^[\w.-]+\/[\w.-]+$/.test(opts.repo))) {
  fail(USAGE, 2);
}

const root = realpathSync.native(join(import.meta.dirname, '..'));
process.chdir(root);
const toplevel = git('rev-parse', '--show-toplevel');
if (realpathSync.native(toplevel) !== root) fail(`${root} is not the root of its own git repo (that is ${toplevel})`);
if (git('status', '--porcelain')) fail('working tree is dirty: commit or stash first');
const keypair = ageKeygen();

const values = {
  BASE_PKG_PATH: basePackage.replaceAll('.', '/'),
  BASE_PKG: basePackage,
  GH_REPO: opts.repo || originRepo() || `psm8/${name}`,
  PROJECT: name,
  DESCRIPTION: opts.description || name,
};
// One pass, longest token first, so a filled value is never replaced again.
const byToken = new Map(Object.entries(TEMPLATE).map(([key, token]) => [token, values[key]]));
const tokens = new RegExp([...byToken.keys()].map((t) => t.replace(/[.*+?^${}()|[\]\\/]/g, '\\$&')).join('|'), 'g');
// The template's groupId (io.github.psm8) is also ps-archunit's, so only the project's own <groupId> lines change.
const OWN_GROUP_ID = /<groupId>io\.github\.psm8<\/groupId>(\s*<artifactId>devtemplate-)/g;
const fill = (text) =>
  text.replace(OWN_GROUP_ID, `<groupId>${groupId}</groupId>$1`).replace(tokens, (token) => byToken.get(token));

try {
  for (const path of [...files('.')]) {
    const target = fill(path);
    fillFile(path);
    if (target !== path) {
      mkdirSync(dirname(target), { recursive: true });
      renameSync(path, target);
    }
  }
  pruneEmptyDirs('.');
  writeFileSync('.java-version', `${javaMajor}\n`);
  writeFileSync('pom.xml', readFileSync('pom.xml', 'utf8').replace(/<java\.release>\d+<\/java\.release>/, `<java.release>${javaMajor}</java.release>`));
  if (Number(javaMajor) < 24) dropJvmFlag('.mvn/jvm.config');
  writeFileSync('.hindsight/recipient.txt', `# The age public key Hindsight memory exports are encrypted to (scripts/memory-export).\n${keypair.publicKey}\n`);
  rmSync(SELF);
} catch (e) {
  fail(`${e.message}\nthe tree is half filled; reset it with: git checkout -- . && git clean -fd`);
}

console.log(`${name} is ready (Java ${javaMajor}, ${basePackage}, GitHub ${values.GH_REPO}).

Age private key for this project's Hindsight memory. It is shown only this once and stored nowhere;
store this in your password manager. On another machine put it in ~/.config/dev-template/age.key
(one key per line, one line per project) before running bootstrap.sh:

  ${keypair.privateKey}

Next:
  bash bootstrap.sh
  git add -A && git commit -m "chore: init ${name} from dev-template"
  git push, then bash scripts/gh-repo-settings.sh`);

function* files(dir) {
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    const path = dir === '.' ? entry.name : `${dir}/${entry.name}`;
    if (SKIP.has(path) || SKIP.has(entry.name)) continue;
    if (entry.isDirectory()) yield* files(path);
    else if (entry.isFile() && path !== SELF) yield path;
  }
}

function fillFile(path) {
  const bytes = readFileSync(path);
  if (bytes.subarray(0, 8000).includes(0)) return; // binary, as git decides it
  const text = bytes.toString('utf8');
  let out = fill(text);
  if (path === 'README.md') out = out.replace(TEMPLATE_ONLY_BLOCK, '');
  if (path.endsWith('.java')) out = sortImports(out);
  if (out !== text) writeFileSync(path, out);
}

// A new package prefix changes where the project's imports sort; keep Spotless's order: static, blank line, the rest.
function sortImports(java) {
  return java.replace(/^import [^\n]*;\n(?:\n?import [^\n]*;\n)*/m, (block) => {
    const lines = block.split('\n').filter((l) => l.startsWith('import '));
    const name = (l) => l.slice(0, -1); // without ';', so a.b sorts before a.b.c
    const group = (isStatic) => lines.filter((l) => l.startsWith('import static ') === isStatic)
      .sort((a, b) => (name(a) < name(b) ? -1 : 1));
    return [group(true), group(false)].filter((g) => g.length).map((g) => g.join('\n')).join('\n\n') + '\n';
  });
}

function pruneEmptyDirs(dir) {
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    const path = dir === '.' ? entry.name : `${dir}/${entry.name}`;
    if (!entry.isDirectory() || SKIP.has(path) || SKIP.has(entry.name)) continue;
    pruneEmptyDirs(path);
    if (readdirSync(path).length === 0) rmdirSync(path);
  }
}

// JDK 21 refuses to start on an unknown -- option, and Maven reads jvm.config before anything else.
function dropJvmFlag(path) {
  if (!existsSync(path)) return;
  const kept = readFileSync(path, 'utf8').split('\n').filter((line) => line.trim() !== JDK24_ONLY_FLAG).join('\n');
  if (kept.trim()) writeFileSync(path, kept);
  else rmSync(path);
}

function ageKeygen() {
  // age >= 1.3 makes post-quantum keys by default (older versions make X25519); memory-import needs an age that reads them.
  let out;
  try {
    out = execFileSync('age-keygen', { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
  } catch {
    fail('age-keygen not found: install age >= 1.3 first (winget install FiloSottile.age | brew install age); nothing was changed');
  }
  const publicKey = out.match(/^# public key: (age1\S+)$/m)?.[1];
  const privateKey = out.match(/^AGE-SECRET-KEY-\S+$/m)?.[0];
  if (!publicKey || !privateKey) fail('unexpected age-keygen output; nothing was changed');
  return { publicKey, privateKey };
}

function originRepo() {
  try {
    const url = execFileSync('git', ['remote', 'get-url', 'origin'], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] });
    return url.trim().match(/github\.com[:/]([\w.-]+\/[\w.-]+?)(\.git)?$/)?.[1];
  } catch {
    return undefined;
  }
}

function git(...args) {
  try {
    return execFileSync('git', args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim();
  } catch (e) {
    fail(`git ${args.join(' ')} failed: ${e.stderr?.trim() || e.message}`);
  }
}

function fail(message, code = 1) {
  console.error(`init-template: ${message}`);
  process.exit(code);
}
