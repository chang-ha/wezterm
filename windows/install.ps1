<#
.SYNOPSIS
  Installs what windows\build.ps1 built into a folder of its own, beside an official WezTerm (which it leaves alone).
.EXAMPLE
  powershell -ExecutionPolicy Bypass -File windows\install.ps1 -Shortcut
.EXAMPLE
  powershell -ExecutionPolicy Bypass -File windows\install.ps1 -InstallDir D:\Apps\wezterm-kp
#>
param(
  # The WezTerm source tree that was built; this script's parent folder by default.
  [string]$SourceDir = (Split-Path -Parent $PSScriptRoot),
  [string]$InstallDir = (Join-Path $env:LOCALAPPDATA 'Programs\wezterm-kitty-placeholders'),
  # Also add a Start menu shortcut, "WezTerm (kitty placeholders)".
  [switch]$Shortcut
)
$ErrorActionPreference = 'Stop'

$release = Join-Path $SourceDir 'target\release'
$assets = Join-Path $SourceDir 'assets\windows'
# What an official WezTerm folder runs from: the four programs, ConPTY, ANGLE and the Mesa fallback.
$files = @(
  @{ From = "$release\wezterm.exe"; To = 'wezterm.exe' },
  @{ From = "$release\wezterm-gui.exe"; To = 'wezterm-gui.exe' },
  @{ From = "$release\wezterm-mux-server.exe"; To = 'wezterm-mux-server.exe' },
  @{ From = "$release\strip-ansi-escapes.exe"; To = 'strip-ansi-escapes.exe' },
  @{ From = "$assets\conhost\conpty.dll"; To = 'conpty.dll' },
  @{ From = "$assets\conhost\OpenConsole.exe"; To = 'OpenConsole.exe' },
  @{ From = "$assets\angle\libEGL.dll"; To = 'libEGL.dll' },
  @{ From = "$assets\angle\libGLESv2.dll"; To = 'libGLESv2.dll' },
  @{ From = "$release\mesa\opengl32.dll"; To = 'mesa\opengl32.dll' }
)
$missing = @($files | Where-Object { -not (Test-Path $_.From) } | ForEach-Object { $_.From })
if ($missing.Count -gt 0) { throw "Not built yet: $($missing -join ', '). Run windows\build.ps1 first." }

New-Item -ItemType Directory -Force -Path (Join-Path $InstallDir 'mesa') | Out-Null
# Files moved aside by an earlier install; the ones a window still holds stay until it closes.
Get-ChildItem -Path $InstallDir -Recurse -Filter '*.old-*' -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
foreach ($file in $files) {
  $target = Join-Path $InstallDir $file.To
  if (Test-Path $target) {
    try {
      Remove-Item $target -Force
    } catch {
      # A running WezTerm holds its files. Windows lets a file in use be renamed, so move it aside; the next window runs the new one.
      Rename-Item $target -NewName "$(Split-Path -Leaf $target).old-$stamp"
    }
  }
  Copy-Item $file.From $target
}

# The marker tells ~/.wezterm.lua that this build draws kitty placeholders (windows\README.md). It also records the commit,
# since the version string can lag behind a cached build.
$commit = (& git -C $SourceDir rev-parse HEAD).Trim()
Set-Content -Path (Join-Path $InstallDir 'kitty-placeholders.txt') -Encoding ASCII -Value @(
  'WezTerm with kitty Unicode placeholders',
  "commit $commit",
  "installed $stamp"
)

if ($Shortcut) {
  $link = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path ([Environment]::GetFolderPath('Programs')) 'WezTerm (kitty placeholders).lnk'))
  $link.TargetPath = Join-Path $InstallDir 'wezterm-gui.exe'
  $link.WorkingDirectory = $env:USERPROFILE
  $link.Save()
}
Write-Host "Installed $($commit.Substring(0, 9)) to $InstallDir"
