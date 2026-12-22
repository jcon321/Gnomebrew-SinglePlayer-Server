# Package the single player server bundle that Gnomebrew downloads: one zip with the Windows server
# build, MariaDB, the quests, the zone maps, the database dump and our migrations. Layout and the
# contract with Gnomebrew's launcher: singleplayer/README.md.
#
#   powershell -ExecutionPolicy Bypass -File singleplayer\package.ps1 -Version v1.0.0 [-MapsDir ..\Maps]
#
# Run after windows\build.ps1. Output: dist\gnomebrew-sp-server-<Version>-win64.zip, a .sha256 next
# to it, and dist\bundle-info.ini (what the release holds, for Gnomebrew's Single Player question). MariaDB's zip is downloaded once into
# dist\cache and checked against singleplayer\versions.ini. -MapsDir should be the Maps checkout at the
# commit versions.ini pins (the release workflow checks out exactly that).

param(
	[Parameter(Mandatory = $true)][string]$Version,
	[string]$MapsDir = "",
	[string]$Config = "RelWithDebInfo",
	[string]$BinDir = "",
	[string]$OutDir = ""
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue" # Invoke-WebRequest's progress bar makes it crawl
Add-Type -AssemblyName System.IO.Compression.FileSystem

$repo = Split-Path -Parent $PSScriptRoot
if (-not $MapsDir) { $MapsDir = Join-Path (Split-Path -Parent $repo) "Maps" }
if (-not $BinDir) { $BinDir = Join-Path $repo "server\build-win\bin\$Config" }
if (-not $OutDir) { $OutDir = Join-Path $repo "dist" }

function Read-Ini([string]$path) {
	$ini = @{}
	$section = ""
	foreach ($line in Get-Content $path) {
		$line = $line.Trim()
		if ($line -eq "" -or $line.StartsWith(";")) { continue }
		if ($line -match '^\[(.+)\]$') { $section = $Matches[1]; $ini[$section] = @{}; continue }
		if ($line -match '^([^=]+)=(.*)$') { $ini[$section][$Matches[1].Trim()] = $Matches[2].Trim() }
	}
	return $ini
}

function Copy-Files([string]$from, [string]$filter, [string]$to) {
	New-Item -ItemType Directory -Force -Path $to | Out-Null
	$files = @(Get-ChildItem -Path $from -Filter $filter -File)
	if ($files.Count -eq 0) { throw "No $filter in $from" }
	$files | Copy-Item -Destination $to
}

$pins = Read-Ini (Join-Path $PSScriptRoot "versions.ini")
foreach ($dir in @($BinDir, $MapsDir)) {
	if (-not (Test-Path $dir)) { throw "Not found: $dir" }
}

$stage = Join-Path $OutDir "stage"
$cache = Join-Path $OutDir "cache"
if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }
New-Item -ItemType Directory -Force -Path $stage, $cache | Out-Null

# bin: the server programs and the DLLs they load. vcpkg's build copies its DLLs next to the exes;
# the Visual C++ runtime comes from Visual Studio's redistributable folder (app-local, as Microsoft
# allows), or failing that MariaDB's own copy of it below.
Write-Host "bin"
$bin = Join-Path $stage "bin"
New-Item -ItemType Directory -Force -Path $bin | Out-Null
foreach ($exe in @("world", "zone", "loginserver", "shared_memory", "eqlaunch", "ucs", "queryserv")) {
	Copy-Item (Join-Path $BinDir "$exe.exe") $bin
}
Get-ChildItem -Path $BinDir -Filter *.dll -File | Copy-Item -Destination $bin
$vcpkg_bin = Join-Path $repo "server\vcpkg\vcpkg-export-x64\installed\x64-windows\bin"
foreach ($dll in @("libmariadb.dll", "libcrypto-1_1-x64.dll", "libssl-1_1-x64.dll", "libsodium.dll", "lua51.dll", "zlib1.dll")) {
	if (-not (Test-Path (Join-Path $bin $dll)) -and (Test-Path (Join-Path $vcpkg_bin $dll))) {
		Copy-Item (Join-Path $vcpkg_bin $dll) $bin
	}
}
# And any DLL the build made outside bin\<Config> (v0.1 shipped without zlib-ng1.dll, which world,
# zone and ucs load, from libs\zlibng\<Config>): everything under the build folder for this config.
$build_dir = Split-Path -Parent (Split-Path -Parent $BinDir)
Get-ChildItem -Path $build_dir -Recurse -Filter *.dll -File |
	Where-Object { $_.FullName -like "*\$Config\*" -and -not (Test-Path (Join-Path $bin $_.Name)) } |
	ForEach-Object { Write-Host "  from the build: $($_.FullName)"; Copy-Item $_.FullName $bin }
