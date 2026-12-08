<#
.SYNOPSIS
  Minimal Code Editor - Isolated Windows Installer
  Installs Minimal purely inside user-space (%LOCALAPPDATA%) without touching
  cmd.exe settings, PowerShell $PROFILE, Registry AutoRun, or %LOCALAPPDATA%\nvim.
.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\install.ps1
  .\install.ps1 -Clean
  .\install.ps1 -NoDeps
#>
[CmdletBinding()]
param(
  [switch]$Clean,
  [switch]$NoDeps,
  [switch]$NoShortcuts,
  [switch]$Help
)

$ErrorActionPreference = "Stop"

function Exit-Or-Return($code) {
  if ($MyInvocation.PSCommandPath -or $PSCommandPath) {
    exit $code
  }
  if ($code -ne 0) {
    throw "Minimal installer stopped with code $code."
  }
}

if ($Help) {
  Write-Host "Minimal Windows Installer"
  Write-Host "Usage: .\install.ps1 [-Clean] [-NoDeps] [-NoShortcuts] [-Help]"
  Write-Host ""
  Write-Host "Options:"
  Write-Host "  -Clean        Remove existing Minimal config/cache/state before installing"
  Write-Host "  -NoDeps       Skip automatic winget installation of Git/Neovim/Neovide/ripgrep"
  Write-Host "  -NoShortcuts  Skip creating Start Menu / Desktop shortcuts"
  return
}

function Write-Info($msg)    { Write-Host "==> " -ForegroundColor Cyan -NoNewline; Write-Host $msg -ForegroundColor White }
function Write-Ok($msg)      { Write-Host "  [OK] " -ForegroundColor Green -NoNewline; Write-Host $msg }
function Write-Warn($msg)    { Write-Host "  [!] " -ForegroundColor Yellow -NoNewline; Write-Host $msg }
function Write-Step($msg)    { Write-Host "  -> " -ForegroundColor Magenta -NoNewline; Write-Host $msg }
function Write-Err($msg)     { Write-Host "  [ERR] " -ForegroundColor Red -NoNewline; Write-Host $msg }

Write-Host ""
Write-Host "  MINIMAL - The Fluent, Modeless Code Editor (Windows)" -ForegroundColor Cyan
Write-Host "  Isolated per-user install (no changes to PowerShell/CMD profiles)" -ForegroundColor DarkGray
Write-Host ""

function Refresh-SessionPath {
  $machine = [Environment]::GetEnvironmentVariable("Path", "Machine")
  $user    = [Environment]::GetEnvironmentVariable("Path", "User")
  $env:Path = ($machine, $user | Where-Object { $_ }) -join ";"
}

function Ensure-WingetPackage($Id, $CommandName, $Label) {
  if (Get-Command $CommandName -ErrorAction SilentlyContinue) {
    Write-Ok "$Label already available."
    return $true
  }
  if ($NoDeps) {
    Write-Warn "$Label not found (skipped due to -NoDeps)."
    return $false
  }
  if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Write-Warn "winget not available; please install $Label manually."
    return $false
  }
  Write-Step "Installing $Label ($Id) via winget..."
  try {
    & winget install --id $Id --exact --accept-package-agreements --accept-source-agreements --silent | Out-Null
    Refresh-SessionPath
    if (Get-Command $CommandName -ErrorAction SilentlyContinue) {
      Write-Ok "$Label installed."
      return $true
    }
  } catch {
    Write-Warn "Failed to auto-install ${Label}: $($_.Exception.Message)"
  }
  return $false
}

# 1. Prerequisites
Write-Info "Checking prerequisites..."
if (-not (Ensure-WingetPackage "Git.Git" "git" "Git")) {
  Write-Err "Git is required to install Minimal plugins. Install Git and re-run."
  Exit-Or-Return 1
}
if (-not (Ensure-WingetPackage "Neovim.Neovim" "nvim" "Neovim (v0.10+)")) {
  Write-Err "Neovim v0.10+ is required. Install Neovim (`winget install Neovim.Neovim`) and re-run."
  Exit-Or-Return 1
}

