#!/usr/bin/env bash
# Stop: if build inputs changed since the last green run, run "$MVN -q -o $VERIFY_CMD" once (module-scoped when possible).
# Formatting lives here, not in a PostToolUse hook: one Maven start costs ~18 s.
# -Pformat (not spotless:apply) keeps it a lifecycle build, so the build cache restores unchanged modules.
# A failure is sent back to Claude once; a second failure in the same stop chain only warns.
set -u
root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
cd "$root" || exit 0
MVN="${MVN:-./mvnw}"
VERIFY_CMD="${VERIFY_CMD:--Pformat verify}"
VERIFY_TIMEOUT="${VERIFY_TIMEOUT:-150}"
VERIFY_SCOPE_FLAGS="${VERIFY_SCOPE_FLAGS:--am}"
# Cheap path first: Stop is synchronous, so a turn with no build-input changes should cost only a few git calls.
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0
paths=(':(glob)**/*.java' ':(glob)**/pom.xml' ':(glob)**/src/*/resources/**' ':(glob)**/*.sql'
       ':(glob)**/src/**/*.properties' ':(glob)**/src/**/*.yml' ':(glob)**/src/**/*.yaml')
changed=$(git diff --name-only HEAD -- "${paths[@]}" 2>/dev/null || git diff --name-only -- "${paths[@]}"
          git ls-files -o --exclude-standard -- "${paths[@]}")
[ -n "$changed" ] || exit 0

# Tracked diff + untracked names and contents, hashed with a fixed number of git spawns.
fingerprint() {
  { git diff HEAD -- "${paths[@]}" 2>/dev/null || git diff -- "${paths[@]}"
    u=$(git ls-files -o --exclude-standard -- "${paths[@]}"); printf '%s\n' "$u"
    [ -z "$u" ] || printf '%s\n' "$u" | git hash-object --stdin-paths; } | git hash-object --stdin
}
repohash=$(printf '%s' "$root" | git hash-object --stdin)
stamp() { echo "$stampdir/verify-${repohash:0:12}-$(fingerprint)"; }
stampdir="${TMPDIR:-${TEMP:-/tmp}}/claude-verify"
[ -e "$(stamp)" ] && exit 0

input=$(cat)
[[ $input =~ \"stop_hook_active\"[[:space:]]*:[[:space:]]*true ]] && active=true || active=false
warn() {
  local m=${1//[[:cntrl:]]/ }; m=${m//\\/\\\\}; m=${m//\"/\\\"}
  printf '{"systemMessage":"%s"}' "$m"; exit 0
}
mkdir -p "$stampdir" && find "$stampdir" -name 'verify-*' -mtime +7 -delete
command -v "$MVN" >/dev/null || warn "verify hook: MVN=$MVN is not an executable or on PATH; nothing was verified."

# Scope to reactor modules when every change sits in a top-level <module> dir that is not itself an aggregator.
modules=()
while read -r p; do
  d="${p%%/*}"
  if [ "$d" = "$p" ] || ! grep -q "<module>$d</module>" pom.xml || grep -q '<modules>' "$d/pom.xml" 2>/dev/null; then modules=(); break; fi
  [[ " ${modules[*]} " == *" $d "* ]] || modules+=("$d")
done <<< "$changed"
scope=()
# shellcheck disable=SC2206 # VERIFY_SCOPE_FLAGS is a word list
[ ${#modules[@]} -gt 0 ] && scope=(-pl "$(IFS=,; echo "${modules[*]}")" $VERIFY_SCOPE_FLAGS)
# No origin/main (new repo, single-branch or shallow clone): spotless formats and checks the whole repo.
ratchet=()
git rev-parse -q --verify origin/main >/dev/null || ratchet=(-Dspotless.ratchetFrom=)
# shellcheck disable=SC2206 # VERIFY_CMD is a word list of goals and simple -D flags
args=(-q -o "${scope[@]}" "${ratchet[@]}" $VERIFY_CMD)

[ -f .claude/hooks/java-home.sh ] && . .claude/hooks/java-home.sh
cmd="$MVN ${args[*]}"
started=$(date +%s%N); started=${started%??????}  # not %3N: see scripts/mvnq
out=$(timeout "$VERIFY_TIMEOUT" "$MVN" "${args[@]}" 2>&1); rc=$?
mkdir -p .logs
node -e 'const fs = require("fs"), [started, rc, scope, head, ...args] = process.argv.slice(1);
  fs.writeFileSync(".logs/last-build.json.tmp", JSON.stringify({tool: "verify", args, cwd: process.cwd().replace(/\\/g, "/"),
    startedAt: new Date(+started).toISOString(), durationMs: Date.now() - started, exitCode: +rc, log: null, failedTests: [],
    scope: scope ? scope.split(" ") : [], head}) + "\n");
  fs.renameSync(".logs/last-build.json.tmp", ".logs/last-build.json")' \
  "$started" "$rc" "${modules[*]}" "$(git rev-parse HEAD 2>/dev/null)" "${args[@]}" || rm -f .logs/last-build.json

# Stamp the post-build state: the format profile may have reformatted files, and that result is what passed.
if [ $rc -eq 0 ]; then touch "$(stamp)"; exit 0; fi
[ $rc -eq 124 ] && warn "verify hook: $cmd took over $VERIFY_TIMEOUT s and was stopped; run it yourself before calling this done."
if printf '%s' "$out" | grep -qiE 'offline mode|cannot access .* in offline|could not resolve dependencies'; then
  warn "verify hook: offline Maven cache is incomplete; run $MVN verify once online."
fi
if [ "$active" = "true" ]; then
  warn "verify hook: $cmd still fails. $(printf '%s' "$out" | grep -E 'ERROR|FAIL' | head -3 | tr '\n' ' ')"
fi
{ echo "$cmd failed. Fix it before stopping, or say clearly that the build is red:"; printf '%s\n' "$out" | grep -vE '^\s*at ' | tail -40; } >&2
exit 2