$crt = $null
$vswhere = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio\Installer\vswhere.exe"
if (${env:ProgramFiles(x86)} -and (Test-Path $vswhere)) {
	$vs = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
	if ($vs) {
		$crt = Get-ChildItem -Path (Join-Path $vs "VC\Redist\MSVC\*\x64\Microsoft.VC14*.CRT") -Directory -ErrorAction SilentlyContinue |
			Sort-Object FullName | Select-Object -Last 1
	}
}
if ($crt) {
	Write-Host "  Visual C++ runtime: $($crt.FullName)"
	Get-ChildItem -Path $crt.FullName -Filter *.dll -File | Copy-Item -Destination $bin
}

# config: what Gnomebrew copies into its runtime folder: the config templates (@TOKENS@ filled in)
# and the opcode files the servers read from their working directory.
Write-Host "config"
$config = Join-Path $stage "config"
Copy-Files (Join-Path $PSScriptRoot "config") "*.json" $config
Copy-Files (Join-Path $repo "server\loginserver\login_util") "*.conf" $config
Copy-Files (Join-Path $repo "server\utils\patches") "*.conf" $config

Write-Host "quests"
Copy-Item -Recurse (Join-Path $repo "quests") (Join-Path $stage "quests")

# Maps: only what the zones read ({maps}/<zone>.map/.nav/.path/.wtr), not the repo's nav/ and path/
# folders or its .git.
Write-Host "Maps ($MapsDir)"
$maps = Join-Path $stage "Maps"
foreach ($ext in @("map", "nav", "path", "wtr")) {
	Copy-Files $MapsDir "*.$ext" $maps
}

# sql: the dump's four parts, flattened (the zip sometimes has them in a folder), and our migrations.
Write-Host "sql"
$dump_zip = Join-Path $repo "server\utils\sql\database_full\alkabor_latest.zip"
$dump_tmp = Join-Path $OutDir "dump"
if (Test-Path $dump_tmp) { Remove-Item -Recurse -Force $dump_tmp }
[System.IO.Compression.ZipFile]::ExtractToDirectory($dump_zip, $dump_tmp)
$dump = Join-Path $stage "sql\dump"
New-Item -ItemType Directory -Force -Path $dump | Out-Null
foreach ($prefix in @("alkabor_", "data_tables_", "login_tables_", "player_tables_")) {
	$parts = @(Get-ChildItem -Path $dump_tmp -Recurse -File -Filter "$prefix*.sql")
	if ($parts.Count -eq 0) { throw "The dump has no $prefix*.sql" }
	$parts | Copy-Item -Destination $dump
}
Remove-Item -Recurse -Force $dump_tmp
Copy-Files (Join-Path $repo "sql\migrations") "*.sql" (Join-Path $stage "sql\migrations")

# mariadb: the server (as mariadbd.exe and mysqld.exe), the client (imports and migrations),
# mariadb-install-db (makes the data folder), mariadb-admin (shutdown) and mariadb-upgrade with the
# mariadb-check it runs (a database an older MariaDB made), with their DLLs, share/ (error messages, charsets, the
# system tables) and lib/plugin. Not the rest of the zip's tools, headers or debug symbols.
Write-Host "mariadb $($pins.mariadb.version)"
$mariadb_zip = Join-Path $cache (Split-Path -Leaf $pins.mariadb.url)
if (-not (Test-Path $mariadb_zip)) {
	Invoke-WebRequest -Uri $pins.mariadb.url -OutFile $mariadb_zip
}
$hash = (Get-FileHash -Algorithm SHA256 $mariadb_zip).Hash.ToLower()
if ($hash -ne $pins.mariadb.sha256.ToLower()) {
	Remove-Item $mariadb_zip
	throw "MariaDB zip SHA-256 $hash isn't versions.ini's $($pins.mariadb.sha256)"
}
$mariadb_tmp = Join-Path $OutDir "mariadb"
if (Test-Path $mariadb_tmp) { Remove-Item -Recurse -Force $mariadb_tmp }
[System.IO.Compression.ZipFile]::ExtractToDirectory($mariadb_zip, $mariadb_tmp)
$mariadb_src = @(Get-ChildItem -Path $mariadb_tmp -Directory)[0].FullName
$mariadb = Join-Path $stage "mariadb"
New-Item -ItemType Directory -Force -Path (Join-Path $mariadb "bin"), (Join-Path $mariadb "lib") | Out-Null
# mysqld.exe: the same program as mariadbd.exe under its old name, which mariadb-install-db.exe runs
# to make the data folder (v0.1 shipped without it, so that failed).
foreach ($exe in @("mariadbd.exe", "mysqld.exe", "mariadb.exe", "mariadb-install-db.exe", "mariadb-admin.exe",
		"mariadb-upgrade.exe", "mariadb-check.exe")) {
	Copy-Item (Join-Path $mariadb_src "bin\$exe") (Join-Path $mariadb "bin")
}
Get-ChildItem -Path (Join-Path $mariadb_src "bin") -Filter *.dll -File | Copy-Item -Destination (Join-Path $mariadb "bin")
Copy-Item -Recurse (Join-Path $mariadb_src "share") (Join-Path $mariadb "share")
if (Test-Path (Join-Path $mariadb_src "lib\plugin")) {
	Copy-Item -Recurse (Join-Path $mariadb_src "lib\plugin") (Join-Path $mariadb "lib\plugin")
	Get-ChildItem -Path (Join-Path $mariadb "lib\plugin") -Recurse -Include *.pdb, *.lib | Remove-Item
}
if (-not $crt) {
	Write-Host "  no Visual Studio redistributable folder: the Visual C++ runtime from MariaDB's bin"
	foreach ($dll in @("vcruntime140.dll", "vcruntime140_1.dll", "msvcp140.dll", "msvcp140_1.dll", "msvcp140_2.dll", "concrt140.dll")) {
		$path = Join-Path $mariadb_src "bin\$dll"
		if (Test-Path $path) { Copy-Item $path $bin }
	}
}

