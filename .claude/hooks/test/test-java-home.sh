#!/usr/bin/env bash
# Deterministic test for java-home.sh, session-env.sh and the project settings.json. Fake JDKs in a temp dir.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
hooks="$here/.."
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
fails=0
check() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: expected [$3] got [$2]"; fails=$((fails + 1)); fi; }

# Each stub run appends a line to $JH_PROBES when set, so the probe count can be checked.
fake_jdk() {
  mkdir -p "$1/bin"
  printf '#!/bin/sh\n[ -z "$JH_PROBES" ] || echo x >> "$JH_PROBES"\necho "openjdk version \\"%s\\" 2025-09-16" >&2\n' "$2" > "$1/bin/java"
  chmod +x "$1/bin/java"
}
jdk25="$TMP/home/.jdks/jdk-25.0.1"; jdk21="$TMP/home/.jdks/jdk-21"; other="$TMP/elsewhere/jdk"
fake_jdk "$jdk25" 25.0.1; fake_jdk "$jdk21" 21.0.5; fake_jdk "$other" 25

repo="$TMP/repo"
mkdir -p "$repo/.claude/hooks"; cp "$hooks/java-home.sh" "$hooks/session-env.sh" "$repo/.claude/hooks/"
cd "$repo" || exit 1
printf '25\n' > .java-version
run() { env -u CI -u PROJECT_JAVA_HOME HOME="$TMP/home" "$@"; }
# Every caller (pre-commit, ci-local.sh, mvnq, verify-on-stop.sh) sources it under set -euo pipefail.
home_of() { run JAVA_HOME="$jdk21" "$@" bash -euo pipefail -c '. .claude/hooks/java-home.sh; echo $JAVA_HOME'; }

check "PATH JDK 21 is replaced by .java-version 25" "$(home_of)" "$jdk25"
check "java on PATH is the pinned one" \
  "$(run JAVA_HOME="$jdk21" bash -euo pipefail -c '. .claude/hooks/java-home.sh; command -v java')" "$jdk25/bin/java"
check "Ryuk disabled" "$(run bash -c '. .claude/hooks/java-home.sh; echo $TESTCONTAINERS_RYUK_DISABLED')" "true"
check "PROJECT_JAVA_HOME wins" "$(home_of PROJECT_JAVA_HOME="$other")" "$other"
check "CI=true: untouched" "$(home_of CI=true)" "$jdk21"
check "CI=false: still pins" "$(home_of CI=false)" "$jdk25"
check "no JDK found: warns on stderr, JAVA_HOME kept" \
  "$(run HOME="$TMP/nohome" JDK_SEARCH_ROOT="$TMP/nohome" JAVA_HOME="$jdk21" bash -euc '. .claude/hooks/java-home.sh 2>&1 >/dev/null | grep -c "no JDK 25"; echo $JAVA_HOME' | tr '\n' ' ')" "1 $jdk21 "
if command -v cygpath > /dev/null; then
  for form in "$(cygpath -m "$jdk25")" "$(cygpath -w "$jdk25")"; do
    check "Windows-form JAVA_HOME $form: pinned java first on PATH" \
      "$(run JAVA_HOME="$form" bash -euo pipefail -c '. .claude/hooks/java-home.sh; command -v java')" "$jdk25/bin/java"
  done
  check "Windows-form PROJECT_JAVA_HOME: pinned java first on PATH" \
    "$(run PROJECT_JAVA_HOME="$(cygpath -m "$other")" bash -euo pipefail -c '. .claude/hooks/java-home.sh; command -v java')" "$other/bin/java"
