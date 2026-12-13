#!/usr/bin/env bash
# Deterministic test for .githooks: temp repo, core.hooksPath -> the hooks dir, stub mvnw and gitleaks that log their args.
set -uo pipefail
hooks="$(cd "${HOOKS:-$(dirname "$0")/..}" && pwd)"
sandbox="$(mktemp -d)"
trap 'rm -rf "$sandbox"' EXIT
repo="$sandbox/repo" log="$sandbox/mvnw.log" glog="$sandbox/gitleaks.log" jlog="$sandbox/java-home.log"
fails=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1"; fails=$((fails + 1)); }
check() { if eval "$2"; then pass "$1"; else fail "$1"; fi; }
expect_ok()   { if "${@:2}" >"$sandbox/out" 2>&1; then pass "$1"; else fail "$1"; cat "$sandbox/out"; fi; }
expect_fail() { if "${@:2}" >"$sandbox/out" 2>&1; then fail "$1"; else pass "$1"; fi; }

git init -q -b main "$repo"
cd "$repo" || exit 1
git config user.email t@t && git config user.name t && git config core.hooksPath "$hooks" && git config core.autocrlf false
export XDG_CONFIG_HOME="$sandbox/xdg"
cat > mvnw <<STUB
#!/usr/bin/env bash
echo "\$*" >> "$log"
if [[ -n "\${STUB_OFFLINE_MISSING:-}" && " \$* " == *" -o "* ]]; then
    echo "Cannot access central in offline mode and the artifact x has not been downloaded"; exit 1
fi
if [[ -n "\${STUB_FAIL:-}" ]]; then echo "\$STUB_FAIL"; exit 1; fi
STUB
chmod +x mvnw
mkdir -p .claude/hooks scripts "$sandbox/bin"
printf '%s\n' "echo sourced >> '$jlog'" '[ -z "${STUB_JAVA_HOME_FAIL:-}" ]' > .claude/hooks/java-home.sh
printf '#!/bin/sh\necho "$*" >> "%s"\n[ -z "$STUB_GITLEAKS_FAIL" ] || { echo "Finding: AKIA..."; exit 1; }\n' "$glog" > "$sandbox/bin/gitleaks"
chmod +x "$sandbox/bin/gitleaks"
export PATH="$sandbox/bin:$PATH"
git add mvnw .claude && git commit -q -m "chore: seed" 2>/dev/null || { echo "seed commit failed"; exit 1; }

first="$sandbox/first"
git init -q -b main "$first" && git -C "$first" config core.hooksPath "$hooks" && git -C "$first" config user.email t@t && git -C "$first" config user.name t
cp mvnw "$first/" && mkdir -p "$first/.claude/hooks" && cp .claude/hooks/java-home.sh "$first/.claude/hooks/"
echo 'class F {}' > "$first/F.java" && git -C "$first" add -A
: > "$log"
expect_ok "first commit in an empty repo" git -C "$first" commit -q -m "feat: first"
check "first commit skips Spotless" "[ ! -s '$log' ]"

echo 'class A {}' > A.java && git add A.java
: > "$log" && : > "$jlog"
expect_ok "java commit without origin/main" git commit -q -m "feat(core): add A"
check "no origin/main checks the whole repo" "[[ \"\$(head -n1 '$log')\" == '-B -q -o -Dspotless.ratchetFrom= spotless:check' ]]"
check "gitleaks scans the staged changes" "grep -q -- 'git --pre-commit --staged' '$glog'"
git update-ref refs/remotes/origin/main HEAD

echo 'class A1 {}' > A1.java && git add A1.java
: > "$log" && : > "$jlog"
expect_ok "java commit runs spotless:check" git commit -q -m "feat(core): add A1"
check "first run is offline with the ratchet" "[[ \"\$(head -n1 '$log')\" == '-B -q -o spotless:check' ]]"
check "mvnw never gets test" "! grep -qw 'test' '$log'"
check "java commit sources java-home.sh" "[[ -s '$jlog' ]]"

echo 'class B {}' > B.java && git add B.java
: > "$log"
STUB_OFFLINE_MISSING=1 expect_ok "offline miss retries online" git commit -q -m "feat: add B"
check "second run is online" "[[ \"\$(sed -n 2p '$log')\" == '-B -q spotless:check' ]]"

echo 'class B1 {}' > B1.java && git add B1.java
STUB_JAVA_HOME_FAIL=1 expect_ok "java-home.sh returning non-zero does not abort" git commit -q -m "feat: add B1"