# Every DLL a program in the bundle loads has to be in the bundle (bin\ or mariadb\bin\, both on the
# launcher's PATH for every program) or be part of Windows: checked with dumpbin, and the package
# fails rather than publish a server that won't start. Skipped (with a warning) without dumpbin.
$dumpbin = $null
if ($vs) {
	$dumpbin = Get-ChildItem -Path (Join-Path $vs "VC\Tools\MSVC\*\bin\Hostx64\x64\dumpbin.exe") -ErrorAction SilentlyContinue |
		Sort-Object FullName | Select-Object -Last 1
}
if ($dumpbin) {
	Write-Host "checking DLL imports ($($dumpbin.FullName))"
	$system = @("kernel32", "user32", "gdi32", "advapi32", "ws2_32", "mswsock", "iphlpapi", "userenv", "psapi", "bcrypt",
		"crypt32", "dbghelp", "ole32", "oleaut32", "secur32", "shell32", "shlwapi", "version", "winmm", "ntdll", "rpcrt4",
		"dnsapi", "netapi32", "wldap32", "normaliz", "setupapi", "cfgmgr32", "powrprof", "comctl32", "comdlg32", "imm32",
		"mpr", "winhttp", "wininet", "sspicli", "ncrypt", "authz", "pdh", "wtsapi32", "dwmapi", "uxtheme",
		# Windows' own ICU (System32 since Windows 10 1703), which MariaDB's server.dll uses
		"icu", "icuuc", "icuin")
	$shipped = @{}
	foreach ($dir in @($bin, (Join-Path $mariadb "bin"))) {
		Get-ChildItem -Path $dir -File | ForEach-Object { $shipped[$_.Name.ToLower()] = $true }
	}
	$missing = @()
	foreach ($dir in @($bin, (Join-Path $mariadb "bin"))) {
		foreach ($file in Get-ChildItem -Path $dir -File | Where-Object { $_.Extension -in ".exe", ".dll" }) {
			$listing = & $dumpbin.FullName /nologo /dependents $file.FullName
			foreach ($line in $listing) {
				$name = $line.Trim().ToLower()
				if ($name -notmatch '^[\w\.-]+\.dll$') { continue }
				if ($shipped.ContainsKey($name) -or $name -like "api-ms-win-*" -or $name -like "ext-ms-*") { continue }
				if ($system -contains [System.IO.Path]::GetFileNameWithoutExtension($name)) { continue }
				$missing += "$($file.Name) needs $name"
			}
		}
	}
	if ($missing.Count -gt 0) {
		throw "DLLs missing from the bundle:`n  " + (($missing | Sort-Object -Unique) -join "`n  ")
	}
}
else {
	Write-Warning "no dumpbin (Visual Studio's C++ tools): the bundle's DLL imports aren't checked"
}

# Licenses: everything in the bundle is GPL or comes with its terms; the sources are public.
Write-Host "LICENSES"
$licenses = Join-Path $stage "LICENSES"
New-Item -ItemType Directory -Force -Path $licenses | Out-Null
Copy-Item (Join-Path $repo "server\LICENSE.md") (Join-Path $licenses "server-LICENSE.md")
Copy-Item (Join-Path $repo "server\GPL.txt") (Join-Path $licenses "server-GPL.txt")
Copy-Item (Join-Path $repo "quests\LICENSE") (Join-Path $licenses "quests-LICENSE.txt")
Copy-Item (Join-Path $mariadb_src "COPYING") (Join-Path $licenses "mariadb-COPYING.txt")
Remove-Item -Recurse -Force $mariadb_tmp