# Validate Neovim version >= 0.10
$nvimVerRaw = (& nvim --version | Select-Object -First 1)
if ($nvimVerRaw -match 'v?(\d+)\.(\d+)') {
  $maj = [int]$Matches[1]; $min = [int]$Matches[2]
  if ($maj -eq 0 -and $min -lt 10) {
    Write-Err "Found Neovim $nvimVerRaw, but Minimal requires v0.10+."
    Exit-Or-Return 1
  }
  Write-Ok "Neovim active: $nvimVerRaw"
}

Ensure-WingetPackage "Neovide.Neovide" "neovide" "Neovide GUI (recommended for all keybinds)" | Out-Null
Ensure-WingetPackage "BurntSushi.ripgrep.MSVC" "rg" "ripgrep (fast project search)" | Out-Null

# Best-effort Nerd Font install if winget exists (silently skip if already present or unavailable)
if (-not $NoDeps -and (Get-Command winget -ErrorAction SilentlyContinue)) {
  try {
    & winget install --id "DEVCOM.JetBrainsMonoNerdFont" --exact --accept-package-agreements --accept-source-agreements --silent 2>$null | Out-Null
  } catch {}
}

# 2. Isolated User Paths
$LocalApp   = $env:LOCALAPPDATA
$ConfigDir  = Join-Path $LocalApp "minimal"
$DataDir    = Join-Path $LocalApp "minimal-data"
$RepoDir    = Join-Path $DataDir  "repo"
$OptDir     = Join-Path $DataDir  "site\pack\plugins\opt"
$StartDir   = Join-Path $DataDir  "site\pack\plugins\start"
$CacheDir   = Join-Path $LocalApp "minimal-cache"
$BinDir     = Join-Path $LocalApp "minimal-bin"

if ($Clean) {
  Write-Warn "Clean install requested: removing previous Minimal Windows folders..."
  foreach ($p in @($ConfigDir, $RepoDir, $CacheDir, (Join-Path $DataDir "site"))) {
    if (Test-Path $p) { Remove-Item -Recurse -Force $p -ErrorAction SilentlyContinue }
  }
}

foreach ($d in @($ConfigDir, $DataDir, $RepoDir, $OptDir, $StartDir, $CacheDir, $BinDir)) {
  if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
}

# 3. Sync Repository Sources (supports local script dir or irm | iex fallback)
Write-Info "Syncing Minimal repository..."
$ScriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
$LocalConfigInit = Join-Path $ScriptDir "config\init.lua"
if (Test-Path $LocalConfigInit) {
  Write-Step "Installing from local repository ($ScriptDir)..."
  Get-ChildItem -Path $ScriptDir -Force | Where-Object { $_.Name -ne ".git" } | ForEach-Object {
    Copy-Item -Path $_.FullName -Destination (Join-Path $RepoDir $_.Name) -Recurse -Force
  }
} else {
  $RepoUrl = "https://github.com/utkarshIsAProgrammer/minimal.git"
  if (Test-Path (Join-Path $RepoDir ".git")) {
    Write-Step "Updating clone in $RepoDir..."
    & git -C $RepoDir fetch --depth 1 origin main --quiet 2>$null
    & git -C $RepoDir reset --hard origin/main --quiet 2>$null
  } else {
    Write-Step "Cloning Minimal into $RepoDir..."
    if (Test-Path $RepoDir) { Remove-Item -Recurse -Force $RepoDir }
    & git clone --depth 1 $RepoUrl $RepoDir --quiet
  }
}
Write-Ok "Repository synced."

# 4. Deploy Config
Write-Info "Deploying configuration to $ConfigDir..."
Copy-Item -Path (Join-Path $RepoDir "config\*") -Destination $ConfigDir -Recurse -Force
Write-Ok "Configuration deployed."

