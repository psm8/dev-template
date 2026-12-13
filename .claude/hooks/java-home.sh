# shellcheck shell=bash
# Sourced, not run: puts the JDK major from .java-version on JAVA_HOME/PATH. No-op under CI (setup-java owns it).
# PROJECT_JAVA_HOME skips the search. Also disables Testcontainers Ryuk (it fails on Docker Desktop/WSL).
# Never returns non-zero and is safe under set -euo pipefail. Costs one java -version probe (about 1 s here) per JDK checked: not for per-tool hooks.
case "${CI:-}" in "" | false | 0)
  _jh_file="$(dirname "${BASH_SOURCE[0]}")/../../.java-version"
  _jh_major=$(cat "$_jh_file" 2>/dev/null) || true
  _jh_major=${_jh_major//[^0-9.]/}
  _jh_major=${_jh_major%%.*}
  _jh_ok() { [ -x "$1/bin/java" ] && "$1/bin/java" -version 2>&1 | grep -E "version \"$_jh_major([.\"+-]|$)" > /dev/null; }
  _jh_good=
  if [ -z "$_jh_major" ]; then
    echo "java-home.sh: no major version in $_jh_file (expected e.g. '25'); JAVA_HOME left as is" >&2
  elif [ -n "${PROJECT_JAVA_HOME:-}" ]; then
    export JAVA_HOME="$PROJECT_JAVA_HOME"
    if _jh_ok "$JAVA_HOME"; then _jh_good=1; else echo "java-home.sh: PROJECT_JAVA_HOME=$PROJECT_JAVA_HOME is not JDK $_jh_major" >&2; fi
  elif _jh_ok "${JAVA_HOME:-/nonexistent}"; then
    _jh_good=1
  else
    # JDK_SEARCH_ROOT replaces the default locations (tests; CI runners ship JDKs in /usr/lib/jvm).
    if [ -n "${JDK_SEARCH_ROOT:-}" ]; then _jh_cands=("$JDK_SEARCH_ROOT"/*"$_jh_major"*)
    else _jh_cands=("$HOME"/.jdks/*-"$_jh_major"* /usr/lib/jvm/*"$_jh_major"* /c/Program\ Files/*/jdk-"$_jh_major"*); fi
    for _jh_c in "${_jh_cands[@]}"; do
      if _jh_ok "$_jh_c"; then export JAVA_HOME="$_jh_c"; _jh_good=1; break; fi
    done
    if [ -z "$_jh_good" ]; then echo "java-home.sh: no JDK $_jh_major in ~/.jdks, /usr/lib/jvm or Program Files; set PROJECT_JAVA_HOME" >&2; fi
  fi
  if [ -n "$_jh_good" ]; then
    # A C:/ or C:\ JAVA_HOME puts "C" and "/.../bin" on PATH (':' splits it), so the old java stays first: convert it.
    case "$JAVA_HOME" in [A-Za-z]:[/\\]*) ! command -v cygpath > /dev/null || JAVA_HOME=$(cygpath -u "$JAVA_HOME") || true ;; esac
    export PATH="$JAVA_HOME/bin:$PATH"
  fi
  # shellcheck disable=SC2034 # read by session-env.sh, which writes JAVA_HOME only when it matched
  JAVA_HOME_MATCHED=$_jh_good
  export TESTCONTAINERS_RYUK_DISABLED=true
  unset -f _jh_ok; unset _jh_file _jh_major _jh_c _jh_good
  ;;
esac