$commit = ""
try { $commit = (git -C $repo rev-parse HEAD 2>$null) } catch { }
$maps_commit = ""
try { $maps_commit = (git -C $MapsDir rev-parse HEAD 2>$null) } catch { }
if (-not $maps_commit) { $maps_commit = $pins.maps.commit }

@"
Gnomebrew single player server $Version

Server, quests and packaging: https://github.com/jcon321/Gnomebrew-SinglePlayer-Server (commit $commit)
  server/ is EQMacEmu (https://github.com/EQMacEmu/Server), quests/ is https://github.com/EQMacEmu/quests
Zone maps: https://github.com/$($pins.maps.repository) (commit $maps_commit)
MariaDB $($pins.mariadb.version): $($pins.mariadb.url) (source: https://mariadb.org/download/)
Server dependencies (Windows): upstream EQEmu's vcpkg export (Boost, MariaDB Connector/C, OpenSSL,
  libsodium, LuaJIT, zlib), https://github.com/EQEmu/Server/releases/tag/v1.2
"@ | Set-Content -Encoding UTF8 (Join-Path $licenses "SOURCES.txt")

# bundle.ini: what Gnomebrew checks before using the folder (format: bumped when the layout changes),
# and [contents]: each folder's files and bytes, which Gnomebrew lists before the player says OK.
# Descriptions are the player's words, after "folder\: ".
$descriptions = [ordered]@{
	"bin"      = "the server programs and their DLLs"
	"mariadb"  = "MariaDB $($pins.mariadb.version), the database server"
	"Maps"     = "the zone maps (EQMacEmu/Maps)"
	"quests"   = "the quest scripts"
	"sql"      = "the world's database and the migrations"
	"config"   = "the servers' config and opcode files"
	"LICENSES" = "the licenses, and where everything came from"
}
$contents = foreach ($dir in $descriptions.Keys) {
	$files = @(Get-ChildItem -Path (Join-Path $stage $dir) -Recurse -File)
	$bytes = ($files | Measure-Object -Property Length -Sum).Sum
	"$dir=$($files.Count) $([int64]$bytes) $($descriptions[$dir])"
}
# [installed]: what db\ and runtime\ take once Gnomebrew has set them up, measured by doing it here.
# Left out if that fails (Gnomebrew then shows its own estimate): it's no reason not to publish.
$installed = ""
try {
	$sizes = & (Join-Path $PSScriptRoot "measure-install.ps1") -Bundle $stage -WorkDir (Join-Path $OutDir "measure")
	$installed = "`r`n[installed]`r`n; bytes, once set up`r`ndb=$($sizes.db)`r`nruntime=$($sizes.runtime)`r`n"
	Write-Host "installed: db $($sizes.db), runtime $($sizes.runtime)"
}
catch {
	Write-Warning "couldn't measure the installed sizes, so bundle.ini has none: $($_.Exception.Message)"
}

$bundle_ini = @"
[bundle]
format=1
version=$Version
server_commit=$commit
maps_commit=$maps_commit
mariadb=$($pins.mariadb.version)

[contents]
; folder=files bytes description
$($contents -join "`r`n")
$installed
"@
$bundle_ini | Set-Content -Encoding ASCII (Join-Path $stage "bundle.ini")

$name = "gnomebrew-sp-server-$Version-win64.zip"
$zip = Join-Path $OutDir $name
if (Test-Path $zip) { Remove-Item $zip }
Write-Host "zip $name"
[System.IO.Compression.ZipFile]::CreateFromDirectory($stage, $zip, [System.IO.Compression.CompressionLevel]::Optimal, $false)
$zip_hash = (Get-FileHash -Algorithm SHA256 $zip).Hash.ToLower()
"$zip_hash  $name" | Set-Content -Encoding ASCII "$zip.sha256"
$size = (Get-Item $zip).Length
$unpacked = (Get-ChildItem -Path $stage -Recurse -File | Measure-Object -Property Length -Sum).Sum
Remove-Item -Recurse -Force $stage

# bundle-info.ini, a release asset of its own: bundle.ini and the zip's name, size and SHA-256, so
# Gnomebrew can show what a release holds, and check the download, before fetching the zip.
@"
$bundle_ini

[zip]
name=$name
size=$size
unpacked=$([int64]$unpacked)
sha256=$zip_hash
"@ | Set-Content -Encoding ASCII (Join-Path $OutDir "bundle-info.ini")

Write-Host ""
Write-Host "$zip"
Write-Host "  size     $size"
Write-Host "  unpacked $unpacked"
Write-Host "  sha256   $zip_hash"
