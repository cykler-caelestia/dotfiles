#!/usr/bin/env bash
# Repaints the app themes from the shell's current scheme. The CLI runs this after every scheme or
# wallpaper change (theme.postHook in ~/.config/caelestia/config.json), and it only touches the themes
# whose component is installed, so it is safe to leave in place when some of them are not.

config="${XDG_CONFIG_HOME:-$HOME/.config}"

renderers=(
    "$config/fastfetch/render.py"
    "$config/browsers/render.py"
    "$config/obsidian/render.py"
    "$config/YouTube Music/themes/render.py"
)

for renderer in "${renderers[@]}"; do
    [[ -f $renderer ]] || continue
    python3 "$renderer" >/dev/null || echo "theme-hooks: $renderer failed" >&2
done

exit 0
