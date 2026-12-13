#!/usr/bin/env bash
# shellcheck disable=SC2034 # variables set here are read inside the check strings
# Deterministic test for verify-on-stop.sh: temp git repo + stub mvnw that logs its args and exits with $STUB_RC.
set -u
here="$(cd "$(dirname "$0")" && pwd)"
kit="$(git -C "$here" rev-parse --show-toplevel)"
settings="$kit/.claude/settings.json"
sb="$(mktemp -d)"
trap 'rm -rf "$sb"' EXIT
mkdir -p "$sb/repo" "$sb/tmp"
repo="$sb/repo" log="$sb/mvn.log"
export CLAUDE_PROJECT_DIR="$repo" TMPDIR="$sb/tmp" STUB_LOG="$log"
unset MVN VERIFY_CMD VERIFY_TIMEOUT VERIFY_SCOPE_FLAGS
fails=0
check() { if eval "$2"; then echo "ok   - $1"; else echo "FAIL - $1"; fails=$((fails + 1)); fi; }
hook() { printf '{"hook_event_name":"Stop","stop_hook_active":%s}' "${1:-false}" | bash "$repo/.claude/hooks/verify-on-stop.sh" >"$sb/out" 2>"$sb/err"; }
calls() { [ -f "$log" ] && wc -l < "$log" || echo 0; }
build() { node -e 'const b=JSON.parse(require("fs").readFileSync(".logs/last-build.json")); process.exit(('"$1"') ? 0 : 1)' "${@:2}"; }

cd "$repo" || exit 1
git init -q && git config user.email t@t && git config user.name t && git config core.autocrlf false
mkdir -p .claude/hooks && cp "$kit/.claude/hooks/verify-on-stop.sh" .claude/hooks/
cp -R "$here/fixtures/." .
chmod +x mvnw
git add -A && git commit -qm init

echo 'x=2' > mod-a/src/main/resources/app.properties
hook
check "1. resources-only change runs '-pl mod-a -am', whole-repo ratchet without origin/main" \
  'grep -qx -- "-q -o -pl mod-a -am -Dspotless.ratchetFrom= -Pformat verify" "$log"'
check "1b. last-build.json follows the mvnq schema with tool=verify" \
  'build "b.tool===\"verify\" && b.exitCode===0 && b.args.join(\" \")===\"-q -o -pl mod-a -am -Dspotless.ratchetFrom= -Pformat verify\" && !isNaN(Date.parse(b.startedAt)) && Number.isInteger(b.durationMs) && b.log===null && b.failedTests.length===0 && b.scope[0]===\"mod-a\" && !b.cwd.includes(\"\\\\\") && !(\"rc\" in b)"'

hook
check "3. unchanged second run hits the stamp" '[ "$(calls)" -eq 1 ]'

echo '<!-- touched -->' >> pom.xml
hook
check "2. root pom change runs the full build" '[ "$(calls)" -eq 2 ] && ! tail -1 "$log" | grep -q -- -pl'

echo 'drop table t;' > mod-b/src/main/resources/V2__x.sql
STUB_RC=1 hook; rc=$?
check "4a. failing build exits 2 with 'failed' on stderr" '[ $rc -eq 2 ] && grep -q failed "$sb/err"'
STUB_RC=1 hook true; rc=$?
check "4b. stop_hook_active=true exits 0 with systemMessage" '[ $rc -eq 0 ] && node -e "JSON.parse(require(\"fs\").readFileSync(process.argv[1])).systemMessage||process.exit(1)" "$sb/out"'
check "6. .logs/last-build.json has exitCode=1" 'build "b.exitCode===1"'

old="$sb/tmp/claude-verify/verify-000000000000-old"
touch -d '8 days ago' "$old"
hook
check "5. stamp older than 7 days is deleted" '[ ! -e "$old" ]'

mkdir -p mod-a/src/main/java && echo 'class A{}' > mod-a/src/main/java/A.java
STUB_FORMAT=mod-a/src/main/java/A.java hook
STUB_FORMAT=mod-a/src/main/java/A.java hook
check "8. after the format profile rewrites a file, the next Stop makes no mvnw call" '[ "$(calls)" -eq 6 ]'

echo 'y=1' > mod-a/src/main/resources/app.properties
cmd9='verify -Dx="a\b"'
VERIFY_CMD="$cmd9" hook
check "9. last-build.json stays valid JSON when VERIFY_CMD has quotes and backslashes" \
  'build "b.args.slice(-2).join(\" \")===process.argv[1]" "$cmd9"'

echo 'y=2' > mod-a/src/main/resources/app.properties
MVN=./no-such-mvn hook; rc=$?
check "10. missing MVN warns through systemMessage and exits 0" \
  '[ $rc -eq 0 ] && node -e "/no-such-mvn/.test(JSON.parse(require(\"fs\").readFileSync(process.argv[1])).systemMessage)||process.exit(1)" "$sb/out" && [ "$(calls)" -eq 7 ]'

git add -A && git commit -qm wip

mkdir -p "$sb/shim" mod-a/src/main/java/p
for i in $(seq 50); do echo "class C$i{}" > "mod-a/src/main/java/p/C$i.java"; done
hook
check "12a. 50 untracked files build once, scoped to mod-a" '[ "$(calls)" -eq 8 ] && tail -1 "$log" | grep -qx -- "-q -o -pl mod-a -am -Dspotless.ratchetFrom= -Pformat verify"'
printf '#!/bin/sh\necho "$*" >> "%s"\nexec "%s" "$@"\n' "$sb/git.log" "$(command -v git)" > "$sb/shim/git"
chmod +x "$sb/shim/git"
PATH="$sb/shim:$PATH" hook
check "12b. stamp hit with 50 untracked files: no mvnw call, git spawns do not grow per file" \
  '[ "$(calls)" -eq 8 ] && [ "$(wc -l < "$sb/git.log")" -le 8 ]'
echo "     (git calls on that Stop: $(wc -l < "$sb/git.log"))"
rm "$sb/shim/git"

echo 'class C1 {}' > mod-a/src/main/java/p/C1.java
printf '#!/bin/sh\nexit 127\n' > "$sb/shim/node"; chmod +x "$sb/shim/node"
STUB_RC=1 PATH="$sb/shim:$PATH" hook true; rc=$?
check "13. without node, a failing build under stop_hook_active=true still exits 0 with systemMessage" \
  '[ $rc -eq 0 ] && [ "$(calls)" -eq 9 ] && node -e "JSON.parse(require(\"fs\").readFileSync(process.argv[1])).systemMessage||process.exit(1)" "$sb/out"'

check "7. settings.json registers verify-on-stop.sh with statusMessage and timeout > VERIFY_TIMEOUT" \
  'node -e "const e=(require(process.argv[1]).hooks?.Stop||[]).flatMap(m=>m.hooks).find(h=>/verify-on-stop\.sh/.test(h.command)); (e && e.statusMessage && e.timeout > 150) || process.exit(1)" "$settings"'

echo "--- mvnw calls:"; cat "$log"; echo "--- last-build.json (removed when node fails, case 13):"; cat .logs/last-build.json 2>/dev/null || echo none
[ $fails -eq 0 ] && echo "PASS" || { echo "$fails FAILED"; exit 1; }
