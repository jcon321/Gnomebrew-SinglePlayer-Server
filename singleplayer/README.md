# Single player bundle

Gnomebrew's SINGLE PLAYER button runs this server on the player's PC. This folder is what it gets:
one zip per release, built on Windows by `.github/workflows/singleplayer-windows.yml`
(`windows/build.ps1`, then `package.ps1` here) and published as the tag's GitHub release. The
launcher that downloads and runs it is Gnomebrew's (`my-client/singleplayer/`, its README). This file
is the contract between the two: change the layout and you bump `format` and teach the launcher.

## What's here

| File | What |
|------|------|
| `config/eqemu_config.json`, `config/login.json` | The servers' config for single player: everything on 127.0.0.1 (`listen_address`, see below), root on MariaDB at `@DB_PORT@`, the world named "Gnomebrew Single Player", absolute `directories` for Maps and quests (no symlinks) |
| `versions.ini` | The pins for what isn't in this repo: MariaDB's Windows zip (version, URL, SHA-256), the Maps commit, and the Windows build's vcpkg export (SHA-256; this repo's `deps` release, else upstream EQEmu's) |
| `package.ps1` | Assembles the bundle from `windows/build.ps1`'s output and makes the zip and its `.sha256` |
| `measure-install.ps1` | Sets the staged bundle up as Gnomebrew does the first time (database, import, shared memory) and measures it, for `[installed]`; `package.ps1` runs it, and goes on without if it fails |
| `linux-test-bundle.sh` | The same layout on Linux from the native build (symlinks and the system's MariaDB), for testing Gnomebrew's launcher (`sp_check`, `frontend_preview --singleplayer`) |
| `linux-test-release.sh`, `linux_test_release.py` | Fake releases of a test bundle: its zip, `bundle-info.ini`, and a `releases.json` like GitHub's API list with `file://` URLs, for testing Gnomebrew's release list, download, SHA-256 check and unpacking |

## Layout (`format=1`)

```
bundle.ini        [bundle] format=1, version (the tag), server_commit, maps_commit, mariadb;
                  [contents] folder=files bytes description, for each folder below;
                  [installed] db=bytes, runtime=bytes: what those take once set up (may be missing)
bin/              world, zone, loginserver, shared_memory, eqlaunch, ucs, queryserv (.exe), their DLLs
                  (vcpkg's, and the Visual C++ runtime)
mariadb/bin/      mariadbd (and mysqld, the same, which mariadb-install-db runs), mariadb,
                  mariadb-install-db, mariadb-admin, mariadb-upgrade (and mariadb-check, which it
                  runs), their DLLs
mariadb/share/, mariadb/lib/plugin/
config/           *.json with @TOKENS@, and the opcode files (*.conf) the servers read from their
                  working folder
quests/           this repo's quests/
Maps/             <zone>.map/.nav/.path/.wtr from EQMacEmu/Maps at the pinned commit (top level only)
sql/dump/         the alkabor dump's alkabor_*, data_tables_*, login_tables_*, player_tables_* .sql
sql/migrations/   this repo's sql/migrations
LICENSES/         server GPL, quests, MariaDB's COPYING, and SOURCES.txt (where everything came from)
```

## The release

A release is a `v*` tag's GitHub release with two assets Gnomebrew needs:
- `gnomebrew-sp-server-<tag>-win64.zip`: the bundle (and `.sha256` next to it, for people).
- `bundle-info.ini`: the zip's `bundle.ini`, plus `[zip]` with its name, size, unpacked size and
  SHA-256. Gnomebrew reads it before downloading anything: the hash to check the download against,
  and `[contents]` to tell the player what each folder holds and its size.

Gnomebrew lists the releases from GitHub's API (`GET /repos/jcon321/Gnomebrew-SinglePlayer-Server/releases`),
newest first, in its SINGLE PLAYER question. The player picks one; the one they start stays theirs
until they pick another, so a new release never changes anyone's server on its own.

## What the launcher does with it

- Copies `config/*` into its runtime folder (the servers' working folder), filling in the
  `.json`'s tokens: `@BUNDLE@` (the bundle's folder, `/` separators), `@ZONE_EXE@` (`bin/zone.exe`),
  `@DB_PORT@`, `@DB_PASSWORD@` (MariaDB's root), `@WORLD_KEY@` (random each start).
- The first time: `mariadb-install-db`, database `peq`, the dump's four parts in the order above.
- `mariadb-upgrade`, when the bundle's MariaDB is newer than the one the database is at.
- With Gnomebrew's `[SinglePlayer] GM=1`, turns `"defaultstatus": "0"` in `eqemu_config.json` into
  `"255"` (so keep that line as it is) and sets the account's status.
- Every start: `sql/migrations` the database hasn't had, the same rule as `sql/migrate.sh`
  (recorded in `gnomebrew_migrations`).
- Starts `mariadbd` (127.0.0.1), `shared_memory` (to the end), `loginserver`, `world`, then
  `eqlaunch singleplayer`: the launcher `sql/migrations/0005_singleplayer_launcher.sql` adds, with
  thirty dynamic zones (a zone stays loaded for an hour after it empties, so it takes more than the ones in use) and no boats. UCS and QueryServ aren't started.
- Logs in to `127.0.0.1:6000` with an account the login server makes on first use
  (`auto_create_accounts`).
- Stops `eqlaunch` first (Ctrl+C, which its zones get too) and gives it 15 seconds: the zones save
  their players as they stop, and `eqlaunch` waits up to 8 for them (`ProcLauncher::WaitAll`).

Ports, all on 127.0.0.1: login 6000 (UDP) and 5998 (TCP, the world's), world 9000, zones
7000-7100, MariaDB at the launcher's port (3316). Gnomebrew's `singleplayer.ini` [server] has to
match the config here.

## No firewall prompt

Windows Firewall asks about any program that listens on the network. Everything here listens on
127.0.0.1 only, which it doesn't ask about:
- MariaDB: `--bind-address=127.0.0.1`.
- The servers: `server.listen_address` in `eqemu_config.json`, a local addition to `server/`
  (`EQ::Net::SetDefaultListenAddress`): the TCP listeners, libuv's UDP and rdplib's UDP endpoints
  (`rdplib_set_default_bind_address`) bind to it instead of 0.0.0.0. Unset, everything listens
  everywhere as before.

## Releasing

Tag: `git tag v1.0.0 && git push origin v1.0.0`. The workflow builds on `windows-2022`, packages,
and attaches the zip, its `.sha256` and `bundle-info.ini` to the release. Pushing a tag again
(`git tag -f v1.0.0 && git push -f origin v1.0.0`) replaces its release with a fresh build (only
before anyone's used it: Gnomebrew keeps a release it has unpacked). Actions > Run workflow
does the same without a release (they're the run's artifact). Nothing changes in Gnomebrew: the
release shows up in its list, marked newest. A release has to have the zip and `bundle-info.ini`
(a release without the zip isn't listed; without `bundle-info.ini` its size breakdown is missing
and only GitHub's own asset digest checks the download).

To bundle a newer MariaDB or Maps, change `versions.ini` (MariaDB's SHA-256 is in its
`sha256sums.txt` next to the zip).
