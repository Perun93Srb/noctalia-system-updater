#!/usr/bin/env python3
"""Report upstream changes of tordex/system-updater inside noctalia-dev/community-plugins.

Uses the GitHub REST API filtered by path, so no clone of the 200+ MB catalog is needed.
Needs python3 and network access. Optional: set GITHUB_TOKEN to avoid the anonymous rate limit.
"""
from __future__ import annotations

import json
import os
import re
import sys
import urllib.error
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

REPO = "noctalia-dev/community-plugins"
PLUGIN_PATH = "system-updater"
API = f"https://api.github.com/repos/{REPO}"
RAW = f"https://raw.githubusercontent.com/{REPO}"

REPO_DIR = Path(__file__).resolve().parent.parent
STATE_FILE = REPO_DIR / ".upstream-last-commit"
OUT_FILE = Path(sys.argv[1]) if len(sys.argv) > 1 else REPO_DIR / "upstream-report.md"


def api(path: str):
    headers = {"Accept": "application/vnd.github+json", "User-Agent": "noctalia-system-updater-fork"}
    token = os.environ.get("GITHUB_TOKEN")
    if token:
        headers["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(f"{API}{path}", headers=headers)
    with urllib.request.urlopen(req, timeout=30) as resp:
        return json.load(resp)


def raw(path: str, sha: str = "main") -> str:
    req = urllib.request.Request(f"{RAW}/{sha}/{path}", headers={"User-Agent": "noctalia-system-updater-fork"})
    with urllib.request.urlopen(req, timeout=30) as resp:
        return resp.read().decode("utf-8", "replace")


def plugin_version(sha: str = "main") -> str:
    try:
        text = raw(f"{PLUGIN_PATH}/plugin.toml", sha)
    except urllib.error.URLError:
        return "?"
    match = re.search(r'^version = "(.*)"', text, re.M)
    return match.group(1) if match else "?"


def local_version() -> str:
    try:
        text = (REPO_DIR / "plugin.toml").read_text(encoding="utf-8")
    except OSError:
        return "?"
    match = re.search(r'^version = "(.*)"', text, re.M)
    return match.group(1) if match else "?"


def main() -> int:
    try:
        commits = api(f"/commits?path={PLUGIN_PATH}&per_page=30")
    except urllib.error.HTTPError as exc:
        print(f"GitHub API error: {exc.code} {exc.reason}", file=sys.stderr)
        return 1
    except urllib.error.URLError as exc:
        print(f"Network error: {exc.reason}", file=sys.stderr)
        return 1

    if not commits:
        print("No commits found for the plugin path", file=sys.stderr)
        return 1

    head_sha = commits[0]["sha"]
    base_sha = STATE_FILE.read_text(encoding="utf-8").strip() if STATE_FILE.exists() else ""

    new_commits = []
    for commit in commits:
        if base_sha and commit["sha"] == base_sha:
            break
        new_commits.append(commit)

    lines = [
        f"# Upstream report {datetime.now(timezone.utc).strftime('%Y-%m-%d %H:%M UTC')}",
        "",
        f"- upstream path: `{REPO}/{PLUGIN_PATH}`",
        f"- upstream head: `{head_sha[:7]}` (plugin version {plugin_version(head_sha)})",
        f"- our fork:      version {local_version()}",
        f"- compared from: `{base_sha[:7]}`" if base_sha else "- compared from: (no baseline, recording one now)",
        "",
    ]

    if not base_sha:
        lines.append("First run: no baseline was stored, so nothing is reported. The next run will diff against")
        lines.append(f"`{head_sha[:7]}`.")
    elif not new_commits:
        lines.append(f"No changes to `{PLUGIN_PATH}/` since `{base_sha[:7]}`.")
    else:
        lines.append(f"## {len(new_commits)} commit(s) touching `{PLUGIN_PATH}/`")
        lines.append("")
        for commit in new_commits:
            message = commit["commit"]["message"].splitlines()[0]
            author = commit["commit"]["author"]["name"]
            date = commit["commit"]["author"]["date"][:10]
            lines.append(f"- `{commit['sha'][:7]}` {date} {author}: {message}")
        lines.append("")
        lines.append("Read the changes:")
        lines.append("")
        lines.append("```sh")
        lines.append(f"git -C <catalog clone> diff {base_sha} {head_sha} -- {PLUGIN_PATH}/")
        lines.append(f"# or per file, straight from the web:")
        lines.append(f"# https://github.com/{REPO}/compare/{base_sha}...{head_sha}")
        lines.append("```")

    OUT_FILE.write_text("\n".join(lines) + "\n", encoding="utf-8")
    STATE_FILE.write_text(head_sha + "\n", encoding="utf-8")
    print("\n".join(lines))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
