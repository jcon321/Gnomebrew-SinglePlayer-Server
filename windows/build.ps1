# Build the server for Windows (x64) with Visual Studio's compiler (MSVC).
#
#   powershell -ExecutionPolicy Bypass -File windows\build.ps1 [-Config RelWithDebInfo]
#
# Needs Visual Studio 2022 with "Desktop development with C++", and CMake on PATH (Visual Studio's
# own works from a Developer PowerShell). The dependencies (Boost, MariaDB Connector/C, OpenSSL,
# libsodium, LuaJIT) are upstream EQEmu's prebuilt vcpkg export, pinned in singleplayer\versions.ini
# [vcpkg]: fetched here (this repo's "deps" release, else upstream's), checked against its SHA-256 and
# unpacked into server\vcpkg\, where server\cmake\DependencyHelperMSVC.cmake finds it and doesn't
# download anything itself. Lua is LuaJIT 2.0 on Windows, because that's what the export has; the
# native Linux build uses Lua 5.1.
#
# Output: server\build-win\bin\<Config>\*.exe, with vcpkg's DLLs copied next to them. The Linux
# build (server/build/) and native/*.sh aren't touched. singleplayer\package.ps1 bundles this output.

param(
	[string]$Config = "RelWithDebInfo"
)

$ErrorActionPreference = "Stop"
$repo = Split-Path -Parent $PSScriptRoot
$source = Join-Path $repo "server"
$build = Join-Path $source "build-win"
$ProgressPreference = "SilentlyContinue" # Invoke-WebRequest's progress bar makes it crawl
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Read-IniSection([string]$path, [string]$want) {
	$values = @{}
	$section = ""
	foreach ($line in Get-Content $path) {
		$line = $line.Trim()
		if ($line -eq "" -or $line.StartsWith(";")) { continue }
		if ($line -match '^\[(.+)\]$') { $section = $Matches[1]; continue }
		if ($section -eq $want -and $line -match '^([^=]+)=(.*)$') { $values[$Matches[1].Trim()] = $Matches[2].Trim() }
	}
	return $values
}

# The vcpkg export: in server\vcpkg\ (the zip, checked, and unpacked) before CMake looks for it.
$pin = Read-IniSection (Join-Path $repo "singleplayer\versions.ini") "vcpkg"
$vcpkg = Join-Path $source "vcpkg"
$zip = Join-Path $vcpkg $pin.file
$unpacked = Join-Path $vcpkg ([System.IO.Path]::GetFileNameWithoutExtension($pin.file))
New-Item -ItemType Directory -Force -Path $vcpkg | Out-Null
function Test-Zip { (Test-Path $zip) -and ((Get-FileHash -Algorithm SHA256 $zip).Hash.ToLower() -eq $pin.sha256.ToLower()) }
if (-not (Test-Zip)) {
	if (Test-Path $unpacked) { Remove-Item -Recurse -Force $unpacked }
	foreach ($url in @($pin.mirror, $pin.upstream)) {
		Write-Host "vcpkg export: $url"
		try { Invoke-WebRequest -Uri $url -OutFile $zip } catch { Write-Host "  not there: $($_.Exception.Message)"; continue }
		if (Test-Zip) { break }
		Write-Host "  its SHA-256 isn't versions.ini's"
		Remove-Item -Force $zip
	}
	if (-not (Test-Zip)) { throw "Couldn't get $($pin.file) with SHA-256 $($pin.sha256)" }
}
if (-not (Test-Path (Join-Path $unpacked "scripts\buildsystems\vcpkg.cmake"))) {
	Write-Host "vcpkg export: unpacking"
	if (Test-Path $unpacked) { Remove-Item -Recurse -Force $unpacked } # half unpacked before
	[System.IO.Compression.ZipFile]::ExtractToDirectory($zip, $vcpkg)
}

# CMAKE_POLICY_VERSION_MINIMUM: CMake 4 refuses server/tests' cmake_minimum_required(3.2) otherwise
# (harmless on CMake 3).
cmake -S $source -B $build -A x64 `
	-DEQEMU_BUILD_LOGIN=ON `
	-DEQEMU_BUILD_TESTS=OFF `
	-DCMAKE_POLICY_VERSION_MINIMUM=3.5
if ($LASTEXITCODE) { throw "CMake configure failed ($LASTEXITCODE)" }

cmake --build $build --config $Config --parallel
if ($LASTEXITCODE) { throw "Build failed ($LASTEXITCODE)" }

Write-Host "Built: $(Join-Path $build "bin\$Config")"
