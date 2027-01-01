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
[ -z "$base_sha" ] && base_sha="$head_sha"

up_version="$(git show "upstream/main:$UPSTREAM_PATH/plugin.toml" 2>/dev/null | sed -n 's/^version = "\(.*\)"/\1/p')"
our_version="$(sed -n 's/^version = "\(.*\)"/\1/p' plugin.toml)"
changes="$(git log --oneline "$base_sha..$head_sha" -- "$UPSTREAM_PATH/" 2>/dev/null)"

{
    echo "# Upstream report $(date '+%Y-%m-%d %H:%M')"
    echo
    echo "- upstream head: \`${head_sha:0:7}\` (plugin version ${up_version:-?})"
    echo "- our fork:      version ${our_version:-?}"
    echo "- compared from: \`${base_sha:0:7}\`"
    echo
    if [ -z "$changes" ]; then
        echo "No changes to \`$UPSTREAM_PATH/\` since \`${base_sha:0:7}\`."
        if [ "$base_sha" != "$head_sha" ]; then
            echo
            echo "Upstream moved to \`${head_sha:0:7}\`, but the changes touched other plugins only."
        fi
    else
        echo "## Commits touching $UPSTREAM_PATH/"
        echo '```'
        printf '%s\n' "$changes" | sed 's/^/  /'
        echo '```'
        echo
        echo "## Files"
        echo '```'
        git diff --stat "$base_sha" "$head_sha" -- "$UPSTREAM_PATH/"
        echo '```'
        echo
        echo "## What to do"
        echo "Read the diff, then port what is worth keeping into this fork:"
        echo '```sh'
        echo "git diff $base_sha $head_sha -- $UPSTREAM_PATH/"
        echo '```'
    fi
} > "$OUT"

echo "$head_sha" > "$STATE_FILE"
cat "$OUT"