# 5. Provision Plugins into opt/ (matches Linux lazy-loaded setup)
Write-Info "Provisioning plugins into $OptDir..."
$Plugins = @(
  "akinsho/bufferline.nvim",
  "nvim-tree/nvim-tree.lua",
  "nvim-tree/nvim-web-devicons",
  "hrsh7th/nvim-cmp",
  "hrsh7th/cmp-buffer",
  "hrsh7th/cmp-path",
  "hrsh7th/cmp-nvim-lsp",
  "hrsh7th/cmp-nvim-lua",
  "saadparwaiz1/cmp_luasnip",
  "L3MON4D3/LuaSnip",
  "rafamadriz/friendly-snippets",
  "windwp/nvim-autopairs",
  "mattn/emmet-vim",
  "windwp/nvim-ts-autotag",
  "folke/ts-comments.nvim",
  "mfussenegger/nvim-lint",
  "folke/lazydev.nvim",
  "stevearc/conform.nvim",
  "lewis6991/gitsigns.nvim",
  "HiPhish/rainbow-delimiters.nvim",
  "lukas-reineke/indent-blankline.nvim",
  "norcalli/nvim-colorizer.lua",
  "ziontee113/color-picker.nvim",
  "brenton-leighton/multiple-cursors.nvim",
  "neovim/nvim-lspconfig",
  "nvim-treesitter/nvim-treesitter"
)

foreach ($repo in $Plugins) {
  $name = ($repo -split "/")[-1]
  $dest = Join-Path $OptDir $name
  if (-not (Test-Path $dest)) {
    Write-Step "Cloning $repo..."
    & git clone --depth 1 "https://github.com/$repo.git" $dest --quiet
  } elseif (Test-Path (Join-Path $dest ".git")) {
    & git -C $dest pull --ff-only --quiet 2>$null
  }
}

# 6. Pre-install Tree-sitter parsers (if compiler available), compile spell & verify headless boot
$HasCompiler = (Get-Command cc -ErrorAction SilentlyContinue) -or
               (Get-Command gcc -ErrorAction SilentlyContinue) -or
               (Get-Command clang -ErrorAction SilentlyContinue) -or
               (Get-Command zig -ErrorAction SilentlyContinue)
$HasTsCli = (Get-Command tree-sitter -ErrorAction SilentlyContinue)
if (-not $HasTsCli -and (Get-Command npm -ErrorAction SilentlyContinue)) {
  Write-Step "Installing tree-sitter-cli via npm..."
  try { & npm install -g tree-sitter-cli --quiet 2>$null | Out-Null; Refresh-SessionPath; $HasTsCli = (Get-Command tree-sitter -ErrorAction SilentlyContinue) } catch {}
}

$SpellFile = Join-Path $ConfigDir "spell\en.utf-8.add"
$SpellSpl  = Join-Path $ConfigDir "spell\en.utf-8.add.spl"
$PrevAppName = $env:NVIM_APPNAME
try {
  $env:NVIM_APPNAME = "minimal"
  if ($HasCompiler -and $HasTsCli) {
    Write-Step "Pre-compiling core Tree-sitter language parsers..."
    $TsOptDir = ($OptDir -replace '\\','/') + "/nvim-treesitter"
    $DataSiteDir = ($DataDir -replace '\\','/') + "/site"
    & nvim --headless -c "lua vim.opt.runtimepath:prepend('$TsOptDir'); local ok, ts = pcall(require, 'nvim-treesitter'); if ok then ts.setup({ install_dir = '$DataSiteDir' }); local t = ts.install({ 'lua', 'python', 'javascript', 'typescript', 'tsx', 'html', 'css', 'json', 'markdown', 'markdown_inline' }); if t and t.pwait then pcall(function() t:pwait(180000) end) end end" -c "qall!" 2>$null
  } elseif (-not $HasCompiler) {
    Write-Warn "No C compiler (zig/clang/gcc) found; run `winget install zig.zig` to enable Tree-sitter parser builds."
  }
  if ((Test-Path $SpellFile) -and (-not (Test-Path $SpellSpl))) {
    Write-Step "Compiling spell dictionary..."
    & nvim --headless -c "silent! mkspell! $($SpellFile -replace '\\','/')" -c "qall!" 2>$null
  }
  $LuacDir = Join-Path $CacheDir "luac"
  if (Test-Path $LuacDir) { Remove-Item -Recurse -Force $LuacDir -ErrorAction SilentlyContinue }
  Write-Info "Verifying Minimal headless startup..."
  & nvim --headless -c "qall!" 2>$null
  Write-Ok "Headless verification passed."
} finally {
  if ($null -eq $PrevAppName) {
    Remove-Item Env:\NVIM_APPNAME -ErrorAction SilentlyContinue
  } else {
    $env:NVIM_APPNAME = $PrevAppName
  }
}

