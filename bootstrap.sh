#!/usr/bin/env bash
# Sets up this clone on any machine (Git Bash, Linux, macOS); safe to rerun. One line per item: OK, FIXED or MISSING.
# Installs what it can, prints the command for what it cannot, then imports the Hindsight memory when an age
# key is present (HINDSIGHT_AGE_KEY_FILE or ~/.config/dev-template/age.key). Exits 1 when anything is MISSING.
set -uo pipefail
cd "$(dirname "$0")" || exit 1
# Without this check a copy nested in another repo would rewrite that repo's config.
[ "$(git rev-parse --show-toplevel 2>/dev/null)" -ef . ] || { echo "bootstrap: $PWD is not the root of its own git repo" >&2; exit 1; }

missing=0
line() { printf '%-18s %-8s %s\n' "$1" "$2" "${3:-}"; [ "$2" != MISSING ] || missing=1; }

# Installs a CLI with the platform's package manager; prints the command when it cannot.
install_tool() {
  local bin=$1 winget_id=$2 brew=$3 other=$4
  if command -v "$bin" >/dev/null; then line "$bin" OK; return; fi
  case "$(uname -s)" in
    MINGW* | MSYS*)
      if command -v winget >/dev/null && winget install --id "$winget_id" -e --silent --accept-source-agreements --accept-package-agreements >/dev/null 2>&1; then
        line "$bin" FIXED "winget $winget_id; open a new shell to get it on PATH"
      else line "$bin" MISSING "winget install --id $winget_id -e"; fi ;;
    Darwin)
      if command -v brew >/dev/null && brew install "$brew" >/dev/null 2>&1; then line "$bin" FIXED "brew $brew"
      else line "$bin" MISSING "brew install $brew"; fi ;;
    *) line "$bin" MISSING "$other" ;;
  esac
}

if [ "$(git config core.hooksPath)" = .githooks ]; then line "git hooks" OK .githooks
else git config core.hooksPath .githooks && line "git hooks" FIXED "core.hooksPath=.githooks"; fi

major=$(tr -dc '0-9' < .java-version)
set +u; . .claude/hooks/java-home.sh 2>/dev/null; set -u
if [ -n "${JAVA_HOME_MATCHED:-}" ]; then line "jdk $major" OK "$JAVA_HOME"
else line "jdk $major" MISSING "winget install EclipseAdoptium.Temurin.$major.JDK | brew install --cask temurin@$major | sdk install java $major-tem; or set PROJECT_JAVA_HOME"; fi

install_tool gitleaks Gitleaks.Gitleaks gitleaks "apt install gitleaks, or a binary from github.com/gitleaks/gitleaks/releases"
install_tool age FiloSottile.age age "age >= 1.3 from github.com/FiloSottile/age/releases (distro packages may be older)"

if ! node -e 'const [a,b]=process.versions.node.split(".").map(Number); process.exit(a>22||(a===22&&b>=12)?0:1)' 2>/dev/null; then
  line node MISSING "Node >= 22.12: winget install OpenJS.NodeJS.LTS | brew install node"
else
  line node OK "$(node -v)"
  if [ node_modules/.package-lock.json -nt package-lock.json ]; then line "node tools" OK "openspec, openspec-matt, skills"
  elif npm ci --no-audit --no-fund >/dev/null 2>&1; then line "node tools" FIXED "npm ci: openspec, openspec-matt, skills"
  else line "node tools" MISSING "npm ci failed; run it to see why"; fi

  if npx --no -- skills install --frozen-lockfile -a claude-code >/dev/null 2>&1; then
    rm -rf .agents # the restore also fills the universal .agents/skills, which Claude Code does not read
    if git diff --quiet --ignore-cr-at-eol -- .claude/skills 2>/dev/null && [ -z "$(git ls-files -o --exclude-standard -- .claude/skills)" ]; then
      git checkout -q -- .claude/skills # same content; the CLI writes CRLF on Windows
      line skills OK "matches skills-lock.json"
    else line skills FIXED "restored from skills-lock.json; review git status"; fi
  else line skills MISSING "npx skills install --frozen-lockfile -a claude-code"; fi

  # OpenSpec's own skills (openspec-propose, -apply-change, ...) install once per machine.
  if [ -d "$HOME/.claude/skills/openspec-propose" ]; then line "openspec skills" OK
  elif npx --no -- openspec init --scope global --tools claude --no-animation >/dev/null 2>&1; then line "openspec skills" FIXED "$HOME/.claude/skills/openspec-*"
  else line "openspec skills" MISSING "npx openspec init --scope global --tools claude"; fi

  if [ -f "$HOME/.hindsight/coding-agents/dist/claude-hook.js" ]; then line hindsight OK "$HOME/.hindsight/coding-agents"
  elif npx -y @vectorize-io/hindsight-coding-agents install claude-code --server daemon >/dev/null 2>&1; then line hindsight FIXED "plugin installed for Claude Code (local daemon)"
  else line hindsight MISSING "npx @vectorize-io/hindsight-coding-agents install claude-code --server daemon"; fi
fi

if ! command -v code-review-graph >/dev/null; then
  if { command -v python3 >/dev/null && python3 -m pip install --user -q code-review-graph >/dev/null 2>&1; } ||
     { command -v python >/dev/null && python -m pip install --user -q code-review-graph >/dev/null 2>&1; }; then
    line code-review-graph FIXED "pip install code-review-graph; open a new shell if it is not on PATH"
  else line code-review-graph MISSING "pip install code-review-graph"; fi
fi
if command -v code-review-graph >/dev/null; then
  if [ -d .code-review-graph ]; then line "code graph" OK ".code-review-graph"
  elif code-review-graph build -q >/dev/null 2>&1; then line "code graph" FIXED "built .code-review-graph"
  else line "code graph" MISSING "code-review-graph build"; fi
fi

key=${HINDSIGHT_AGE_KEY_FILE:-$HOME/.config/dev-template/age.key}
if ! git ls-remote --exit-code origin hindsight-memory >/dev/null 2>&1; then line memory OK "no export on origin to import"
elif [ ! -f "$key" ]; then line memory MISSING "put the age private key from your password manager in $key and rerun"
elif ! command -v age >/dev/null; then line memory MISSING "age is needed to decrypt the export; rerun in a new shell"
else
  out=$(HINDSIGHT_AGE_KEY_FILE=$key scripts/memory-import 2>&1); rc=$?
  case $rc in
    0) line memory FIXED "imported the Hindsight bank" ;;
    3) line memory OK "bank already exists; not imported" ;;
    *) line memory MISSING "$(tail -n1 <<<"$out")" ;;
  esac
fi

exit "$missing"
