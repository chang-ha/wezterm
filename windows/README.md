# WezTerm with kitty Unicode placeholders, for Windows

This branch of a WezTerm fork carries two changes that are not in a WezTerm release yet, and scripts to build and install the result on Windows:

- [wezterm#7924](https://github.com/wezterm/wezterm/pull/7924) by [sjuxax](https://github.com/sjuxax): kitty graphics **Unicode placeholders** (U+10EEEE). Claude Code and other terminal programs draw pictures this way.
- [sjuxax/wezterm#1](https://github.com/sjuxax/wezterm/pull/1) by [Liquidmasl](https://github.com/Liquidmasl): placeholder cells are redrawn when an image is sent again under the same id. Without it only the first frame of an animation shows.

The terminal code is theirs and WezTerm's (MIT, see `LICENSE.md`); this folder only adds the scripts. Once #7924 is in a WezTerm release, use that release instead.

## Build

You need:

- Visual Studio 2022, or its Build Tools, with **Desktop development with C++**.
- Rust, from [rustup](https://rustup.rs).
- [Strawberry Perl](https://strawberryperl.com) (the portable zip is enough). Git for Windows' perl cannot build the vendored OpenSSL; the script checks.

```powershell
git clone -b kitty-placeholders-windows https://github.com/chang-ha/wezterm
cd wezterm
powershell -ExecutionPolicy Bypass -File windows\build.ps1 -PerlDir C:\strawberry-perl
```

`-CargoHome` points at a Rust that is not in `%USERPROFILE%\.cargo`, `-Test` also runs the image tests. A first build takes about 15 minutes.

## Install

```powershell
powershell -ExecutionPolicy Bypass -File windows\install.ps1 -Shortcut
```

It installs into `%LOCALAPPDATA%\Programs\wezterm-kitty-placeholders` (`-InstallDir` to change), beside an official WezTerm, which it does not touch. Both read the same `~/.wezterm.lua`. `-Shortcut` adds **WezTerm (kitty placeholders)** to the Start menu. Installing again while a window is open works: files in use are moved aside as `*.old-<time>` and the next window runs the new build.

## Tell Claude Code

Claude Code draws pictures only in terminals it recognizes, and this build still answers as WezTerm. Add this to `~/.wezterm.lua`, after `config` is made:

```lua
-- This build draws kitty Unicode placeholders: its folder holds the marker install.ps1 writes.
local marker = io.open(wezterm.executable_dir .. "/kitty-placeholders.txt", "r")
if marker then
  marker:close()
  config.set_environment_variables = config.set_environment_variables or {}
  config.set_environment_variables.CLAUDE_CODE_FORCE_TERMINAL_IMAGES = "1"
end
```

The check keeps the override out of other terminals: where placeholders are not drawn, forcing pictures leaves boxes in their place.

## Update

`git pull`, then run both scripts again. `kitty-placeholders.txt` in the install folder names the installed commit.
