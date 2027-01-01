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
