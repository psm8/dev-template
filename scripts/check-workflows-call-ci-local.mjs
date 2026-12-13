// Fails when a workflow calls a build/lint tool directly instead of scripts/ci-local.sh:
//   - a run: line with mvnw, mvn, npm, npx, lychee or shellcheck in command position
//   - a uses: step of a lychee, shellcheck or zizmor action
// A line ending in "# ci-local-exempt" is allowed (CI-only steps such as a site export). Comment lines are skipped.
// Usage: node scripts/check-workflows-call-ci-local.mjs [workflows dir]   (default .github/workflows)
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

const dir = process.argv[2] ?? ".github/workflows";
const tool = /(^|[;&|("']\s*|\s)(\.\/)?(mvnw|mvn|npm|npx|lychee|shellcheck)(\s|$)/;
const toolAction = /^\s*(?:-\s+)?uses:\s*\S*(lychee|shellcheck|zizmor)/i;
const runKey = /^(\s*)(?:-\s+)?run:\s*(.*)$/;
const violations = [];

if (!existsSync(dir)) {
  console.error(`no such directory: ${dir}`);
  process.exit(2);
}

const report = (file, n, text) => {
  if (!text.includes("# ci-local-exempt")) violations.push(`${file}:${n + 1}: ${text.trim()}`);
};

for (const name of readdirSync(dir).filter((f) => /\.ya?ml$/.test(f)).sort()) {
  const file = join(dir, name);
  const lines = readFileSync(file, "utf8").split(/\r?\n/);
  for (let i = 0; i < lines.length; i++) {
    if (toolAction.test(lines[i])) report(file, i, lines[i]);
    const m = runKey.exec(lines[i]);
    if (!m) continue;
    const keyIndent = lines[i].indexOf("run:");
    const body = [[i, m[2]]];
    if (/^[|>][-+]?\s*$/.test(m[2])) {
      body.length = 0;
      for (let j = i + 1; j < lines.length; j++) {
        const indent = lines[j].search(/\S/);
        if (indent !== -1 && indent <= keyIndent) break;
        body.push([j, lines[j]]);
      }
    }
    for (const [n, text] of body) {
      if (!text.trim().startsWith("#") && tool.test(text.trim())) report(file, n, text);
    }
  }
}

if (violations.length) {
  console.error("Workflows must call scripts/ci-local.sh, not the tools directly (or mark the line # ci-local-exempt):");
  for (const v of violations) console.error(`  ${v}`);
  process.exit(1);
}
console.log(`workflows call ci-local only: ${dir}`);
