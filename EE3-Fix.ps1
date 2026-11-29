<#
.SYNOPSIS
  Empire Earth III fix: unlocks 1440p/4K/ultrawide resolutions and stops the
  crash when a skirmish/game is loading (Large Address Aware).

.DESCRIPTION
  1. Sets the Large Address Aware flag on EE3.exe. The game is 32-bit and, without
     the flag, can only use 2 GB of memory. With high settings it runs out while
     loading a map and crashes (0xc0000005).
  2. Adds new entries to the game's compiled resolution table
     (ZZInstallationBDB\Release\DbDisplayMode.bdb and the copy the game keeps in
     %APPDATA%\Sierra Entertainment\Empire Earth III\bdb\Release). The resolution
     list does NOT come from DbDisplayMode.csv inside db.zip, so editing that file
     has no effect.
  3. Optionally sets the resolution in every Empire Earth III profile.

  Every file is backed up once as <file>.ee3fix-backup before it is changed.
  Running the script twice is safe. Use -Restore to undo everything.

.EXAMPLE
  .\EE3-Fix.ps1
  .\EE3-Fix.ps1 -Resolution 3840x2160
  .\EE3-Fix.ps1 -Restore
#>
[CmdletBinding()]
param(
    [string]$GamePath,
    [string]$Resolution,
    [switch]$Restore,
    [switch]$NoPause,
    # For testing only: where the per-user copies live.
    [string]$AppDataPath = (Join-Path $env:APPDATA 'Sierra Entertainment\Empire Earth III'),
    [string]$ProfilesPath = (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Empire Earth III\profiles')
)

$ErrorActionPreference = 'Stop'
$BackupSuffix = '.ee3fix-backup'

# Resolutions added to the game's list. The game only shows the ones your monitor supports.
$NewModes = @(
    @(2560, 1080), @(2560, 1440), @(2560, 1600), @(3440, 1440),
    @(3200, 1800), @(3840, 1600), @(3840, 2160), @(3840, 2400),
    @(5120, 1440), @(5120, 2160), @(5120, 2880)
)

$HeaderSize = 0x50
$RecordSize = 84
$NameSize   = 60

function Write-Step($msg) { Write-Host "[EE3-Fix] $msg" }

function Finish($code) {
    if (-not $NoPause) { Write-Host ''; Read-Host 'Press Enter to close' | Out-Null }
    exit $code
}

function Find-GamePath {
    $keys = @(
        'HKLM:\SOFTWARE\WOW6432Node\Sierra Entertainment\Empire Earth III',
        'HKLM:\SOFTWARE\Sierra Entertainment\Empire Earth III'
    )
    foreach ($k in $keys) {
        $p = (Get-ItemProperty $k -ErrorAction SilentlyContinue).InstallPath
        if ($p -and (Test-Path (Join-Path $p 'EE3.exe'))) { return $p.TrimEnd('\') }
    }
    $guesses = @(
        "${env:ProgramFiles}\GOG Galaxy\Games\Empire Earth III",
        "${env:ProgramFiles(x86)}\GOG Galaxy\Games\Empire Earth III",
        "${env:ProgramFiles(x86)}\Sierra Entertainment\Empire Earth III",
        "${env:ProgramFiles}\Sierra Entertainment\Empire Earth III",
        'C:\GOG Games\Empire Earth III'
    )
    foreach ($g in $guesses) { if (Test-Path (Join-Path $g 'EE3.exe')) { return $g } }
    return $null
}

function Backup-Once($file) {
    $bk = $file + $BackupSuffix
    if (-not (Test-Path $bk)) { Copy-Item -LiteralPath $file -Destination $bk }
}

function Test-CanWrite($dir) {
    $probe = Join-Path $dir ('.ee3fix-probe-' + [guid]::NewGuid().ToString('N'))
    try { [IO.File]::WriteAllText($probe, 'x'); Remove-Item -LiteralPath $probe; return $true } catch { return $false }
}

# ---------- Large Address Aware ----------
function Set-LargeAddressAware($exe) {
    $b = [IO.File]::ReadAllBytes($exe)
    if ($b[0] -ne 0x4D -or $b[1] -ne 0x5A) { throw "$exe is not a Windows executable." }
    $pe = [BitConverter]::ToInt32($b, 0x3C)
    if ([BitConverter]::ToUInt32($b, $pe) -ne 0x00004550) { throw "$exe has no PE header." }
    $off = $pe + 22
    $ch = [BitConverter]::ToUInt16($b, $off)
    if ($ch -band 0x20) { Write-Step 'EE3.exe: Large Address Aware already on.'; return }
    Backup-Once $exe
    $n = [BitConverter]::GetBytes([uint16]($ch -bor 0x20))
    $b[$off] = $n[0]; $b[$off + 1] = $n[1]
    [IO.File]::WriteAllBytes($exe, $b)
    Write-Step 'EE3.exe: Large Address Aware turned on (can use 4 GB instead of 2 GB).'
}

# ---------- resolution table ----------
function Read-ModeTable($file) {
    $b = [IO.File]::ReadAllBytes($file)
    if ([Text.Encoding]::ASCII.GetString($b, 0, 3) -ne 'BDB') { throw "$file is not a BDB table." }
    $count = [BitConverter]::ToInt32($b, 12)
    if ($b.Length -ne $HeaderSize + $count * $RecordSize) {
        throw "$file has an unexpected layout ($($b.Length) bytes, $count entries). Not changed."
    }
    $names = @()
    for ($i = 0; $i -lt $count; $i++) {
        $o = $HeaderSize + $i * $RecordSize
        $names += [Text.Encoding]::ASCII.GetString($b, $o, $NameSize).TrimEnd([char]0)
    }
    return @{ Bytes = $b; Count = $count; Names = $names }
}

function Add-Modes($file) {
    $t = Read-ModeTable $file
    $list = New-Object System.Collections.Generic.List[byte]
    $list.AddRange([byte[]]$t.Bytes)
    $added = @()
    foreach ($m in $NewModes) {
        $name = "res_$($m[0])_$($m[1])"
        if ($t.Names -contains $name) { continue }
        $rec = New-Object byte[] $RecordSize
        $nb = [Text.Encoding]::ASCII.GetBytes($name)
        [Array]::Copy($nb, $rec, $nb.Length)
        [BitConverter]::GetBytes([int]20).CopyTo($rec, 60)       # same value every original entry has
        [BitConverter]::GetBytes([int]$m[0]).CopyTo($rec, 64)    # width
        [BitConverter]::GetBytes([int]$m[1]).CopyTo($rec, 68)    # height
        [BitConverter]::GetBytes([int]32).CopyTo($rec, 72)       # bit depth
        $list.AddRange($rec)
        $added += "$($m[0])x$($m[1])"
    }
    if ($added.Count -eq 0) { Write-Step "$(Split-Path $file -Leaf): new resolutions already there."; return }
    $out = $list.ToArray()
    [BitConverter]::GetBytes([int]($t.Count + $added.Count)).CopyTo($out, 12)
    Backup-Once $file
    [IO.File]::WriteAllBytes($file, $out)
    Write-Step "$file`n           added: $($added -join ', ')"
}

# ---------- profiles ----------
function Set-ProfileResolution($res) {
    if (-not (Test-Path $ProfilesPath)) { Write-Step 'No profiles yet (start the game once, then run this again with -Resolution).'; return }
    $files = Get-ChildItem -LiteralPath $ProfilesPath -Recurse -Filter 'profile.xml' -File
    foreach ($f in $files) {
        $x = [IO.File]::ReadAllText($f.FullName)
        $n = [regex]::Replace($x, 'displayMode = "res_\d+_\d+"', "displayMode = `"$res`"")
        if ($n -ne $x) {
            Backup-Once $f.FullName
            [IO.File]::WriteAllText($f.FullName, $n)
            Write-Step "Profile $($f.Directory.Name): resolution set to $res."
        }
    }
}

# ---------- restore ----------
function Restore-All($game) {
    $targets = @(
        (Join-Path $game 'EE3.exe'),
        (Join-Path $game 'ZZInstallationBDB\Release\DbDisplayMode.bdb'),
        (Join-Path $AppDataPath 'bdb\Release\DbDisplayMode.bdb')
    )
    if (Test-Path $ProfilesPath) {
        $targets += Get-ChildItem -LiteralPath $ProfilesPath -Recurse -Filter 'profile.xml' -File | ForEach-Object FullName
    }
    $n = 0
    foreach ($t in $targets) {
        $bk = $t + $BackupSuffix
        if (Test-Path $bk) { Copy-Item -LiteralPath $bk -Destination $t -Force; Remove-Item -LiteralPath $bk; $n++; Write-Step "Restored $t" }
    }
    if ($n -eq 0) { Write-Step 'Nothing to restore (no backups found).' }
}

# ---------- main ----------
try {
    if (-not $GamePath) { $GamePath = Find-GamePath }
    if (-not $GamePath -or -not (Test-Path (Join-Path $GamePath 'EE3.exe'))) {
        Write-Step 'Empire Earth III not found. Run again with -GamePath "C:\path\to\Empire Earth III".'
        Finish 1
    }
    Write-Step "Game folder: $GamePath"

    if (Get-Process -Name EE3 -ErrorAction SilentlyContinue) {
        Write-Step 'Empire Earth III is running. Close the game and run this again.'
        Finish 1
    }

    if (-not (Test-CanWrite $GamePath)) {
        $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
        if ($isAdmin) { Write-Step "No permission to write in $GamePath."; Finish 1 }
        Write-Step 'Asking for administrator rights to change files in the game folder...'
        $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-GamePath', "`"$GamePath`"",
                     '-AppDataPath', "`"$AppDataPath`"", '-ProfilesPath', "`"$ProfilesPath`"")
        if ($Resolution) { $argList += @('-Resolution', $Resolution) }
        if ($Restore)    { $argList += '-Restore' }
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argList
        exit 0
    }

    if ($Restore) { Restore-All $GamePath; Finish 0 }

    Set-LargeAddressAware (Join-Path $GamePath 'EE3.exe')

    $installTable = Join-Path $GamePath 'ZZInstallationBDB\Release\DbDisplayMode.bdb'
    if (Test-Path $installTable) { Add-Modes $installTable } else { Write-Step "Not found: $installTable (resolution part skipped)." }

    $userTable = Join-Path $AppDataPath 'bdb\Release\DbDisplayMode.bdb'
    if (Test-Path $userTable) { Add-Modes $userTable }

    if ($Resolution) {
        if ($Resolution -notmatch '^(\d{3,5})x(\d{3,5})$') { Write-Step 'Use -Resolution like 3840x2160.'; Finish 1 }
        Set-ProfileResolution ("res_{0}_{1}" -f $Matches[1], $Matches[2])
    }

    Write-Step 'Done. Pick the new resolution in Game Options (it only lists what your monitor supports).'
    Write-Step 'If GOG Galaxy "repairs" the game, these changes are undone: just run the fix again.'
    Finish 0
}
catch {
    Write-Step "ERROR: $($_.Exception.Message)"
    Finish 1
}
