<#
.SYNOPSIS
  Builds this WezTerm tree (kitty Unicode placeholders) on Windows.
.DESCRIPTION
  Needs Visual Studio 2022 or its Build Tools with the C++ workload, Rust (rustup) and Strawberry Perl.
  Git for Windows' perl cannot build the vendored OpenSSL, so a native perl is checked for first.
  CMake comes from PATH or from Visual Studio. A first build takes about 15 minutes.
.EXAMPLE
  powershell -ExecutionPolicy Bypass -File windows\build.ps1 -PerlDir C:\strawberry-perl
.EXAMPLE
  powershell -ExecutionPolicy Bypass -File windows\build.ps1 -PerlDir C:\strawberry-perl -Test
#>
param(
  # The WezTerm source tree; this script's parent folder by default.
  [string]$SourceDir = (Split-Path -Parent $PSScriptRoot),
  # Strawberry Perl's root, the folder holding perl\bin and c\bin. Empty: the perl on PATH, which must be a native one.
  [string]$PerlDir = '',
  # Rust's home, the folder holding bin\cargo.exe. Empty: CARGO_HOME, else %USERPROFILE%\.cargo.
  [string]$CargoHome = '',
  # Also run the terminal's image tests after the build.
  [switch]$Test
)
$ErrorActionPreference = 'Stop'

function Import-VsDevEnvironment {
  $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
  if (-not (Test-Path $vswhere)) { throw 'Visual Studio not found (no vswhere.exe). Install Visual Studio 2022 or its Build Tools with the C++ workload.' }
  $vs = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
  if (-not $vs) { throw 'No Visual Studio with the C++ x64 tools found.' }
  $vcvars = Join-Path $vs 'VC\Auxiliary\Build\vcvars64.bat'
  # vcvars64 sets its variables in a cmd process: print them there and copy them into this one.
  cmd /c "`"$vcvars`" >nul 2>&1 && set" | ForEach-Object {
    if ($_ -match '^([^=]+)=(.*)$') { Set-Item -Path "env:$($Matches[1])" -Value $Matches[2] }
  }
  return $vs
}

$vs = Import-VsDevEnvironment

$prefix = @()
if ($PerlDir -ne '') { $prefix += (Join-Path $PerlDir 'perl\bin'), (Join-Path $PerlDir 'c\bin') }
if ($CargoHome -eq '') { $CargoHome = if ($env:CARGO_HOME) { $env:CARGO_HOME } else { Join-Path $env:USERPROFILE '.cargo' } }
$prefix += (Join-Path $CargoHome 'bin')
if (-not (Get-Command cmake -ErrorAction SilentlyContinue)) { $prefix += (Join-Path $vs 'Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin') }
$env:PATH = (@($prefix | Where-Object { Test-Path $_ }) + $env:PATH) -join ';'

if (-not (Get-Command cargo -ErrorAction SilentlyContinue)) { throw 'No cargo. Install Rust from https://rustup.rs, or pass -CargoHome.' }
if (-not (Get-Command cmake -ErrorAction SilentlyContinue)) { throw 'No cmake on PATH or in Visual Studio.' }
$perl = Get-Command perl -ErrorAction SilentlyContinue
if (-not $perl) { throw 'No perl. Install Strawberry Perl (the portable zip is enough) and pass -PerlDir <its root>.' }
$perlOs = & perl -e 'print $^O'
if ($perlOs -ne 'MSWin32') { throw "The perl at $($perl.Source) is a '$perlOs' perl; the vendored OpenSSL needs a native one. Pass -PerlDir <Strawberry Perl root>." }

Push-Location $SourceDir
try {
  & git submodule update --init --recursive
  if ($LASTEXITCODE -ne 0) { throw "git submodule update failed ($LASTEXITCODE)" }
  & cargo build --release -p wezterm -p wezterm-gui -p wezterm-mux-server -p strip-ansi-escapes
  if ($LASTEXITCODE -ne 0) { throw "cargo build failed ($LASTEXITCODE)" }
  if ($Test) {
    & cargo test --release -p wezterm-term image
    if ($LASTEXITCODE -ne 0) { throw "image tests failed ($LASTEXITCODE)" }
  }
  $commit = (& git rev-parse --short HEAD).Trim()
} finally {
  Pop-Location
}
Write-Host "Built $commit. Next: windows\install.ps1"
