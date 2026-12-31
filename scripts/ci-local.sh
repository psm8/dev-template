#!/usr/bin/env bash
# The checks CI runs. Workflows may only call this script (scripts/check-workflows-call-ci-local.mjs
# enforces it), so local runs and CI cannot drift apart.
# Usage: scripts/ci-local.sh [build] [integration] [docs] [secrets] [workflows] [shell] [links] [audit]
#   [walkthrough-voice] [walkthrough-film]
#   (no args: build integration docs secrets; docs = workflows shell links audit actionlint, hook tests, OpenSpec)
# Tools run at the pinned version: a matching local binary, else the pinned docker image (always the image in CI).
# A tool with neither fails with an install hint; nothing is skipped.
set -euo pipefail
root=$(git rev-parse --show-toplevel)
cd "$root"
# No-op under CI, where setup-java owns the JDK.
. .claude/hooks/java-home.sh

MVN=${MVN:-./mvnw}
ratchet=()
if [ -n "${CI:-}" ]; then
  # CI builds from scratch and checks formatting of the whole repo: a depth-1 checkout has no origin/main.
  export MAVEN_ARGS="${MAVEN_ARGS:-} -Dmaven.build.cache.enabled=false -Dspotless.ratchetFrom="
elif ! git rev-parse -q --verify origin/main >/dev/null; then
  ratchet=(-Dspotless.ratchetFrom=)
fi

LYCHEE_IMAGE=lycheeverse/lychee:0.24.2
SHELLCHECK_IMAGE=koalaman/shellcheck:v0.12.0
ZIZMOR_IMAGE=ghcr.io/zizmorcore/zizmor:1.33.1
GITLEAKS_IMAGE=ghcr.io/gitleaks/gitleaks:v8.30.1

step() { printf '\n== %s\n' "$*"; }

# Repo path as the daemon sees it: Docker Desktop takes C:/..., a daemon inside WSL needs /mnt/c/...
docker_repo_path() {
  case "$(uname -s)" in
    MINGW* | MSYS*)
      if [[ $1 == *"Docker Desktop"* ]]; then pwd -W; else pwd -W | sed -E 's#^([A-Za-z]):#/mnt/\L\1#'; fi ;;
    *) pwd ;;
  esac
}

# Runs the pinned version: the local binary when its --version matches the image tag, else the image with the
# repo mounted. CI always uses the image (runner binaries differ from the pin). An off-pin binary is the last resort
# when there is no docker; 127 with an install hint when neither exists.
# Detached + logs, because attaching loses the output with an old Windows CLI against a WSL daemon.
run_tool() {
  local bin=$1 image=$2 pin os id rc; shift 2
  pin=${image##*:}; pin=${pin#v}
  if [ -z "${CI:-}" ] && command -v "$bin" >/dev/null && grep -qF "$pin" <<<"$("$bin" --version 2>&1)"; then
    "$bin" "$@"
  elif os=$(docker info -f '{{.OperatingSystem}}' 2>/dev/null); then
    id=$(MSYS_NO_PATHCONV=1 docker run -d -v "$(docker_repo_path "$os"):/repo" -w /repo "$image" "$@") || true
    [ -n "$id" ] || { echo "$bin: docker run $image failed" >&2; return 125; }
    rc=$(docker wait "$id")
    docker logs "$id"
    docker rm "$id" >/dev/null
    return "$rc"
  elif command -v "$bin" >/dev/null; then
    echo "WARN $bin: no docker, running $("$bin" --version 2>&1 | head -1) instead of pinned $pin" >&2
    "$bin" "$@"
  else
    case $bin in
      shellcheck) os="winget install koalaman.shellcheck | brew install shellcheck | apt install shellcheck" ;;
      lychee) os="winget install lycheeverse.lychee | brew install lychee" ;;
      gitleaks) os="winget install Gitleaks.Gitleaks | brew install gitleaks" ;;
      *) os="pipx install $bin | brew install $bin" ;;
    esac
    echo "$bin: neither the binary nor docker found. Install: $os (or start Docker)" >&2
    return 127
  fi
}

# Pinned Node CLIs from package-lock.json; reinstalled only when the lockfile changed (always in CI), once per run.
node_tools() {
  [ -n "${NODE_TOOLS_DONE:-}" ] && return
  NODE_TOOLS_DONE=1
  [ -z "${CI:-}" ] && [ node_modules/.package-lock.json -nt package-lock.json ] && return
  step "node tools: npm ci"
  npm ci
}

