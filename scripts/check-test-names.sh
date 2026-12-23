#!/usr/bin/env bash
# Fails on a test method whose name is not subject_precondition_outcome (CODING_STANDARDS.md): exactly three
# lowerCamelCase parts, and no filler word (when, given, should, then, is, a, an, the) as a camelCase word in any part.
# Usage: scripts/check-test-names.sh [dir...]   (default: every src/test/java under the repo)
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

if [ $# -eq 0 ]; then
  mapfile -t dirs < <(git ls-files -- '*src/test/java/*.java' | sed -E 's#(src/test/java)/.*#\1#' | sort -u)
else
  dirs=("$@")
fi
[ ${#dirs[@]} -gt 0 ] || exit 0

find "${dirs[@]}" -name '*.java' -print0 | xargs -0 awk '
  function check(name,   parts, n, i, words, w, k) {
    n = split(name, parts, "_")
    if (n != 3) return "has " n " part(s), needs subject_precondition_outcome"
    for (i = 1; i <= 3; i++) {
      if (parts[i] !~ /^[a-z][A-Za-z0-9]*$/) return "part \"" parts[i] "\" is not lowerCamelCase"
      w = parts[i]
      gsub(/[A-Z]/, " &", w)
      gsub(/[0-9]+/, " & ", w)
      k = split(tolower(w), words, " ")
      for (; k > 0; k--) if (words[k] in FILLER) return "has the filler word \"" words[k] "\""
    }
    return ""
  }
  BEGIN { split("when given should then is a an the", f, " "); for (i in f) FILLER[f[i]] = 1 }
  FNR == 1 { pending = 0 }
  /^[[:space:]]*@(Test|ParameterizedTest|RepeatedTest|TestFactory|TestTemplate)([^A-Za-z]|$)/ { pending = 1; next }
  pending && match($0, /void[[:space:]]+[A-Za-z0-9_]+[[:space:]]*\(/) {
    name = substr($0, RSTART, RLENGTH); sub(/^void[[:space:]]+/, "", name); sub(/[[:space:]]*\($/, "", name)
    problem = check(name)
    if (problem != "") { printf "%s:%d: %s %s\n", FILENAME, FNR, name, problem; bad++ }
    pending = 0
  }
  END {
    if (bad) { printf "%d test name(s) break subject_precondition_outcome (CODING_STANDARDS.md)\n", bad > "/dev/stderr"; exit 1 }
  }' || exit 1