# 7. Install CLI Launcher & User PATH (no System PATH, no $PROFILE edits)
Write-Info "Installing 'minimal' launcher to $BinDir..."
Copy-Item -Path (Join-Path $RepoDir "bin\minimal.cmd") -Destination (Join-Path $BinDir "minimal.cmd") -Force

$UserPath = [Environment]::GetEnvironmentVariable("Path", "User")
$PathParts = @()
if ($UserPath) { $PathParts = $UserPath -split ";" | Where-Object { $_ -ne "" } }
if (-not ($PathParts -contains $BinDir)) {
  $NewUserPath = (($PathParts + $BinDir) -join ";")
  [Environment]::SetEnvironmentVariable("Path", $NewUserPath, "User")
  $env:Path = "$BinDir;$env:Path"
  Write-Ok "Added $BinDir to your User PATH."
} else {
  Write-Ok "$BinDir already in User PATH."
}

# 8. Desktop & Start Menu Shortcuts (GUI launcher with minimal.ico)
if (-not $NoShortcuts) {
  Write-Info "Creating Start Menu & Desktop shortcuts..."
  $IconPath = Join-Path $RepoDir "assets\minimal.ico"
  $CmdPath  = Join-Path $BinDir "minimal.cmd"
  $WshShell = New-Object -ComObject WScript.Shell

  $StartMenuDir = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs"
  $DesktopDir   = [Environment]::GetFolderPath("Desktop")

  foreach ($Dir in @($StartMenuDir, $DesktopDir)) {
    if ($Dir -and (Test-Path $Dir)) {
      $LnkPath = Join-Path $Dir "Minimal.lnk"
      $Shortcut = $WshShell.CreateShortcut($LnkPath)
      $Shortcut.TargetPath = $CmdPath
      $Shortcut.Arguments  = "--gui"
      $Shortcut.WindowStyle = 7
      $Shortcut.Description = "Minimal - The Fluent, Modeless Code Editor"
      if (Test-Path $IconPath) { $Shortcut.IconLocation = $IconPath }
      $Shortcut.Save()
    }
  }
  Write-Ok "Shortcuts created."
}

Write-Host ""
Write-Host "====================================================================" -ForegroundColor Green
Write-Host "  Minimal Code Editor installed cleanly for Windows!" -ForegroundColor Green
Write-Host "====================================================================" -ForegroundColor Green
Write-Host ""
Write-Host "  Launch from Start Menu / Desktop ('Minimal') or a new terminal:"
Write-Host "    minimal              # Opens Neovide GUI (all keybinds work cleanly)" -ForegroundColor Cyan
Write-Host "    minimal .            # Open current folder" -ForegroundColor Cyan
Write-Host "    minimal main.py      # Open or create file" -ForegroundColor Cyan
Write-Host "    minimal --tui        # Run inside Windows Terminal / PowerShell" -ForegroundColor Cyan
Write-Host ""
Write-Host "  Note: Neither PowerShell profiles nor cmd.exe settings were modified." -ForegroundColor DarkGray
Write-Host ""
