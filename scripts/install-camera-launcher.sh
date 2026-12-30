#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
set -euo pipefail

mode=${1:-install}
if [[ $# -gt 1 || ! $mode =~ ^(install|uninstall)$ ]]; then
    echo 'Usage: bash scripts/install-camera-launcher.sh [install|uninstall]' >&2
    exit 2
fi
if [[ $EUID -eq 0 ]]; then
    echo 'Run this installer as the desktop user, without sudo.' >&2
    exit 1
fi

name=surface7-enable-front-camera.desktop
menu="${XDG_DATA_HOME:-$HOME/.local/share}/applications/$name"
desktop=$(xdg-user-dir DESKTOP)
paths=("$menu")
if [[ $desktop == /* && $desktop != "$HOME" && -d $desktop ]]; then
    paths+=("$desktop/$name")
fi

entry='[Desktop Entry]
Type=Application
Name=Enable Surface Pro 7 Camera
Comment=Make the Surface front camera available to video apps
Icon=camera-web
Categories=AudioVideo;
Terminal=true
Exec=/bin/bash -c "if /usr/bin/sudo /usr/local/sbin/surface7-camera start; then echo '\''Camera ready. Open your video app and select Surface Pro 7 Front Camera.'\''; else echo '\''Camera could not start. See the message above.'\''; fi; read -r -p '\''Press Enter to close. '\''"'

# Refuse to replace or remove files we did not install.
for path in "${paths[@]}"; do
    if [[ -L $path ]] || { [[ -e $path ]] && ! cmp -s -- "$path" <(printf '%s\n' "$entry"); }; then
        printf 'Refusing to overwrite or remove %s\n' "$path" >&2
        exit 1
    fi
done
if [[ $mode == uninstall ]]; then
    rm -f -- "${paths[@]}"
    echo 'Camera launcher removed.'
    exit
fi
if [[ ! -x /usr/local/sbin/surface7-camera ]]; then
    echo 'The Surface camera service must be installed first.' >&2
    exit 1
fi

for path in "${paths[@]}"; do
    mkdir -p -- "${path%/*}"
    if [[ ! -e $path ]]; then
        (set -o noclobber; printf '%s\n' "$entry" >"$path")
    fi
done
printf 'Installed Applications launcher: %s\n' "$menu"
if (( ${#paths[@]} == 2 )); then
    chmod u+x -- "${paths[1]}"
    # GNOME Files uses this metadata to allow launching a desktop shortcut.
    if ! gio set "${paths[1]}" metadata::trusted true; then
        echo 'If prompted, right-click the desktop icon and choose Allow Launching. The Applications launcher is also available.'
    fi
    printf 'Installed desktop shortcut: %s\n' "${paths[1]}"
fi
