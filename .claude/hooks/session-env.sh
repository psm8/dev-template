#!/usr/bin/env bash
# SessionStart (every source: startup, resume, clear, compact): writes the project env into $CLAUDE_ENV_FILE, which Claude Code
# sources before every Bash call, so no subagent retypes JAVA_HOME/Testcontainers flags. No MSYS_NO_PATHCONV:
# it stops Git Bash converting /c/... paths for every Windows program, which breaks ./mvnw (and java -cp /c/...) in a session. Prints nothing when the
# JDK matches .java-version; otherwise java-home.sh's warning goes to stdout (session context) and JAVA_HOME is not written.
[ -n "${CLAUDE_ENV_FILE:-}" ] || exit 0
cat > /dev/null
. "$(dirname "$0")/java-home.sh" 2>&1
{
  [ -z "${JAVA_HOME_MATCHED:-}" ] || printf 'export JAVA_HOME=%q\nexport PATH="$JAVA_HOME/bin:$PATH"\n' "$JAVA_HOME"
  echo 'export TESTCONTAINERS_RYUK_DISABLED=true GIT_TERMINAL_PROMPT=0 GCM_INTERACTIVE=never'
} >> "$CLAUDE_ENV_FILE"