fi
probes() { rm -f "$TMP/probes"; run JH_PROBES="$TMP/probes" "$@" bash -euo pipefail -c '. .claude/hooks/java-home.sh' 2>/dev/null; wc -l < "$TMP/probes" | tr -d ' '; }
check "JAVA_HOME already 25: one java -version probe" "$(probes JAVA_HOME="$jdk25")" "1"
check "search from JDK 21: one probe per JDK checked" "$(probes JAVA_HOME="$jdk21")" "2"
check "PROJECT_JAVA_HOME: one probe" "$(probes PROJECT_JAVA_HOME="$other")" "1"
printf '21' > .java-version
check "no-newline .java-version 21 keeps jdk-21" "$(home_of)" "$jdk21"
printf '25\r\n' > .java-version
check "CRLF .java-version resolves 25" "$(home_of)" "$jdk25"
printf '\xef\xbb\xbf 25 \n' > .java-version
check "BOM and spaces in .java-version resolve 25" "$(home_of)" "$jdk25"
printf '{{JAVA_MAJOR}}\n' > .java-version
check "uninitialised template: one clear warning, caller survives" \
  "$(run JAVA_HOME="$jdk21" bash -euo pipefail -c '. .claude/hooks/java-home.sh 2>&1 >/dev/null | grep -c "no major version in"; echo $JAVA_HOME' | tr '\n' ' ')" "1 $jdk21 "
rm .java-version
check "missing .java-version: set -e caller survives, one clear warning" \
  "$(run JAVA_HOME="$jdk21" bash -euo pipefail -c '. .claude/hooks/java-home.sh 2>&1 >/dev/null | grep -c "no major version in"; echo $JAVA_HOME' | tr '\n' ' ')" "1 $jdk21 "
printf '25\n' > .java-version
check "PROJECT_JAVA_HOME on the wrong JDK: warning names PROJECT_JAVA_HOME" \
  "$(run PROJECT_JAVA_HOME="$jdk21" bash -c '. .claude/hooks/java-home.sh 2>&1 >/dev/null' | grep -c "PROJECT_JAVA_HOME=$jdk21 is not JDK 25")" "1"

out=$(run JAVA_HOME="$jdk21" CLAUDE_ENV_FILE="$TMP/env" bash .claude/hooks/session-env.sh < "$here/fixtures/session-start.json")
check "session-env prints nothing" "$out" ""
for want in "JAVA_HOME=" "TESTCONTAINERS_RYUK_DISABLED=true" "GCM_INTERACTIVE=never" "GIT_TERMINAL_PROMPT=0"; do
  check "env file has $want" "$(grep -c "$want" "$TMP/env")" "1"
done
check "env file has no MSYS_NO_PATHCONV (it breaks ./mvnw in a session)" "$(grep -c MSYS_NO_PATHCONV "$TMP/env")" "0"
check "env file, sourced, gives the pinned JDK" \
  "$(run JAVA_HOME="$jdk21" bash -c ". '$TMP/env'; command -v java")" "$jdk25/bin/java"
out=$(run HOME="$TMP/nohome" JDK_SEARCH_ROOT="$TMP/nohome" JAVA_HOME="$jdk21" CLAUDE_ENV_FILE="$TMP/env-nojdk" bash .claude/hooks/session-env.sh < /dev/null)
check "no matching JDK: the warning reaches the session" "$(grep -c 'no JDK 25' <<<"$out")" "1"
check "no matching JDK: wrong-major JAVA_HOME is not written" "$(grep -c 'JAVA_HOME=' "$TMP/env-nojdk")" "0"
check "no matching JDK: the other env lines are written" "$(grep -c 'GCM_INTERACTIVE=never' "$TMP/env-nojdk")" "1"
check "no CLAUDE_ENV_FILE: silent no-op" "$(run bash .claude/hooks/session-env.sh < /dev/null; echo rc=$?)" "rc=0"

if command -v node > /dev/null; then
  check "settings.json: session-env has no matcher (runs on clear/compact too), env block set" "$(node -e '
    const s = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"));
    const e = s.hooks.SessionStart.find(g => g.hooks.some(h => h.command.includes("session-env.sh")));
    console.log(e && !("matcher" in e) && s.env.GIT_TERMINAL_PROMPT === "0" && s.env.GCM_INTERACTIVE === "never" ? "ok" : "bad")
  ' "$hooks/../settings.json")" "ok"
fi

echo; [ $fails -eq 0 ] && echo "ALL PASSED" || { echo "$fails FAILED"; exit 1; }
