# CLAUDE.md

# Gnomebrew Single Player Server

EQMacEmu server stack in one repo (GitHub `jcon321/Gnomebrew-SinglePlayer-Server`): an EverQuest
emulator for the Al'kabor (Mac client) era, forked from EQEmu. C++20 with CMake. See `README.md`
for the layout and where each part came from. It has two jobs, and both have to keep working:

- **A standalone server**: the native Linux build and `native/` scripts, and the Docker image.
- **Gnomebrew's Single Player**: a Windows build packaged with MariaDB, quests and Maps into one zip,
  released on GitHub, which Gnomebrew (`../my-client`, its `singleplayer/`) downloads and runs on
  127.0.0.1. `singleplayer/README.md` is the bundle's layout and the contract with the launcher.

```
server/        C++ source (CMakeLists.txt here). Build dir: server/build/ (gitignored)
quests/        Lua quest scripts, one dir per zone short name. Ours: global/global_player.lua and
               lua_modules/gnomebrew-bots/ (the # commands Gnomebrew's bots send; its README)
sql/           migrations/ (ours, applied once each) and migrate.sh (their runner)
native/        Linux scripts: setup, start/stop/status, migrate, gm
docker/        eqmacemu/ (game server image), takpphpeditor/ (web DB editor image), config/ (shared runtime config)
windows/       build.ps1: the Windows (MSVC) build into server/build-win/
singleplayer/  the single player bundle: config templates, package.ps1, versions.ini, linux-test-bundle.sh
.github/workflows/singleplayer-windows.yml   builds and releases the bundle on a v* tag
../Maps/       NOT in this repo: a separate git clone of https://github.com/EQMacEmu/Maps next to the repo
```

`server/`, `quests/` and `docker/` are snapshots of upstream repos with no upstream history, so
there's nothing to `git submodule update` or `git subtree pull`. `server/submodules/*` (fmt, libuv,
recastnavigation, rdplib, cereal, glm, websocketpp) are plain vendored files.

