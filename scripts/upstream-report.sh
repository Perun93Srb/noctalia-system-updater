#!/usr/bin/env bash
# Report what changed in the upstream system-updater plugin since the last run.
# Usage: scripts/upstream-report.sh [output-file]
set -uo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
UPSTREAM_URL="${UPSTREAM_URL:-https://github.com/noctalia-dev/community-plugins}"
UPSTREAM_PATH="system-updater"
STATE_FILE="$REPO_DIR/.upstream-last-commit"
OUT="${1:-$REPO_DIR/upstream-report.md}"

cd "$REPO_DIR" || exit 1

if ! git remote get-url upstream >/dev/null 2>&1; then
    git remote add upstream "$UPSTREAM_URL" || exit 1
fi
git fetch --quiet upstream main || { echo "fetch failed" >&2; exit 1; }

head_sha="$(git rev-parse upstream/main)"
base_sha="$(cat "$STATE_FILE" 2>/dev/null || true)"
[ -z "$base_sha" ] && base_sha="$(git rev-parse HEAD)"

up_version="$(git show "upstream/main:$UPSTREAM_PATH/plugin.toml" 2>/dev/null | sed -n 's/^version = "\(.*\)"/\1/p')"
our_version="$(sed -n 's/^version = "\(.*\)"/\1/p' plugin.toml)"

{
    echo "# Upstream report $(date '+%Y-%m-%d %H:%M')"
    echo
    echo "- upstream head: \`${head_sha:0:7}\` (plugin version ${up_version:-?})"
    echo "- our fork:     version ${our_version:-?}"
    echo "- compared from: \`${base_sha:0:7}\`"
    echo
    if [ "$base_sha" = "$head_sha" ]; then
        echo "No upstream changes since \`${base_sha:0:7}\`."
    else
        echo "## Commits touching $UPSTREAM_PATH/"
        echo '```'
        git log --oneline "$base_sha..$head_sha" -- "$UPSTREAM_PATH/" | sed 's/^/  /'
        echo '```'
        echo
        echo "## Files"
        echo '```'
        git diff --stat "$base_sha" "$head_sha" -- "$UPSTREAM_PATH/"
        echo '```'
        echo
        echo "## Versions"
        echo "- upstream plugin.toml: ${up_version:-?}"
    fi
} > "$OUT"

echo "$head_sha" > "$STATE_FILE"
cat "$OUT"
