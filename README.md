# Gnomebrew Single Player Server

EQMacEmu (The Al'kabor Project) server: source, quests and Docker packaging in one repo.
Maps are the exception. They stay in their own git checkout of
https://github.com/EQMacEmu/Maps, expected next to this repo as `../Maps`:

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

`server/`, `quests/` and `docker/` are snapshots taken 2026-10-15 with no upstream git history,
so upstream changes are merged by hand. Maps update with `git -C ../Maps pull`.

Removed from upstream Server: `.devcontainer/` (its runtime config moved to `docker/config/`),
`.vscode/`, `.vimrc`, `dependencies/`, and the unused tools in `utils/` (`deprecated`,
`EQExtractor2`, `TaskMaster`, `EQPPCLaunch`, `gm_commands`, `xmltojson`, `core_dumps`, `defaults`).

See `CLAUDE.md` for build, test and run instructions, and `docker/README.md` for the Docker image.

## Licenses

- `server/`: GPLv2 (`server/LICENSE.md`, `server/GPL.txt`). Bundled third-party code under
  `server/libs/` and `server/submodules/` keeps its own licenses.
- `quests/`: GPLv3 (`quests/LICENSE`).
