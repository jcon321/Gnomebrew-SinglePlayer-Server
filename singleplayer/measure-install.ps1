# How much disk the bundle takes once Gnomebrew has set it up, for bundle.ini's [installed]: makes the
# database and the servers' shared memory files from a staged bundle, as Gnomebrew's launcher does the
# first time (my-client/singleplayer/launcher.cpp), and measures them. Called by package.ps1.
#
#   measure-install.ps1 -Bundle dist\stage -WorkDir dist\measure
#
# Returns @{ db = bytes; runtime = bytes }. Throws if any step fails. WorkDir is made and deleted.

param(
	[Parameter(Mandatory = $true)][string]$Bundle,
	[Parameter(Mandatory = $true)][string]$WorkDir,
	[int]$Port = 3317
)

$ErrorActionPreference = "Stop"

if (Test-Path $WorkDir) { Remove-Item -Recurse -Force $WorkDir }
New-Item -ItemType Directory -Force -Path $WorkDir | Out-Null
$Bundle = (Resolve-Path $Bundle).Path
$WorkDir = (Resolve-Path $WorkDir).Path
$db = Join-Path $WorkDir "db"
$runtime = Join-Path $WorkDir "runtime"
$bin = Join-Path $Bundle "bin"
$mariadb = Join-Path $Bundle "mariadb\bin"
New-Item -ItemType Directory -Force -Path $runtime, (Join-Path $runtime "shared"), (Join-Path $runtime "logs") | Out-Null
$empty = Join-Path $WorkDir "empty"
[System.IO.File]::WriteAllText($empty, "")
$password = "measure"
$client = @("--protocol=TCP", "-h127.0.0.1", "-P$Port", "-uroot", "-p$password")

# Start-Process, not &: Windows PowerShell turns a program's stderr into errors.
function Start-Tool([string]$exe, [string[]]$arguments, [string]$stdin = $empty) {
	$log = Join-Path $WorkDir ([System.IO.Path]::GetFileNameWithoutExtension($exe))
	$process = Start-Process -FilePath $exe -ArgumentList $arguments -WorkingDirectory $runtime -NoNewWindow -PassThru `
		-RedirectStandardInput $stdin -RedirectStandardOutput "$log.out" -RedirectStandardError "$log.err"
	$null = $process.Handle # or ExitCode stays empty
	return $process
}

function Invoke-Tool([string]$exe, [string[]]$arguments, [string]$stdin = $empty) {
	$process = Start-Tool $exe $arguments $stdin
	if (-not $process.WaitForExit(600000)) {
		$process.Kill()
		throw "$exe took too long"
	}
	if ($process.ExitCode -ne 0) {
		$log = Join-Path $WorkDir ([System.IO.Path]::GetFileNameWithoutExtension($exe))
		throw "$exe exited with $($process.ExitCode): $(Get-Content "$log.err" -Tail 5)"
	}
}

function Get-Bytes([string]$dir) {
	return [int64](Get-ChildItem -Path $dir -Recurse -File | Measure-Object -Property Length -Sum).Sum
}

$old_path = $env:PATH
$server = $null
try {
	$env:PATH = "$bin;$mariadb;$old_path"
	Invoke-Tool (Join-Path $mariadb "mariadb-install-db.exe") @("`"--datadir=$db`"", "--port=$Port", "--password=$password")
	$server = Start-Tool (Join-Path $mariadb "mariadbd.exe") @("`"--defaults-file=$(Join-Path $db "my.ini")`"", "--port=$Port", "--bind-address=127.0.0.1")
	$up = $false
	for ($i = 0; $i -lt 120 -and -not $up; $i++) {
		if ($server.HasExited) { throw "mariadbd stopped as it started" }
		Start-Sleep -Seconds 1
		try { Invoke-Tool (Join-Path $mariadb "mariadb-admin.exe") ($client + "ping"); $up = $true } catch { }
	}
	if (-not $up) { throw "mariadbd didn't start" }

	$sql = Join-Path $mariadb "mariadb.exe"
	Invoke-Tool $sql ($client + @("-e", "`"CREATE DATABASE peq`""))
	foreach ($prefix in @("alkabor_", "data_tables_", "login_tables_", "player_tables_")) {
		foreach ($file in Get-ChildItem -Path (Join-Path $Bundle "sql\dump") -Filter "$prefix*.sql" | Sort-Object Name) {
			Invoke-Tool $sql ($client + "peq") $file.FullName
		}
	}
	foreach ($file in Get-ChildItem -Path (Join-Path $Bundle "sql\migrations") -Filter "*.sql" | Sort-Object Name) {
		Invoke-Tool $sql ($client + "peq") $file.FullName
	}

	foreach ($file in Get-ChildItem -Path (Join-Path $Bundle "config") -File) {
		$target = Join-Path $runtime $file.Name
		if ($file.Extension -ne ".json") { Copy-Item $file.FullName $target; continue }
		$text = [System.IO.File]::ReadAllText($file.FullName)
		$text = $text.Replace("@BUNDLE@", $Bundle.Replace("\", "/")).Replace("@ZONE_EXE@", "zone.exe")
		$text = $text.Replace("@DB_PORT@", "$Port").Replace("@DB_PASSWORD@", $password).Replace("@WORLD_KEY@", "measure")
		[System.IO.File]::WriteAllText($target, $text) # UTF-8 without a BOM
	}
	# "all" means nothing to it (it loads everything without a word it knows); Start-Process wants an argument.
	Invoke-Tool (Join-Path $bin "shared_memory.exe") @("all")

	Invoke-Tool (Join-Path $mariadb "mariadb-admin.exe") ($client + "shutdown")
	if (-not $server.WaitForExit(60000)) { throw "mariadbd didn't stop" }
	$result = @{ db = (Get-Bytes $db); runtime = (Get-Bytes $runtime) }
}
finally {
	$env:PATH = $old_path
	if ($server -and -not $server.HasExited) { $server.Kill(); $server.WaitForExit() }
	Remove-Item -Recurse -Force $WorkDir -ErrorAction SilentlyContinue
}
return $result
