<h1 align=center>cykler-caelestia dotfiles</h1>

<div align=center>

Everything around [the shell](https://github.com/cykler-caelestia/shell) in one install: the
Hyprland config with a key for every shell feature, the terminal and editor configs, and themes for
your other apps that follow the shell's colours.

</div>

Based on [caelestia-dots/caelestia](https://github.com/caelestia-dots/caelestia). Nothing in here is
tied to one machine: monitors, your own keybinds and the shell's settings live in
`~/.config/caelestia/`, which installs and updates never touch.

| Repo | What it is |
|---|---|
| [shell](https://github.com/cykler-caelestia/shell) | The shell itself, built from source by the installer here |
| [cli](https://github.com/cykler-caelestia/cli) | The `caelestia` command, which deploys and updates these dotfiles |
| [lib](https://github.com/cykler-caelestia/lib) | caelestia-lib, the C++ library the cli and the shell's plugin are built on |
| [plugins](https://github.com/cykler-caelestia/plugins) | Add-ons outside the shell, such as the SDDM login screen |

## Installation

**Supported systems:** Arch Linux and its derivatives (CachyOS, EndeavourOS and the rest of the Arch
family) and Fedora 45 or newer, running Hyprland on Wayland.

```sh
curl -fsSL https://raw.githubusercontent.com/cykler-caelestia/dotfiles/main/bootstrap.sh | bash
```

That clones this repo into `./cykler-caelestia-dotfiles` and runs `install.sh`, which:

1. clones the shell into `~/cykler-caelestia` (or `--shell-dir`), or brings a clean checkout there up to date,
2. installs the dependencies, builds caelestia-lib and the cli from their repos, then builds and installs
   the shell from that checkout,
3. with `--with keybinds`, installs these dotfiles through `caelestia install`.

On an account that still has Hyprland's stock config it offers step 3 by itself. Pass flags through
after `--`, e.g. `curl -fsSL .../bootstrap.sh | bash -s -- -y`, or clone and run it by hand:

```sh
git clone https://github.com/cykler-caelestia/dotfiles.git cykler-caelestia-dotfiles
cd cykler-caelestia-dotfiles
./install.sh
```

> **Important:** If you installed `caelestia-shell` or `caelestia-shell-git` from the AUR, the
> installer removes it first: the shell built here installs the same files. The same goes for
> `caelestia-cli`, `caelestia-cli-git`, `caelestia-lib` and `caelestia-lib-git`, which the lib and cli
> built here replace.

### Installer options

The installer has a window and a terminal version, and it asks the same questions in both:

| Command | What you get |
|---|---|
| `./install.sh` | The window where one can open, this terminal otherwise |
| `./install.sh --gui` | Always the window |
| `./install.sh --terminal` | Always this terminal |

The window is drawn by `quickshell`. On a fresh Arch install with no desktop yet, run from the text
console, the installer offers to put in Hyprland and quickshell and start a bare session with only the
window in it (`--gui` does this without asking); the session ends when the window closes. On Fedora,
the installer first puts in `quickshell-git` from the `errornointernet/quickshell` COPR and the Material
Symbols icon font, then opens the window. Over ssh, or with no Wayland session, a first install runs in the terminal and says so. Once
the shell is in, `./install.sh --gui` opens the window for add-ons, the login theme and rebuilds.

| Flag | What it does |
|---|---|
| `--with keybinds` | These dotfiles, through `caelestia install` (what it replaces in `~/.config` is backed up to `~/.local/state/caelestia/backups` first) |
| `--components zen,obsidian` | Which optional parts of the dotfiles to add (`''` for none) |
| `--with login-screen` | sddm and the [login theme](https://github.com/cykler-caelestia/plugins), in your colours |
| `--with wormhole` | AstraSuite's Material 3 desktop portals, built into `~/.local` |
| `--apps foot,firefox` | Ordinary apps to install along with the shell (`--list-apps` for the list) |
| `--features ocr,fonts` | Only these optional dependency groups (`--list-features` for the list) |
| `--install-deps false` | Skip the dependencies, if you already have them |
| `--repo-only` | Skip AUR packages, and on Fedora the source builds (caelestia-lib and the cli are still built) |
| `--shell-dir DIR` | Keep the shell's checkout somewhere other than `~/cykler-caelestia` |
| `-y` | Skip the prompts |

Every question comes first, then the rest runs on its own: sudo is asked for once and kept fresh,
and pacman, the AUR helper and `caelestia install` take the answers already given. One of the
questions is whether to send an anonymous install count; `--no-ping` skips it.

**Fedora (45+)** uses the same commands. The installer enables the
[`errornointernet/quickshell`](https://copr.fedorainfracloud.org/coprs/errornointernet/quickshell/) COPR for
`quickshell-git` (Fedora's own `quickshell` is too old). It also enables the
[`sdegler/hyprland`](https://copr.fedorainfracloud.org/coprs/sdegler/hyprland/) COPR and installs Hyprland
with its portal packages. Fedora doesn't package m3shapes, libcava, `gpu-screen-recorder`, ftxui 7 or
the Material Symbols font, so those are built from source: the libraries and recorder into `/usr`, ftxui
into `/usr/local`, and the font into `/usr/local/share/fonts`. caelestia-lib and the cli are built into
`/usr` as they are on Arch, and the old Python cli's venv at `/opt/caelestia-cli` is removed if it is
there. `caelestia install` skips package installs off Arch and only puts the configs in place, so the
packages a component needs (zen, obsidian and so on) are yours to install there.

### What gets installed

[`manifest.toml`](/manifest.toml) lists every component, in groups: its packages (installed on Arch
only) and the files it puts in place. The installer asks which of the optional ones you want, and
`caelestia edit` changes the choice later; it is kept in `~/.config/caelestia/dots.json`. Besides
upstream's, these follow the shell's colours, repainted after every scheme or wallpaper change by
`~/.config/caelestia/theme-hooks.sh` (added to `theme.postHook` in `~/.config/caelestia/config.json`,
after any hook you already have there):

| Component | Default | What it themes |
|---|---|---|
| `fastfetch` | yes | fastfetch, plus `caelestia-fetch`, an animated galaxy beside it |
| `browsers` | yes | Firefox and Zen: the toolbar, tabs and new tab page in every profile |
| `obsidian` | no | A `cykler-caelestia` theme in every Obsidian vault |
| `youtube-music` | no | A `caelestia.css` theme for YouTube Music (pick it in its settings) |

## Updating

The shell updates itself from *Settings → Updates*, which pulls, rebuilds and restarts it from its
checkout. For the dotfiles, use `caelestia update`, which updates the system and reapplies them.
caelestia-lib and the cli are built from their checkouts in `~/.local/share/cykler-caelestia`; rerunning
`./install-deps.sh` brings them up to date and rebuilds them.

## Configuring

> [!CAUTION]
> You should never modify any files inside `~/.config/hypr/`, as this will cause conflicts during updates to the dots.
>
> Any personal changes should be made in `~/.config/caelestia/hypr-user.lua` or `hypr-vars.lua`, as
> the installation/update workflows never modify these files. Writing your own changes to files in `~/.config/hypr/`
> will prevent new updates from being applied, and you will have to reconcile conflicts every time you update manually.

### hypr-vars.lua

Most default Hyprland values can be modified by overriding variables in `~/.config/caelestia/hypr-vars.lua`. You can use this file to set
default apps, keybinds, mouse cursor, window decorations, and much more.
Use the [`variables.lua`](hypr/variables.lua) file as a reference for all available variables and their default values.

Example usage for `hypr-vars.lua`:

```lua
return {
  -- Changing default apps:
  browser          = "zen-browser",    -- Change default browser to Zen
  editor           = "code",           -- Change default editor to Code

  -- Changing window/decoration properties:
  blurEnabled      = false,            -- Disable window blur
  windowBorderSize = 3,                -- Increase window border size (default: 1)

  -- Changing keybinds:
  kbTerminal       = "SUPER + Return", -- Change the keybind for opening terminal
}
```

### hypr-user.lua

You can put any custom Hyprland configuration in `~/.config/caelestia/hypr-user.lua`. This file is loaded at the end of the Hyprland
loading sequence. This allows you to customise the behavior of Hyprland outside of the premade configs, including monitor layout, additional
keybinds, and window rules. It is preferable to use `hypr-vars.lua` for changes to options that the dots already manage
(e.g. keybinds, window borders, etc.). Still, for configuration that isn't covered by dots or needs to be managed outside variables,
any changes should be made in `hypr-user.lua`.
You can read more about configuring Hyprland on their [wiki](https://wiki.hypr.land/Configuring/Start/).

### Additional configuration

Caelestia is a multifaceted ecosystem comprising the dotfiles (this repo), the [shell][shell-repo], and the [CLI][cli-repo].
The shell’s configuration is managed by `~/.config/caelestia/shell.json`, which modifies the shell’s behavior.
The CLI config file (`~/.config/caelestia/config.json`) lets you adjust the CLI’s theming, default apps, paths and
handling of special workspaces (`toggles`). The CLI used to read `~/.config/caelestia/cli.json`; the first
`caelestia update` after moving to the new CLI copies its settings into `config.json`, leaving any key
`config.json` already has as it is.
You can find more information on configuring the shell and the CLI in their respective repos.

## Default keybinds

> [!TIP]
> All keybinds can be customised by overriding their corresponding variables in `hypr-vars.lua` (excluding the shell restart/kill binds).
> See [Configuring](#configuring) for more information.

### Launcher

| Keybind                   | Action        |
| ------------------------- | ------------- |
| `Super` (press & release) | Open launcher |

---

### Workspaces

| Keybind                                                                                | Action                                   |
| -------------------------------------------------------------------------------------- | ---------------------------------------- |
| `Super + 1~9, 0`                                                                       | Go to workspace 1~10                     |
| `Super + Alt + 1~9, 0`                                                                 | Move window to workspace 1~10            |
| `Ctrl + Super + 1~9, 0`                                                                | Go to workspace group (×10)              |
| `Super + Shift + 1~9, 0`                                                               | Move window to workspace 1~10 (silently) |
| `Ctrl + Super + Alt + 1~9, 0`                                                          | Move window to workspace group           |
| `Super + Alt + S`, `Ctrl + Super + Shift + Up`                                         | Move window to special workspace         |
| `Ctrl + Super + Shift + Down`                                                          | Move window out of special workspace     |
| `Super + Alt + Scroll Down`, `Super + Alt + Page_Down`, `Ctrl + Super + Shift + Right` | Move window to next workspace            |
| `Super + Alt + Scroll Up`, `Super + Alt + Page_Up`, `Ctrl + Super + Shift + Left`      | Move window to previous workspace        |
| `Super + Scroll Down`, `Ctrl + Super + Right`, `Super + Page_Down`                     | Go to next workspace                     |
| `Super + Scroll Up`, `Ctrl + Super + Left`, `Super + Page_Up`                          | Go to previous workspace                 |
| `Ctrl + Super + Scroll Down`                                                           | Go to next workspace group               |
| `Ctrl + Super + Scroll Up`                                                             | Go to previous workspace group           |

---

### Window groups

| Keybind                    | Action                         |
| -------------------------- | ------------------------------ |
| `Alt + Tab`                | Go to next window in group     |
| `Shift + Alt + Tab`        | Go to previous window in group |
| `Ctrl + Alt + Tab`         | Go to next group               |
| `Ctrl + Shift + Alt + Tab` | Go to previous group           |
| `Super + U`                | Move window out of group       |
| `Super + Comma`            | Toggle group                   |
| `Super + Shift + Comma`    | Lock active group              |

---

### Window actions

| Keybind                                       | Action                                       |
| --------------------------------------------- | -------------------------------------------- |
| `Super + Minus`, `Super + Alt + Left`         | Move window split left                       |
| `Super + Equal`, `Super + Alt + Right`        | Move window split right                      |
| `Super + Shift + Minus`, `Super + Alt + Up`   | Move window split up                         |
| `Super + Shift + Equal`, `Super + Alt + Down` | Move window split down                       |
| `Super + Left/Right/Up/Down`                  | Focus window in direction                    |
| `Super + Shift + Left/Right/Up/Down`          | Move window in direction                     |
| `Super + LMB`, `Super + Z + LMB`              | Move window (drag)                           |
| `Super + RMB`, `Super + X + LMB`              | Resize window (drag)                         |
| `Ctrl + Super + Backslash`                    | Center window                                |
| `Ctrl + Super + Alt + Backslash`              | Resize window to 55×70% of screen and center |
| `Super + Alt + Backslash`                     | Enable picture-in-picture mode for window    |
| `Super + P`                                   | Toggle pinned mode for window                |
| `Super + F`                                   | Toggle fullscreen mode for window            |
| `Super + Alt + F`                             | Toggle maximised mode for window             |
| `Super + Alt + Space`                         | Toggle floating mode for window              |
| `Super + Q`                                   | Close window                                 |

---

### Special workspace toggles

| Keybind                 | Action                          |
| ----------------------- | ------------------------------- |
| `Super + S`             | Toggle special workspace        |
| `Ctrl + Shift + Escape` | Toggle system monitor workspace |
| `Super + M`             | Toggle music workspace          |
| `Super + D`             | Toggle communication workspace  |
| `Super + R`             | Toggle todo workspace           |

---

### Applications

| Keybind          | Action                                |
| ---------------- | ------------------------------------- |
| `Super + T`      | Terminal (default: foot)              |
| `Super + W`      | Browser (default: firefox)            |
| `Super + C`      | Editor (default: codium)              |
| `Super + E`      | File explorer (default: thunar)       |
| `Ctrl + Alt + V` | Audio settings (default: pwvucontrol) |

---

### Utilities

| Keybind                   | Action              |
| ------------------------- | ------------------- |
| `Print`                   | Screenshot          |
| `Super + Shift + S`       | Screenshot (freeze) |
| `Super + Shift + Alt + S` | Screenshot (region) |
| `Ctrl + Alt + R`          | Record fullscreen   |
| `Super + Alt + R`         | Record with sound   |
| `Super + Shift + Alt + R` | Record region       |
| `Super + Shift + C`       | Colour picker       |

---

### Media

| Keybind                    | Action         |
| -------------------------- | -------------- |
| `Ctrl + Super + Space`     | Play/pause     |
| `Ctrl + Super + Equal`     | Next track     |
| `Ctrl + Super + Minus`     | Previous track |
| `Ctrl + Super + Backspace` | Stop playback  |
| `Super + Shift + M`        | Mute volume    |

---

### Miscellaneous

| Keybind               | Action                    |
| --------------------- | ------------------------- |
| `Ctrl + Alt + Delete` | Open shell session menu   |
| `Super + N`           | Toggle shell sidebar      |
| `Ctrl + Alt + C`      | Clear shell notifications |
| `Super + K`           | Show all shell panels     |
| `Super + L`           | Lock screen               |
| `Super + Alt + L`     | Restore shell lockscreen  |
| `Super + Shift + L`   | Run sleep command         |

---

### Clipboard / Emoji

| Keybind                  | Action                               |
| ------------------------ | ------------------------------------ |
| `Super + V`              | Open clipboard history               |
| `Super + Alt + V`        | Open clipboard history (delete mode) |
| `Ctrl + Shift + Alt + V` | Paste latest clipboard entry         |
| `Super + Period`         | Open emoji picker                    |

The clipboard history and the emoji picker are the shell's own popups.

---

### Shell panels and tools

| Keybind               | Action                                        |
| --------------------- | --------------------------------------------- |
| `Super + Tab`         | Toggle the window overview                    |
| `Super + A`           | Toggle the dashboard                          |
| `Super + Shift + U`   | Toggle utilities                              |
| `Super + I`           | Open settings (Nexus)                         |
| `Super + Shift + N`   | Toggle the notepad                            |
| `Super + Shift + T`   | Toggle the to-do list                         |
| `Super + Shift + D`   | Toggle do not disturb                         |
| `Super + Shift + F`   | Toggle floating mode for the workspace        |
| `Ctrl + Alt + Escape` | Click a window to force quit it               |
| `Super + Shift + O`   | Read the text out of part of the screen (OCR) |

The shell binds a few keys itself, whatever the config says: `Alt + Tab` and `Alt + Shift + Tab` for its
window switcher, `Super + Shift + Q` for the QR scanner plugin, and the trackpad gestures for the
overview and the notification popout. All the keys above can be changed on the Keybinds page in Nexus.

---

### Shell

| Keybind                    | Action        |
| -------------------------- | ------------- |
| `Ctrl + Super + Alt + R`   | Restart shell |
| `Ctrl + Super + Shift + R` | Kill shell    |

[shell-repo]: https://github.com/cykler-caelestia/shell
[cli-repo]: https://github.com/cykler-caelestia/cli
