#!/usr/bin/env bash
# Lightweight ESTAR ADIBA -> GitHub sync script for an Italian Raspberry Pi (e.g. Pi Zero 2 W).
#
# Security model:
#   - Strictly outbound-only (HTTPS to ESTAR/OSM + SSH to github.com).
#   - Uses a repo-scoped GitHub SSH Deploy Key (~/.ssh/scelta_medico_deploy_key by default).
#   - Zero external Python dependencies (Python 3 stdlib only, ~30 MB RAM).
#
# Usage:
#   ./scripts/pi_sync.sh           # Smart sync (commits & pushes only if doctors/slots changed)
#   ./scripts/pi_sync.sh --force   # Commit & push even if only generatedAt timestamp changed

set -euo pipefail

FORCE=false
for arg in "$@"; do
  case "$arg" in
    --force) FORCE=true ;;
    *)
      echo "Unknown argument: $arg" >&2
      echo "Usage: $0 [--force]" >&2
      exit 2
      ;;
  esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
LOCK_FILE="${PI_SYNC_LOCK:-/tmp/scelta_medico_pi_sync.lock}"
DEPLOY_KEY="${DEPLOY_KEY_PATH:-$HOME/.ssh/scelta_medico_deploy_key}"

# Prevent overlapping cron runs
exec 9>"$LOCK_FILE"
if ! flock -n 9; then
  echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] Another pi_sync.sh run is already active; exiting."
  exit 0
fi

cd "$REPO_DIR"

if [ -f "$DEPLOY_KEY" ]; then
  export GIT_SSH_COMMAND="ssh -i $DEPLOY_KEY -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new"
fi

echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] Pulling latest main..."
git fetch origin main
git checkout main
git pull --rebase --autostash origin main

TMP_PREV="$(mktemp /tmp/prev_medici.XXXXXX.json)"
trap 'rm -f "$TMP_PREV"' EXIT

python3 - "$TMP_PREV" <<'PY'
import json, pathlib, sys
p = pathlib.Path("assets/data/toscana_medici.json")
data = json.loads(p.read_text(encoding="utf-8")) if p.exists() else {}
pathlib.Path(sys.argv[1]).write_text(
    json.dumps(data.get("medici", []), sort_keys=True, separators=(",", ":")),
    encoding="utf-8",
)
PY

echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] Fetching live ESTAR ADIBA data..."
python3 scripts/sync_toscana_medici.py \
  --require-live \
  --cache data/geocode_cache.json \
  --overrides data/address_overrides.json \
  --review data/needs_review.json \
  --output assets/data/toscana_medici.json \
  --workers 1 \
  --photon-rps 1.2

DATA_CHANGED="$(python3 - "$TMP_PREV" <<'PY'
import json, pathlib, sys
prev = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
curr = json.dumps(
    json.loads(pathlib.Path("assets/data/toscana_medici.json").read_text(encoding="utf-8")).get("medici", []),
    sort_keys=True,
    separators=(",", ":"),
)
print("true" if prev != curr else "false")
PY
)"

if [ "$DATA_CHANGED" = "true" ] || [ "$FORCE" = "true" ]; then
  git add assets/data/toscana_medici.json data/geocode_cache.json data/needs_review.json
else
  # Restore timestamp-only dataset rewrite so working tree stays clean
  git checkout -- assets/data/toscana_medici.json data/needs_review.json
  git add data/geocode_cache.json
fi

if git diff --cached --quiet; then
  echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] No doctor/slot changes from ESTAR; skipping commit & push."
  exit 0
fi

STAMP="$(date -u +%Y-%m-%d_%H:%M_UTC)"
git commit -m "chore(data): sync ESTAR Tuscany doctors ($STAMP)"
git push origin main
echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] Pushed updated ESTAR snapshot to origin/main."
