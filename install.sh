#!/bin/bash
# Sets up Neon Downpour's desktop extras (bar, workspaces, Conky, sounds).
#   ./install.sh              install, then switch to the theme
#   ./install.sh --no-apply   install without switching
#   ./install.sh --uninstall  remove everything this script set up
set -euo pipefail

slug=neon-downpour
src=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
theme="$HOME/.config/omarchy/themes/$slug"
desk="$theme/desktop"
hook="$HOME/.config/omarchy/hooks/theme-set.d/50-$slug"
autostart="$HOME/.config/hypr/autostart.lua"
conky="$HOME/.local/share/conky/conky-1.27.3.AppImage"
mark="desktop-conky"

say() { printf '\e[36m::\e[0m %s\n' "$*"; }
die() { printf '\e[31m!!\e[0m %s\n' "$*" >&2; exit 1; }
# Only ever removes links that point into this theme.
unlink_ours() { if [[ -L $1 && $(readlink "$1") == "$theme"/* ]]; then rm "$1"; fi; }
# Links $2 -> $1, but never over a real file or someone else's link.
link() {
  if [[ -L $2 && $(readlink "$2") == "$1" ]]; then return; fi
  [[ ! -e $2 && ! -L $2 ]] || die "$2 already exists and isn't part of this theme. Move it away and try again."
  mkdir -p "$(dirname "$2")"
  ln -s "$1" "$2"
}

case ${1:-} in
"" | --no-apply | --uninstall) ;;
-h | --help) sed -n '2,5s/^# \{0,1\}//p' "$0"; exit 0 ;;
*) die "Unknown option: $1 (try --help)" ;;
esac
command -v omarchy >/dev/null || die "This theme needs Omarchy."

if [[ ${1:-} == --uninstall ]]; then
  if [[ $(cat "$HOME/.local/state/omarchy/current/theme.name" 2>/dev/null) == "$slug" ]]; then
    die "Neon Downpour is in use. Switch to another theme first, then run this again."
  fi
  systemctl --user disable --now -q neon-sounds.service 2>/dev/null || true
  unlink_ours "$HOME/.config/systemd/user/neon-sounds.service"
  systemctl --user daemon-reload
  for id in erealz.menu erealz.workspaces erealz.bar; do unlink_ours "$HOME/.config/omarchy/plugins/$id"; done
  unlink_ours "$HOME/.local/bin/neon-sounds"
  unlink_ours "$HOME/.local/bin/desktop-conky"
  unlink_ours "$hook"
  omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
  say "Extras removed. The theme's files are still in $theme"
  if [[ -f $autostart ]] && grep -q "$mark" "$autostart"; then
    say "You can also delete the $mark line from $autostart"
  fi
  exit 0
fi

missing=()
for cmd in jq python3 pw-play dbus-monitor hyprctl; do command -v "$cmd" >/dev/null || missing+=("$cmd"); done
(( ${#missing[@]} == 0 )) || die "Missing: ${missing[*]}"

if [[ $src != "$(realpath -m "$theme")" ]]; then
  [[ ! -e $theme ]] || die "$theme already exists. Run the install.sh in there, or move it away first."
  say "Copying the theme to $theme"
  mkdir -p "$(dirname "$theme")"
  cp -r "$src" "$theme"
fi
chmod +x "$desk/theme-hook" "$desk/neon-sounds" "$desk/desktop-conky"

say "Connecting the theme's extras"
link "$desk/theme-hook" "$hook"
link "$desk/desktop-conky" "$HOME/.local/bin/desktop-conky"

if [[ -f $autostart ]] && ! grep -q "$mark" "$autostart"; then
  cp "$autostart" "$autostart.bak.$(date +%s)"
  printf '\n-- Conky from the current theme, if it ships one\no.launch_on_start(os.getenv("HOME") .. "/.local/bin/desktop-conky")\n' >>"$autostart"
fi
[[ -x $conky ]] || say "Optional: the desktop widget needs Conky at $conky (see README.md)"

if [[ ${1:-} == --no-apply ]]; then
  say "Done. Turn it on with: omarchy theme set $slug"
else
  say "Switching to Neon Downpour"
  omarchy theme set "$slug"
  say "Done. Hear the sounds with: ~/.local/bin/neon-sounds test"
fi
