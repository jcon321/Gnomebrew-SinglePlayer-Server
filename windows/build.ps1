# Build the server for Windows (x64) with Visual Studio's compiler (MSVC).
#
#   powershell -ExecutionPolicy Bypass -File windows\build.ps1 [-Config RelWithDebInfo]
#
# Needs Visual Studio 2022 with "Desktop development with C++", and CMake on PATH (Visual Studio's
# own works from a Developer PowerShell). The dependencies (Boost, MariaDB Connector/C, OpenSSL,
# libsodium, LuaJIT) are upstream EQEmu's prebuilt vcpkg export: server/CMakeLists.txt downloads it
# into server/vcpkg/ on the first configure (cmake/DependencyHelperMSVC.cmake). Lua is LuaJIT 2.0 on
# Windows, because that's what the export has; the native Linux build uses Lua 5.1.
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