echo 'class D {}' > D.java && git add D.java
STUB_FAIL="The following files had format violations: D.java" expect_fail "format violation fails" git commit -q -m "feat: d"
check "format violation shows output and the apply hint" "grep -q 'format violations' '$sandbox/out' && grep -q 'spotless:apply' '$sandbox/out'"
STUB_FAIL="Could not transfer artifact x" expect_fail "maven error fails" git commit -q -m "feat: d"
check "maven error shows output without the apply hint" "grep -q 'Could not transfer' '$sandbox/out' && ! grep -q 'spotless:apply' '$sandbox/out'"
git rm -q --cached D.java

echo 'class Z {}' > 'Zażółć.java' && git add 'Zażółć.java'
: > "$log"
expect_ok "non-ASCII java name commits" git commit -q -m "feat: z"
check "non-ASCII java name starts maven" "[[ -s '$log' ]]"

echo x > notes.txt && git add notes.txt
: > "$log" && : > "$jlog"
expect_ok "non-java commit skips maven" git commit -q -m "docs: notes"
check "maven not started" "[[ ! -s '$log' ]]"
check "java-home.sh not sourced" "[[ ! -s '$jlog' ]]"

echo k > key.txt && git add key.txt
STUB_GITLEAKS_FAIL=1 expect_fail "gitleaks finding blocks the commit" git commit -q -m "chore: key"
check "gitleaks block is explained" "grep -q 'gitleaks found a secret' '$sandbox/out'"
no_gitleaks=$(tr ':' '\n' <<<"$PATH" | while IFS= read -r d; do [ -e "$d/gitleaks" ] || [ -e "$d/gitleaks.exe" ] || printf '%s:' "$d"; done)
PATH="$no_gitleaks" expect_fail "missing gitleaks fails with an install hint" git commit -q -m "chore: key"
check "install hint names bootstrap" "grep -q 'gitleaks not found. Install: bash bootstrap.sh' '$sandbox/out'"
git rm -q --cached key.txt

echo y >> notes.txt && git add notes.txt
expect_ok "multi-scope accepted" git commit -q -m "refactor(api,core): x"
echo z >> notes.txt && git add notes.txt
expect_fail "non-conventional rejected" git commit -q -m "E01: foo"
check "rejected by commit-msg" "grep -q 'not a Conventional Commit' '$sandbox/out'"
git commit -q -m "docs: z" 2>/dev/null

mkdir -p "$XDG_CONFIG_HOME/git/hooks"
printf '#!/bin/sh\necho personal-hook-ran\n[ -z "$STUB_PERSONAL_FAIL" ]\n' > "$XDG_CONFIG_HOME/git/hooks/pre-commit"
chmod +x "$XDG_CONFIG_HOME/git/hooks/pre-commit"
echo p > p.txt && git add p.txt
expect_ok "personal hook runs" git commit -q -m "chore: p"
check "personal hook output shown" "grep -q personal-hook-ran '$sandbox/out'"
echo q > q.txt && git add q.txt
STUB_PERSONAL_FAIL=1 expect_fail "failing personal hook blocks the commit" git commit -q -m "chore: q"
rm -rf "$XDG_CONFIG_HOME/git"
expect_ok "no personal hook: commit passes" git commit -q -m "chore: q"

echo 'class C {}' > C.java && git add C.java
MVN=./nope expect_fail "missing maven launcher fails" git commit -q -m "feat: c"
check "missing launcher named" "grep -q './nope not found' '$sandbox/out'"
git rm -q --cached C.java

git init -q --bare "$sandbox/origin.git" && git remote add origin "$sandbox/origin.git"
expect_ok "pre-push without an export passes" git push -q origin HEAD:refs/heads/main
check "pre-push asks for a first export" "grep -q 'no Hindsight memory export yet' '$sandbox/out'"
old=$(GIT_COMMITTER_DATE='2000-01-01T00:00:00Z' git commit-tree "$(git mktree </dev/null)" -m old)
git update-ref refs/heads/hindsight-memory "$old"
expect_ok "pre-push with a stale export passes" git push -q origin HEAD:refs/heads/main
check "pre-push warns about the stale export" "grep -qE 'export is [0-9]+ days old' '$sandbox/out'"
git update-ref refs/heads/hindsight-memory "$(git commit-tree "$(git mktree </dev/null)" -m new)"
expect_ok "pre-push with a fresh export passes" git push -q origin HEAD:refs/heads/main
check "pre-push is silent for a fresh export" "[[ ! -s '$sandbox/out' ]]"

echo "---"
[[ $fails -eq 0 ]] && echo "ALL PASSED" || echo "$fails FAILED"
exit "$fails"
