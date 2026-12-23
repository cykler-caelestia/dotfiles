#!/usr/bin/env bash
#
# bootstrap.sh — one-line installer: clones these dotfiles and hands off to install.sh,
# which clones and builds the shell itself.
#
# Usage (from anywhere, needs nothing checked out first):
#   curl -fsSL https://raw.githubusercontent.com/novae-dots/dotfiles/main/bootstrap.sh | bash
#
# Pass install.sh's own flags through after --:
#   curl -fsSL .../bootstrap.sh | bash -s -- -y
#   curl -fsSL .../bootstrap.sh | bash -s -- --install-deps false
#
# This script does nothing but clone the repo and exec its install.sh (see install.sh
# --help for what that does) - kept deliberately tiny and separate from install.sh so a
# curl | bash of it can't run anything else, and so install.sh keeps working exactly the
# same whether you get to it through this script or a manual git clone.

set -euo pipefail

REPO_URL="https://github.com/novae-dots/dotfiles.git"
# not novae: that is where install.sh puts the shell
DEST="novae-dotfiles"
# an earlier run's copy, from before the project was renamed
if [[ ! -e $DEST && -d cykler-caelestia-dotfiles/.git ]]; then
    DEST="cykler-caelestia-dotfiles"
fi

# Same checks install.sh itself makes, done here too so a clone (the assets folder alone
# makes this a real download) isn't wasted on a machine that was going to fail anyway.
if command -v pacman >/dev/null; then
    # -Syu, not -S: an install whose package list is a few days old asks the mirrors for
    # versions they no longer have, and Arch does not support a half-updated system anyway
    PKG_INSTALL=(sudo pacman -Syu --needed --noconfirm)
elif command -v dnf >/dev/null; then
    PKG_INSTALL=(sudo dnf install -y)
else
    echo "This project supports Arch Linux (and derivatives) and Fedora." >&2
    exit 1
fi
[[ $EUID -ne 0 ]] || { echo "Run this as your normal user, not root (sudo is used where needed)." >&2; exit 1; }
command -v git >/dev/null || "${PKG_INSTALL[@]}" git

if [[ -d "$DEST" ]]; then
    [[ -d "$DEST/.git" ]] || { echo "./$DEST already exists and isn't a git checkout - move it aside first." >&2; exit 1; }
    # An earlier run's copy would otherwise install whatever was current back then. Brought up
    # to date only when that is safe: nothing changed in it by hand, and a plain fast-forward.
    if [[ -n $(git -C "$DEST" status --porcelain 2>/dev/null) ]]; then
        echo "Found an existing checkout at ./$DEST with local changes, using it as-is."
    elif git -C "$DEST" pull --ff-only --quiet 2>/dev/null; then
        echo "Found an existing checkout at ./$DEST, updated it."
    else
        echo "Found an existing checkout at ./$DEST but could not update it, using it as-is."
    fi
else
    git clone "$REPO_URL" "$DEST"
fi

cd "$DEST"

# Piped into bash, this script's own text is this process's stdin, so by the time it gets
# here stdin is at EOF rather than connected to the terminal - install.sh's confirmation
# prompts need the real thing. Reattach it when one is actually available (it won't be
# under CI or another non-interactive caller, which is what --yes is for).
if ( : < /dev/tty ) 2>/dev/null; then
    exec ./install.sh "$@" < /dev/tty
else
    exec ./install.sh "$@"
fi
