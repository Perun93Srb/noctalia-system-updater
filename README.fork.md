# Fork notes

This repository is a **personal fork** of the Noctalia plugin
[`system-updater`](https://github.com/noctalia-dev/community-plugins/tree/main/system-updater)
by **tordex** (MIT). See `NOTICE` and `LICENSE`.

- Plugin id: `ilija/system-updater` (upstream: `tordex/system-updater`)
- Fork version: `2.3.0` (upstream: `2.2.0`)

## Changes over upstream

1. **Paging per adapter.** A list longer than 20 rows is cut at 20, with a
   `Show {n} more` button that expands that adapter. Search results are never
   paged, so a query always shows every match.
2. **Ignored packages.** Every package row has an ignore action; ignored
   packages disappear from the panel and are subtracted from the bar count.
   A banner (`{n} ignored` + `Show all`) restores them. The list lives in the
   plugin state key `ignored` (`{ ["pkg-name"] = true }`), so it survives
   panel reloads and engine restarts.
3. **Collapsible component members.** An update item may carry an optional
   `members` list; the row then shows a `▸` toggle and, when expanded, the
   member names as `├─`/`└─` lines. Adapters that do not emit `members` render
   exactly as before.
4. **Widget count matches the panel.** The bar count is `total - ignored`
   instead of the raw adapter total.
5. Defensive nil guards on `description`, `error_msg`, `actions` and `icon`.

## Adapter extension: `members`

`check_command` may add an optional field to any update item:

```json
{
  "id": "pkg",
  "name": "pkg",
  "from_version": "1.0",
  "to_version": "1.1",
  "members": ["libpkg-core", "libpkg-data"]
}
```

`members` is purely presentational: the plugin still updates `id`, and search
matches `name`/`id`/`description`/`search_terms` as before. Do not repeat
members in `search_terms` unless you want them searchable.

## Using this fork

The plugin is a normal path or git source:

```sh
# path source
git clone https://github.com/Perun93Srb/noctalia-system-updater ~/noctalia-plugins/system-updater
noctalia msg plugins enable ilija/system-updater

# or a git source
noctalia msg plugins source add git https://github.com/Perun93Srb/noctalia-system-updater
```

Adapters keep working unchanged; only `plugin.toml` `id`, the pid/done markers
in `service.luau` and the panel id in `widget.luau` were retargeted.

## Syncing with upstream

```sh
git remote add upstream https://github.com/noctalia-dev/community-plugins
git fetch upstream
git checkout -b upstream-sync upstream/main
git checkout main -- .        # or: git merge upstream/main into a sync branch
```

Take only changes under `system-updater/`, and re-apply the plugin id
(`ilija/system-updater`) plus the three fork features above.

## Notes learned the hard way

- **Path source needs the folder to match the id.** With `id = "ilija/system-updater"`,
  the plugin must live in a folder named `system-updater` (`~/noctalia-plugins/system-updater`).
  A folder named `system-updater-fork` makes the engine fail with
  `parse error: File could not be opened for reading`.
- **Entry ids differ from entry names.** The bar widget is `ilija/system-updater:status`
  (the manifest declares `[[widget]] id = "status"`), the panel is
  `ilija/system-updater:panel`.
- **Noctalia logs to `~/.cache/noctalia/noctalia.log`**, not to the systemd journal, and plugin
  state is persisted in `~/.local/state/noctalia/state.toml`. Check those first when a panel
  freezes: a Luau error in `render()` leaves the panel on its last frame.
- **Luau local scope:** a `local function` is not visible to code above it. Any helper used by
  `headline()` or `packageRow()` must be defined before them, or it resolves to a global `nil`
  and the panel dies only when it first reaches that branch (here: the `checking` -> `idle`
  transition).
- **PackageKit timing on Tumbleweed:** `pkgcli refresh force` ~52 s, `pkgcli list-updates --json`
  ~5 s. The upstream 60 s check timeout therefore fails intermittently; this fork raises the
  check timeout to 180 s and the action timeout to 300 s.

## Metadata refresh (added in 2.4.0)

`pkgcli refresh force` takes ~52 s on Tumbleweed while `list-updates` takes ~5 s, so a combined
check was regularly hitting the timeout. The refresh is now its own step:

- an adapter may declare `refresh_command` and `refresh_minutes`
- the service runs `refresh_command` only when the gate allows it, with its own 240 s timeout; a
  failed or timed-out refresh is logged and the check continues on cached metadata
- `check.py` accepts `--no-refresh` so the adapter no longer refreshes behind the service's back
- the plugin setting `refresh_minutes` (default 30, `0` = every check) overrides the adapter value

PackageKit's `adapter.json` now uses:

```json
"refresh_command": "pkgcli refresh force",
"refresh_minutes": 30,
"check_command": "python3 {adapter_dir}/check.py --no-refresh"
```

## Tracking upstream

Upstream has no repository of its own: the plugin lives inside the
[`noctalia-dev/community-plugins`](https://github.com/noctalia-dev/community-plugins) catalog, and the
last change to `system-updater/` is the `2.2.0` commit itself.

`scripts/upstream-report.py` asks the GitHub REST API for the commits that touch `system-updater/`,
so nothing has to be cloned (the catalog clone is ~227 MB). It writes `upstream-report.md` and
remembers the last seen commit in `.upstream-last-commit`.

```sh
python3 scripts/upstream-report.py     # writes ./upstream-report.md and prints it
```

It needs `python3` and network access. Anonymous API calls are limited to 60 per hour, which is
plenty for a daily run; export `GITHUB_TOKEN` to raise the limit.

Daily, unattended:

```ini
# ~/.config/systemd/user/noctalia-upstream.service
[Service]
Type=oneshot
WorkingDirectory=%h/noctalia-plugins/system-updater
ExecStart=/usr/bin/python3 scripts/upstream-report.py
```

```ini
# ~/.config/systemd/user/noctalia-upstream.timer
[Timer]
OnCalendar=*-*-* 07:30:00
Persistent=true

[Install]
WantedBy=timers.target
```

The report is Markdown, so the `noctalia-scout` agent can read it and turn it into "what changed and
what is worth porting" without shell access.
