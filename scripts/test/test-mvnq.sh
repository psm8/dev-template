#!/usr/bin/env bash
# Offline test for scripts/mvnq: fake ./mvnw in a throwaway git repo.
# Usage: scripts/test/test-mvnq.sh [work-dir]   (default: a mktemp dir)
set -euo pipefail
mvnq=$(cd "$(dirname "$0")/.." && pwd)/mvnq
if [ -n "${1:-}" ]; then work=$1; else work=$(mktemp -d); trap 'rm -rf "$work"' EXIT; fi
repo=$work/repo
rm -rf "$repo" && mkdir -p "$repo/scripts" && cd "$repo"
git init -q .
cp "$mvnq" scripts/mvnq

cat > mvnw <<'MVNW'
#!/usr/bin/env bash
echo "args: $*"
echo "[INFO] Reactor Summary for demo 1.0:"
echo "[INFO] demo-core .......... ${FAKE_RC:-1}"
# FAKE_MANY=n writes n failing reports with long names: their joined paths pass 32 KB.
[ "${FAKE_MANY:-0}" = 0 ] || mkdir -p many/target/surefire-reports
for ((i = 1; i <= ${FAKE_MANY:-0}; i++)); do
  echo "<testcase classname=\"M$i\" name=\"t\"><failure message=\"x\"/></testcase>" \
    > "many/target/surefire-reports/TEST-com.example.a.long.package.name.to.pass.the.windows.command.line.limit.SomeLongTestClassName$i.xml"
done
if [ "${FAKE_RC:-1}" = 0 ]; then echo "[INFO] BUILD SUCCESS"; exit 0; fi
mkdir -p core/target/surefire-reports
cat > core/target/surefire-reports/TEST-x.xml <<'XML'
<testsuite name="A"><testcase classname="A" name="ok"/><testcase classname="A" name="b"><failure message="m"/></testcase><testcase classname="A" name="c"><failure message="&#10;expected: 2&#10; but was: 1&#x0A;"/></testcase></testsuite>
XML
echo "[INFO] BUILD FAILURE"
echo "[ERROR] boom"
printf '\tat com.example.A.b(A.java:1)\n'
echo "[INFO] noise after the error"
exit 1
MVNW
chmod +x mvnw

fail() { echo "FAIL: $*"; echo "--- output:"; echo "$out"; exit 1; }
has() { grep -qF -- "$1" <<<"$out" || fail "missing '$1'"; }

# Case 1: failing build keeps rc, prints the error and the failed test, writes last-build.json (_CONTRACT 5.1).
set +e; out=$(MVN=./mvnw scripts/mvnq test); rc=$?; set -e
[ "$rc" = 1 ] || fail "case 1 rc=$rc"
has 'EXIT=1'; has '[ERROR] boom'; has 'A#b: m'; has 'A#c: expected: 2 but was: 1'; has 'Reactor Summary'
grep -q 'at com.example' <<<"$out" && fail "stack frame not stripped"
grep -q 'noise after' <<<"$out" && fail "[INFO] line inside an error block"
node -e 'const j = require("./.logs/last-build.json");
  const keys = "tool,args,cwd,startedAt,durationMs,exitCode,log,failedTests";
  if (Object.keys(j).join() !== keys || j.tool !== "mvnq" || j.exitCode !== 1 || j.args.at(-1) !== "test"
    || j.failedTests.join("|") !== "A#b: m|A#c: expected: 2 but was: 1" || !/^\.logs\/mvn-/.test(j.log) || !(j.durationMs >= 0)
    || j.cwd.includes("\\") || isNaN(Date.parse(j.startedAt))) process.exit(1)' || fail "last-build.json"
[ ! -e .logs/last-build.json.tmp ] || fail "temp file left behind"
echo "ok 1 failing build"

# Case 2: green build exits 0; the stale report from case 1 is not reported.
set +e; out=$(FAKE_RC=0 MVN=./mvnw scripts/mvnq test); rc=$?; set -e
[ "$rc" = 0 ] || fail "case 2 rc=$rc"
has 'EXIT=0'
grep -q 'A#b' <<<"$out" && fail "stale report reported"
echo "ok 2 green build"

