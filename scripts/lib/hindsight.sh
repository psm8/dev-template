# shellcheck shell=bash
# shellcheck disable=SC2034 # branch and work are read by the scripts that source this file
# Sourced by scripts/memory-export and scripts/memory-import: the local Hindsight daemon and this repo's bank.
# HINDSIGHT_URL overrides the daemon, HINDSIGHT_BANK the bank (default coding-agent::<repo dir>, as the plugin names it).
HINDSIGHT_URL=${HINDSIGHT_URL:-http://127.0.0.1:9077}
bank=${HINDSIGHT_BANK:-coding-agent::$(basename "$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")")}
api="$HINDSIGHT_URL/v1/default/banks/$(node -p 'encodeURIComponent(process.argv[1])' "$bank")"
branch=hindsight-memory
# Scratch space inside .git: never committed, never in the shared temp dir (the decrypted bank is private).
work=$(git rev-parse --path-format=absolute --git-path hindsight-tmp)

die() { echo "$(basename "$0"): $*" >&2; exit 1; }
json() { node -e 'const v=JSON.parse(require("fs").readFileSync(0,"utf8"))[process.argv[1]]; if (v == null) process.exit(1); console.log(typeof v === "object" ? JSON.stringify(v) : v)' "$1"; }

for tool in curl node age; do
  command -v "$tool" >/dev/null || die "$tool not found; run bash bootstrap.sh"
done
curl -fsS -m 5 "$HINDSIGHT_URL/health" >/dev/null || die "Hindsight daemon not reachable at $HINDSIGHT_URL (start it, or set HINDSIGHT_URL)"

bank_exists() {
  curl -fsS -G "$HINDSIGHT_URL/v1/default/banks" --data-urlencode "q=$bank" |
    node -e 'process.exit(JSON.parse(require("fs").readFileSync(0,"utf8")).banks.some(b => b.bank_id === process.argv[1]) ? 0 : 1)' "$bank"
}

# Polls an async operation until it ends; prints its result_metadata.
wait_operation() {
  local op=$1 status body
  for _ in $(seq 3600); do
    body=$(curl -fsS "$api/operations/$op")
    status=$(json status <<<"$body")
    case $status in
      completed) json result_metadata <<<"$body" || echo '{}'; return 0 ;;
      failed | cancelled | not_found) die "operation $op $status: $(json error_message <<<"$body" || true)" ;;
    esac
    sleep 2
  done
  die "operation $op still running after 2 hours"
}