**Maps** (`../Maps`) is the one exception. It's a real git repo that tracks upstream (update with
`git -C ../Maps pull`). Never copy it into this repo. The server finds it at
`server.directories.maps` in `eqemu_config.json` (default `Maps/` in its runtime dir, absolute
paths work too), so natively it's a `Maps` symlink to `../Maps`, in Docker a copy at `/Maps`, and
in the single player bundle an absolute path (Windows can't count on symlinks).

**Local changes to `server/`** are marked `Gnomebrew:` in the code; keep them when merging upstream.
For single player: `server.listen_address` (where every listener binds: `EQ::Net::SetDefaultListenAddress`
in `common/net/tcp_server.*`, set from `EQEmuConfig::parse_config`; libuv's UDP in
`reliable_stream_connection.cpp`; rdplib's UDP endpoints through `rdplib_set_default_bind_address`
in `submodules/rdplib`). Unset, it's 0.0.0.0 as upstream. Also `eqlaunch` waits up to 8 s for its zones
to exit as it stops (`ProcLauncher::WaitAll`): they save their players then, and upstream killed them
at once on Windows.

## Environment

We build **natively** on the VM (Ubuntu 26.04, GCC 15, CMake 4.2, Boost 1.90). The Docker image
(Debian 12, GCC 12, CMake 3.25) is for packaging and hosting, and it has to keep building too.
`sudo` needs a password, so the user runs apt installs and other root commands.

### Build dependencies (apt)

```bash
sudo apt install -y build-essential cmake ninja-build ccache gdb \
  libboost-dev libmariadb-dev libssl-dev libsodium-dev \
  liblua5.1-0-dev uuid-dev zlib1g-dev
```

- luabind (`server/libs/luabind`) and zlib-ng (`server/libs/zlibng`) are bundled.
- We use Lua 5.1 on purpose. If `libluajit-5.1-dev` is installed, CMake will pick LuaJIT instead
  (unless `-DEQEMU_PREFER_LUA=ON`).

## Build

From the repo root:

```bash
cmake -S server -B server/build -G Ninja -DCMAKE_BUILD_TYPE=RelWithDebInfo \
  -DEQEMU_BUILD_LOGIN=ON -DEQEMU_BUILD_TESTS=ON \
  -DCMAKE_C_COMPILER_LAUNCHER=ccache -DCMAKE_CXX_COMPILER_LAUNCHER=ccache \
  -DCMAKE_POLICY_VERSION_MINIMUM=3.5
cmake --build server/build -j4
```

- `-DCMAKE_POLICY_VERSION_MINIMUM=3.5` is **required** with CMake 4: `server/tests/` and
  `server/tests/cppunit/` declare `cmake_minimum_required(VERSION 3.2)`.
- A clean build takes about 6 minutes on 4 cores. `zone` is the largest target.
- Baseline: 0 errors and about 267 warnings, mostly `-Wdiscarded-qualifiers` and `-Wcomma-subscript`
  from GCC 15. Don't treat these as regressions.
- Configure should report: MariaDB / OpenSSL / Libsodium / Lua 5.1 / zlib-ng.
- Output goes to `server/build/bin/`: `world zone loginserver queryserv ucs shared_memory eqlaunch tests`.

## Tests

`server/build/bin/tests` is a small cpptest suite (`server/tests/*_test.h`, 64 assertions across 9 suites).

Watch out for these:
- **It always exits 0.** Results go to `test_output.txt` in the working directory, so read that file to see failures.
- It needs an `eqemu_config.json` and a `shared/` directory in the working directory. Without them,
  `PathManager` gets an empty shared-memory path and `IPCMutexTest` fails 4/4 (it tries to create
  `/TestMutexN.lock`).
- It writes `test_output.txt` and `testfile.txt`, so run it from a throwaway directory. From the repo root:

```bash
T=$(mktemp -d) && mkdir "$T/shared" && cp docker/config/eqemu_config.json "$T/" \
  && (cd "$T" && "$OLDPWD/server/build/bin/tests" >/dev/null) \
  && grep -oE '[A-Za-z_0-9]+: [0-9]+/[0-9]+, [0-9]+% correct|Total.*' "$T/test_output.txt"
```

Expected: `Total: 64 tests, 100% correct`.

## Server source layout

- `server/common/`: shared library (`libcommon.a`): networking, DB, config, path manager, utils.
  `server/common/repositories/base/` is generated by `server/utils/scripts/generators/repository-generator.pl`.
- `server/{world,zone,loginserver,queryserv,ucs,shared_memory,eqlaunch}/`: server processes
- `server/utils/sql/`: full DB dump (`database_full/alkabor_latest.zip`) and dated migrations (`git/required`, `git/optional`)
- `server/utils/patches/*.conf` and `server/loginserver/login_util/*.conf`: opcode files needed at runtime
- `server/utils/structs/`: decompiled client and struct/opcode reference for packet work (34MB, not built)

## Runtime config (`docker/config/`)

Used by both Docker and the native runtime.
- `eqemu_config.json`: DB `peq` on 127.0.0.1:3306 with user `peq`/`peqpass`. `server.launcher.exe` must point
  at the real `zone` binary (Docker's `init.sh` rewrites it to `/src/build/bin/zone`).
- `login.json`: loginserver config (client connects to `127.0.0.1:6000`)

The single player config is separate: `singleplayer/config/*.json`, with `@TOKENS@` the launcher
fills in, `listen_address` 127.0.0.1 and absolute `directories`.

## Migrations (`sql/`)

Our own list, not upstream's `server/utils/sql/git/required` (which isn't kept up properly): a
required change goes into `sql/migrations/NNNN_name.sql`, numbered after the last. `sql/migrate.sh
<mariadb args> <db>` applies the ones a database hasn't had, in name order, and records each in
`gnomebrew_migrations`. Each has to be safe to run again (`ADD COLUMN IF NOT EXISTS`, `CREATE TABLE
IF NOT EXISTS`, `INSERT IGNORE`...), since a failed one is retried from the top. The native import,
Docker's `init.sh` and Gnomebrew's launcher all apply them; `native/migrate.sh` brings an existing
native database up to date (safe any time). 0001-0002 are the two `git/required` files the dump
lacks, 0003-0004 were `docker/config/db/local/` (login account defaults, boat ports), 0005 adds the
`singleplayer` launcher (3 dynamic zones), 0006 makes them 30.

## Docker (`docker/eqmacemu/`)

- `build.sh [q]` builds `eqmacemu/eqmacemu:latest` (or `:q-latest` with client checksums disabled).
  The build context is the **repo root**, and the Dockerfile copies `server/`, `quests/`, `docker/config/` and `sql/`.
  `.dockerignore` keeps `server/build*` and `.git` out of the context. Maps come in as a **named build
  context** (`--build-context maps="$MAPS_DIR"`, default `../Maps`) via `COPY --from=maps --exclude=.git`,
  so the Maps repo's own `.git` (about 350MB) stays out of the image. `--exclude` needs a recent BuildKit (Docker 29 here).
- `init.sh` (runs at image build): imports the dump in this order: `alkabor_*`, `data_tables_*`,
  `login_tables_*`, `player_tables_*`. Then it applies `sql/migrations` (`/sql/migrate.sh`; the
  Dockerfile copies `sql/` to `/sql`). Finally it assembles the
  runtime in `/src/build/bin` (logs/, shared/, Maps and quests symlinks, `*.conf`, config json).
  **It drops and recreates `peq`.**
- `entrypoint.sh` start order: mariadb, then `shared_memory` (let it finish), then `loginserver`, `world`,
  `eqlaunch dynzone1`, `eqlaunch boats`, `queryserv` and `ucs`.
- Ports: login 6000/udp and 5998, world 9000, ucs 7778/udp, zones 7000-7400, mariadb 3306.
- The user isn't in the `docker` group, so docker commands need `sudo` (the user runs them).

## Native runtime (`native/`)

These scripts mirror `docker/eqmacemu/init.sh` and `entrypoint.sh`. Shared settings (paths, DB credentials,
process matching) live in `native/common.sh`. Extra apt packages: `mariadb-server mariadb-client unzip`.

### One-time setup (`native/init/`, run in order)

| Step | What it does |
|------|--------------|
| `sudo mariadb < native/init/1-db-root-setup.sql` | **Run by the user (needs root).** Creates DB `peq` and user `peq`@localhost/127.0.0.1 (`peqpass`), with rights on `peq.*` only |
| `native/init/2-db-import.sh [--force]` | Unzips the dump and imports it in the same order as `init.sh`, then applies `sql/migrations` (`native/migrate.sh`). Takes about 20s and gives 177 tables (with `gnomebrew_migrations`). Refuses if `peq` has tables; `--force` **drops `peq`** (destroys accounts and characters), so only use it to reset the DB on purpose |
| `native/init/3-prep.sh` | Builds the gitignored `runtime/`: symlinks to the binaries in `server/build/bin`, plus `quests` and `Maps` (from `MAPS_DIR`, default `../Maps`), copies of the `*.conf` files, and config from `docker/config/` with `launcher.exe` set to the absolute `zone` path. Also re-run after editing `docker/config/*` or the `*.conf` files, because it overwrites them in `runtime/` |

### Day to day (`native/`)

| Script | What it does |
|--------|--------------|
| `native/start.sh` | Checks mariadb, runs `shared_memory` (waits for it to finish), then starts `loginserver`, `world`, `eqlaunch dynzone1`, `eqlaunch boats`, `queryserv` and `ucs` with nohup |
| `native/status.sh` | Lists running server processes and their listening ports |
| `native/stop.sh` | Stops the launchers first (so zones don't respawn), then zones, then everything else. SIGTERM, then SIGKILL after 10s |
| `native/gm.sh <account>` | Sets account status to 255. The account is created on first login |
| `native/bots.sh [on\|off]` | Turns Gnomebrew's bot commands (`quests/lua_modules/gnomebrew-bots`) on or off, or says which; no restart |
| `native/migrate.sh` | Applies any new `sql/migrations` to the native `peq` (safe to re-run; run after pulling) |

- Processes are matched by executable path (`/proc/<pid>/exe` == `server/build/bin/<name>`), so the
  scripts never touch processes from other checkouts.
- Because the binaries are symlinked, a rebuild takes effect on the next `stop.sh`/`start.sh`, with no need to re-run prep.
- The servers find config through the **working directory** (`File::FindEqemuConfigPath` checks cwd, then `..`),
  so they must run from `runtime/`. `start.sh` takes care of that.
- Logs: console output goes to `runtime/logs/console/<name>.log`. The servers' own logs go to `runtime/logs/<name>_<pid>.log`
  and `runtime/logs/zone/`. Crash dumps go to `runtime/logs/crashes/`.
- A healthy start takes about 80s. Zones launch about 2s apart: `dynzone1` has 30 dynamic zones (ports 7000+) and
  `boats` has 12 fixed-port zones (7375-7386), so 42 zone processes in total. The 30 is `launcher.dynamics` in the
  native database only (the dump has 10, so `2-db-import.sh --force` puts it back); it's a fixed pool, and zones stay
  loaded an hour after they empty, so with none free zoning says "All zone servers are taken". World logging
  `Failed to get zone_name [dynamic_NN]` is normal. The DB also defines launchers `zone1-3` and `dynzone2`,
  but like Docker we don't start them.
- Client: point `eqhosts.txt` at `127.0.0.1:6000`, or the VM's IP for LAN play (that also needs `address`/`localaddress`
  in `eqemu_config.json` and `network_ip` in `login.json` changed). Any username and password works: the first login
  auto-creates the account, so enter the password twice.

## Windows build (`windows/`)

`windows/build.ps1` builds with MSVC (Visual Studio 2022, `-A x64`) into `server/build-win/bin/<Config>/`.
Its dependencies are upstream EQEmu's prebuilt vcpkg export (Boost 1.76, MariaDB Connector/C,
OpenSSL 1.1, libsodium and **LuaJIT**, not Lua 5.1: that's what the export has), pinned by SHA-256 in
`singleplayer/versions.ini` [vcpkg]. `build.ps1` fetches it (this repo's `deps` release, which the
workflow fills from upstream's `EQEmu/Server` v1.2 the first time, else upstream's), checks it and
unpacks it into `server/vcpkg/`, so `cmake/DependencyHelperMSVC.cmake` finds it and downloads nothing.
It can't be built or checked here (no MSVC on the VM): only the user's Visual Studio or the GitHub
workflow build it. The native build and `native/` are separate and untouched by it.

## Single player bundle (`singleplayer/`)

See `singleplayer/README.md` for the layout, the tokens, ports and releasing. In short:
- `package.ps1 -Version vX.Y.Z [-MapsDir ..\Maps]` (PowerShell, after `build.ps1`) makes
  `dist/gnomebrew-sp-server-<v>-win64.zip`, `.sha256` and `bundle-info.ini` (bundle.ini with each
  folder's `[contents]`, and the zip's size and SHA-256): `bin/`, `mariadb/` (from the zip
  `versions.ini` pins, SHA-256 checked), `config/`, `quests/`, `Maps/` (top-level files only),
  `sql/dump/`, `sql/migrations/`, `LICENSES/`, `bundle.ini` (`format=1`). Untested here (no
  PowerShell on the VM).
- `.github/workflows/singleplayer-windows.yml`: on a `v*` tag, builds on `windows-2022`, packages
  and publishes the release (zip, `.sha256`, `bundle-info.ini`); pushing the tag again (`git tag -f`,
  `git push -f origin <tag>`) replaces the release. `package.ps1` fails the build if any program
  needs a DLL that isn't in the bundle or Windows (dumpbin), and copies every DLL the build made
  (v0.1 shipped without `zlib-ng1.dll`). Gnomebrew lists releases from
  GitHub's API and the player picks one; nothing in Gnomebrew changes for a new release.
- `linux-test-bundle.sh OUTDIR` makes the same layout from the native build (symlinks to
  `server/build/bin`, the system's MariaDB, the quests and `../Maps`) for testing Gnomebrew's
  launcher on Linux: `../my-client/build/singleplayer/sp_check --bundle-dir OUTDIR --root ROOT`.
  `linux-test-release.sh BUNDLE RELEASES TAG [--no-maps]` makes fake releases of such a bundle
  (zip, `bundle-info.ini`, a GitHub-style `releases.json` with `file://` URLs) for testing the
  release list and download (Gnomebrew's `singleplayer/README.md`, Testing).
  It uses the same ports as the native server, so that has to be stopped.
