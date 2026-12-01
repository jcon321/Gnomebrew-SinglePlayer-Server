# Gnomebrew Single Player Server

EQMacEmu (The Al'kabor Project) server: source, quests and packaging in one repo. Two uses:

- **A standalone server**, built and run natively on Linux (`native/`), or as a Docker image
  (`docker/`), as before.
- **The server behind Gnomebrew's Single Player**: built for Windows (`windows/`) and packaged with
  MariaDB, the quests and the zone maps into one zip (`singleplayer/`), published as this repo's
  GitHub releases. Gnomebrew (https://github.com/jcon321/Gnomebrew) lists them, downloads the one the player picks and
  runs it on 127.0.0.1. See `singleplayer/README.md`.

Maps stay in their own git checkout of https://github.com/EQMacEmu/Maps, expected next to this
repo as `../Maps` (the Windows bundle takes a pinned commit of it):

```
~/my-eqmac/
├── my-eqmac-server/   (this repo)
└── Maps/              git clone https://github.com/EQMacEmu/Maps
```

| Path | What | Upstream |
|------|------|----------|
| `server/` | C++ server source (world, zone, login, etc.), trimmed | https://github.com/EQMacEmu/Server |
| `quests/` | Lua quest scripts | https://github.com/EQMacEmu/quests |
| `docker/` | Ready-to-play image (`eqmacemu/`), PHP DB editor image (`takpphpeditor/`), shared runtime config (`config/`) | https://github.com/jcon321/EQMacEmuDockerHub |
| `sql/` | Our database migrations (`migrations/`) and their runner (`migrate.sh`), used by the native, Docker and single player setups instead of upstream's `utils/sql/git/required` | ours |
| `native/` | Linux scripts: one-time setup, start, stop, status, migrations | ours |
| `windows/` | Windows build (`build.ps1`: MSVC, upstream's vcpkg export) | ours |
| `singleplayer/` | Gnomebrew's Single Player bundle: config, packaging, pins, a Linux test bundle | ours |
| `.github/workflows/` | The Windows bundle, built and released on a `v*` tag | ours |

`server/`, `quests/` and `docker/` are snapshots taken 2026-10-15 with no upstream git history,
so upstream changes are merged by hand. Maps update with `git -C ../Maps pull`.

Local changes to `server/` for single player (merge around them when taking upstream changes; each is marked
`Gnomebrew:` in the code):
- `server.listen_address` in `eqemu_config.json` (`EQEmuConfig::parse_config`,
  `EQ::Net::SetDefaultListenAddress` in `common/net/tcp_server.*`, `reliable_stream_connection.cpp`,
  and `rdplib_set_default_bind_address` in `submodules/rdplib`): where every server listens. Unset
  is 0.0.0.0, as upstream.

Removed from upstream Server: `.devcontainer/` (its runtime config moved to `docker/config/`),
`.vscode/`, `.vimrc`, `dependencies/`, and the unused tools in `utils/` (`deprecated`,
`EQExtractor2`, `TaskMaster`, `EQPPCLaunch`, `gm_commands`, `xmltojson`, `core_dumps`, `defaults`).

See `CLAUDE.md` for build, test and run instructions, and `docker/README.md` for the Docker image.

## Licenses

- `server/`: GPLv2 (`server/LICENSE.md`, `server/GPL.txt`). Bundled third-party code under
  `server/libs/` and `server/submodules/` keeps its own licenses.
- `quests/`: GPLv3 (`quests/LICENSE`).