build() {
  local jv; jv=$(cat .java-version); jv=${jv//[^0-9.]/}; jv=${jv%%.*}
  grep -q "<java.release>$jv</java.release>" pom.xml || {
    echo "build: .java-version ($jv) and pom.xml <java.release> differ; .java-version is the source" >&2
    return 1
  }
  step "build: test names are subject_precondition_outcome"
  scripts/check-test-names.sh
  step "build: $MVN verify (enforcer, -Werror, unit tests, ArchUnit, JaCoCo, Spotless)"
  "$MVN" -B "${ratchet[@]}" verify
}

integration() {
  # Unit tests already ran in build; this job runs failsafe only.
  step "integration: $MVN -Pintegration verify, failsafe only (Testcontainers)"
  "$MVN" -B "${ratchet[@]}" -Pintegration verify -DskipUTs=true -Djacoco.skip=true
  if ls compose*.y*ml >/dev/null 2>&1; then
    step "integration: compose files are valid"
    # Older CLIs (the 20.10 one against a WSL daemon) have only the standalone docker-compose.
    if docker compose version >/dev/null 2>&1; then docker compose config -q; else docker-compose config -q; fi
  fi
}

# The voice needs Windows, containers need Linux in CI, so .github/workflows/film.yml films in two parts.
# WALKTHROUGH_CLIPS: only these clips.
walkthrough-voice() {
  local clips; read -ra clips <<<"${WALKTHROUGH_CLIPS:-}"
  step "walkthrough-voice: speak the texts into walkthroughs/target/voice (Windows)"
  node walkthroughs/run.mjs --voice walkthroughs/target/voice "${clips[@]}"
}

walkthrough-film() {
  local clips; read -ra clips <<<"${WALKTHROUGH_CLIPS:-}"
  step "walkthrough-film: package the application"
  "$MVN" -B "${ratchet[@]}" package -DskipUTs=true
  step "walkthrough-film: browser and ffmpeg"
  npm ci --prefix walkthroughs
  npm exec --prefix walkthroughs -- playwright install --with-deps chromium
  command -v ffmpeg >/dev/null || { sudo apt-get update -qq; sudo apt-get install -y -qq --no-install-recommends ffmpeg; }
  step "walkthrough-film: film into walkthroughs/target/clips"
  node walkthroughs/run.mjs --film walkthroughs/target/clips --voice walkthroughs/target/voice "${clips[@]}"
}

workflows() {
  step "workflows: run: blocks call scripts/ci-local.sh, not the tools directly"
  node scripts/check-workflows-call-ci-local.mjs
}

# Tracked files whose first line is a bash/sh shebang (or a sourced file's shellcheck directive).
shell_files() {
  local f first
  git -c core.quotePath=false ls-files | while IFS= read -r f; do
    [ -f "$f" ] || continue
    first=$(head -n1 "$f")
    if [[ $first =~ ^#!.*[/[:space:]](ba)?sh([[:space:]]|$) || $first == '# shellcheck shell='* ]]; then printf '%s\n' "$f"; fi
  done
}

# Tracked files with a shebang must be 100755: core.fileMode=false on Windows records new scripts as 100644.
exec_bits() {
  local bad
  bad=$(git -c core.quotePath=false ls-files -s | awk -F'\t' '
    $1 ~ /^100644 / { if ((getline first < $2) > 0 && first ~ /^#!/) print $2; close($2) }')
  [ -z "$bad" ] || { printf 'shell: not executable in git, run git add --chmod=+x on:\n%s\n' "$bad" >&2; return 1; }
}

shell() {
  step "shell: exec bits + shellcheck"
  exec_bits
  local files; mapfile -t files < <(shell_files)
  [ ${#files[@]} -eq 0 ] || run_tool shellcheck "$SHELLCHECK_IMAGE" "${files[@]}"
}

links() {
  step "links: lychee (repo-internal links, offline)"
  run_tool lychee "$LYCHEE_IMAGE" --offline --no-progress --include-fragments \
    --exclude-path node_modules --exclude-path target --exclude-path .tmp --exclude-path .claude/skills .
}

audit() {
  step "audit: zizmor workflow security audit (offline)"
  run_tool zizmor "$ZIZMOR_IMAGE" --offline .github/workflows
}

docs() {
  workflows
  shell
  links
  audit
  step "docs: actionlint"
  scripts/actionlint.sh
  step "docs: hook and script tests"
  bash .githooks/test/test-hooks.sh
  bash .claude/hooks/test/test-java-home.sh
  bash .claude/hooks/test/test-verify-on-stop.sh
  bash scripts/test/test-mvnq.sh
  node_tools
  step "docs: OpenSpec validate + openspec-matt lint"
  npx --no -- openspec validate --all --strict --no-interactive
  npx --no -- openspec-matt lint
}

secrets() {
  step "secrets: gitleaks over the full history"
  run_tool gitleaks "$GITLEAKS_IMAGE" git --redact --no-banner .
}


[ $# -gt 0 ] || set -- build integration docs secrets
for job in "$@"; do
  case "$job" in
    build | integration | docs | secrets | workflows | shell | links | audit | walkthrough-voice | walkthrough-film) "$job" ;;
    *) echo "usage: $0 [build] [integration] [docs] [secrets] [workflows] [shell] [links] [audit] [walkthrough-voice] [walkthrough-film]" >&2; exit 2 ;;
  esac
done
step "ci-local: green ($*)"
