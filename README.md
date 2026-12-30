# Neon Downpour

A rainy neon-city theme for [Omarchy](https://omarchy.org): deep teal, hot pink
and cyan, an animated alley wallpaper, a glowing bar, a desktop HUD and its own
sound effects.

![Neon Downpour desktop](preview.png)

## Install

For the full desktop (bar, HUD and sounds):

```bash
git clone https://github.com/erealz809/omarchy-neon-downpour-theme
cd omarchy-neon-downpour-theme
./install.sh
```

It copies the theme to `~/.config/omarchy/themes/neon-downpour`, connects the
extras and switches to it. Use `./install.sh --no-apply` to install without
switching.

**Installed it from the Omarchy theme marketplace?** That gives you the colors and
wallpapers only, because Omarchy doesn't install code from themes. To add the
rest, switch to another theme, run `omarchy theme remove neon-downpour`, then
use the commands above.

**Requirements:** Omarchy 4, PipeWire, `jq`, `python3` and `dbus-monitor`.
A normal Omarchy install should already have them.

**Desktop HUD (optional):** save the
[Conky](https://github.com/brndnmtthws/conky/releases) 1.27.3 AppImage as
`~/.local/share/conky/conky-1.27.3.AppImage` and make it executable. The HUD
reads AMD CPU and NVIDIA GPU temperatures; other hardware may show blanks.

## What's inside

| Path | What it is |
|---|---|
| `colors.toml`, `shell.bar.toml` | Palette and bar colors |
| `backgrounds/` | One animated and four still wallpapers |
| `desktop/theme-hook` | Turns the extras on with the theme, and off with any other |
| `desktop/plugins/` | Bar, workspaces, and the menu that reports selections |
| `desktop/hud.lua`, `conky.conf` | Desktop HUD |
| `desktop/neon-sounds`, `sounds/` | Sound player and 11 sounds |

## Sounds

Sounds play for startup, opening, closing and switching windows, workspaces,
the Omarchy menu, picking things in it, launching apps, going fullscreen and
notifications. They stay quiet in fullscreen (except when entering it), and
notification sounds follow Do Not Disturb.

```bash
neon-sounds test            # play them all
neon-sounds volume 40       # 0 to 100
neon-sounds mute focus      # silence one: startup open close workspace menu
neon-sounds unmute focus    #   fullscreen notify select confirm launch focus
neon-sounds off             # or: on
```

Your choices are kept in `~/.config/neon-sounds.json`.

To change the sounds, edit `desktop/sounds/make-sounds.py` and run it.

The player only sees *that* a notification arrived, never what it says.

## Uninstall

Switch to another theme, then run:

```bash
~/.config/omarchy/themes/neon-downpour/install.sh --uninstall
```

This removes the extras and leaves the theme folder in place.

## Credits

- Sounds: synthesized for this theme, no samples used.
- Animated wallpaper: "Dark Alley of Night City", downloaded from
  [MotionBGs](https://motionbgs.com/dark-alley-of-night-city); it carries a
  moewalls.com watermark. The wallpapers
  belong to their respective artists; check their terms before redistributing.