# Case 3: a failure with no Maven summary or [ERROR] line (bad JAVA_HOME, missing mvnw) shows the log tail.
mkdir -p "bin dir" && printf '#!/usr/bin/env bash\necho "The JAVA_HOME environment variable is not defined correctly"\nexit 1\n' > "bin dir/mvn"
chmod +x "bin dir/mvn"
set +e; out=$(MVN="$PWD/bin dir/mvn" scripts/mvnq test); rc=$?; set -e
[ "$rc" = 1 ] || fail "case 3 rc=$rc"
has 'JAVA_HOME environment variable'; has 'EXIT=1'
set +e; out=$(MVN=./missing scripts/mvnq test); rc=$?; set -e
[ "$rc" = 127 ] || fail "case 3 missing mvn rc=$rc"
has 'No such file or directory'
echo "ok 3 unreported failure shows the log tail; MVN path with a space works"

# Case 4: outside a git repo mvnq stops before creating .logs/.
mkdir -p "$work/nogit" && cd "$work/nogit" && rm -rf .logs
set +e; out=$(GIT_CEILING_DIRECTORIES=$work MVN=./mvnw "$repo/scripts/mvnq" test 2>&1); rc=$?; set -e
[ "$rc" = 2 ] && [ ! -e .logs ] || fail "case 4 rc=$rc"
cd "$repo"
echo "ok 4 outside a git repo exits 2"

# Case 5: a java-home.sh that reads unset JAVA_HOME (no JDK found) does not kill mvnq under set -u.
# shellcheck disable=SC2016  # $JAVA_HOME is expanded by the stub, not here
mkdir -p .claude/hooks && echo 'echo "jh: [$JAVA_HOME]" >&2' > .claude/hooks/java-home.sh
set +e; out=$(env -u JAVA_HOME FAKE_RC=0 MVN=./mvnw scripts/mvnq test 2>&1); rc=$?; set -e
[ "$rc" = 0 ] || fail "case 5 rc=$rc"
has 'jh: []'; has 'EXIT=0'
rm -r .claude
echo "ok 5 java-home.sh sourced with JAVA_HOME unset"

# Case 6: Spotless ratchet falls back to the whole repo only when origin/main is missing.
set +e; out=$(FAKE_RC=0 MVN=./mvnw scripts/mvnq test); set -e
has 'mvnq: ./mvnw -B -ntp -Dspotless.ratchetFrom= test >'
git -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
git update-ref refs/remotes/origin/main HEAD
set +e; out=$(FAKE_RC=0 MVN=./mvnw scripts/mvnq test); set -e
has 'mvnq: ./mvnw -B -ntp test >'
echo "ok 6 ratchet fallback without origin/main"

# Case 7: only the newest 20 logs survive; 20 stale ones are pre-created so one run is enough.
touch .logs/mvn-20000101-000000-{01..20}.log
FAKE_RC=0 MVN=./mvnw scripts/mvnq test >/dev/null
n=$(find .logs -maxdepth 1 -name 'mvn-*.log' | wc -l)
[ "$n" -eq 20 ] && [ ! -e .logs/mvn-20000101-000000-01.log ] || { out="$n logs: $(ls .logs)"; fail "case 7"; }
echo "ok 7 log rotation"

# Case 8: report paths reach node through stdin, so 350 reports (about 50 KB of paths) do not overflow argv.
set +e; out=$(FAKE_MANY=350 MVN=./mvnw scripts/mvnq test 2>&1); rc=$?; set -e
[ "$rc" = 1 ] || fail "case 8 rc=$rc"
node -e 'const j = require("./.logs/last-build.json"); if (j.failedTests.filter(t => /^M\d+#t: x$/.test(t)).length !== 350) process.exit(1)' \
  || fail "case 8 last-build.json lacks the 350 failed tests"
echo "ok 8 350 reports through stdin"
