<#
.SYNOPSIS
  Minimal Code Editor - Clean Windows Uninstaller
  Removes Minimal config, data, cache, launcher, User PATH entry, and shortcuts
  without touching PowerShell profiles, cmd.exe, or %LOCALAPPDATA%\nvim.
#>
[CmdletBinding()]
param(
  [switch]$Yes,
  [switch]$Help
)

$ErrorActionPreference = "Stop"

if ($Help) {
  Write-Host "Minimal Windows Uninstaller"
  Write-Host "Usage: .\uninstall.ps1 [-Yes]"
  exit 0
}

$LocalApp = $env:LOCALAPPDATA
$Targets = @(
  (Join-Path $LocalApp "minimal"),
  (Join-Path $LocalApp "minimal-data"),
  (Join-Path $LocalApp "minimal-cache"),
  (Join-Path $LocalApp "minimal-bin")
)

$StartShortcut   = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\Minimal.lnk"
$DesktopShortcut = Join-Path ([Environment]::GetFolderPath("Desktop")) "Minimal.lnk"

if (-not $Yes) {
  Write-Host "This will remove Minimal config, plugins, launcher, and shortcuts:" -ForegroundColor Yellow
  foreach ($t in $Targets) { Write-Host "  - $t" }
  $reply = Read-Host "Proceed? [y/N]"
  if ($reply -notmatch '^(y|yes)$') {
    Write-Host "Uninstall cancelled."
    exit 0
  }
}

foreach ($t in $Targets) {
  if (Test-Path $t) {
    Remove-Item -Recurse -Force $t -ErrorAction SilentlyContinue
    Write-Host "Removed $t" -ForegroundColor Green
  }
}

foreach ($lnk in @($StartShortcut, $DesktopShortcut)) {
  if ($lnk -and (Test-Path $lnk)) {
    Remove-Item -Force $lnk -ErrorAction SilentlyContinue
    Write-Host "Removed shortcut $lnk" -ForegroundColor Green
  }
}

$BinDir = Join-Path $LocalApp "minimal-bin"
$UserPath = [Environment]::GetEnvironmentVariable("Path", "User")
if ($UserPath) {
  $Filtered = ($UserPath -split ";" | Where-Object { $_ -ne "" -and $_ -ne $BinDir }) -join ";"
  if ($Filtered -ne $UserPath) {
    [Environment]::SetEnvironmentVariable("Path", $Filtered, "User")
    Write-Host "Removed $BinDir from User PATH" -ForegroundColor Green
  }
}

Write-Host "Minimal uninstalled cleanly from Windows." -ForegroundColor Cyan
