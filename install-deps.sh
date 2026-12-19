#!/usr/bin/env bash
#
# install-deps.sh — installs build and runtime dependencies for cykler-caelestia
#
# Usage:
#   ./install-deps.sh                    # everything, asking before each step
#   ./install-deps.sh --repo-only        # skip AUR packages (Fedora: the source builds)
#   ./install-deps.sh --yes              # don't ask for confirmation (for scripting/CI)
#   ./install-deps.sh --list-features    # the optional feature groups, one per line
#   ./install-deps.sh --features a,b     # only these optional groups (empty for none)
#   ./install-deps.sh --rebuild-libcava  # only rebuild libcava, then stop
#
# Arch and its derivatives install from pacman and the AUR. Fedora installs from
# dnf and two COPRs (quickshell, and the Hyprland one for hyprpicker/hyprsunset),
# and builds what neither has from source; see scripts/fedora-build.sh.
#
# Packages come in two kinds. The required ones are not a choice: the plugin
# links libqalculate, libpipewire, aubio, taglib, libsensors and cava at build time, the
# shell will not start without quickshell or its icon font, and nothing builds
# without cmake. Those are installed, not offered. Everything else belongs to a
# feature that the shell does without, and those are the groups below.


set -euo pipefail

REPO_ONLY=false
ASSUME_YES=false
# unset means every group; set (even to empty) means exactly what was asked for
FEATURES_SET=false
WANTED=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --repo-only) REPO_ONLY=true; shift ;;
        --yes|-y) ASSUME_YES=true; shift ;;
        --features) WANTED="${2-}"; FEATURES_SET=true; shift 2 ;;
        --features=*) WANTED="${1#*=}"; FEATURES_SET=true; shift ;;
        --list-features) LIST_FEATURES=true; shift ;;
        --rebuild-libcava) REBUILD_LIBCAVA=true; shift ;;
        *) shift ;;
    esac
done
LIST_FEATURES="${LIST_FEATURES:-false}"
REBUILD_LIBCAVA="${REBUILD_LIBCAVA:-false}"
# The distro and build helpers are the shell's, from its checkout (install.sh clones it first
# and says where). Run on its own, this looks where install.sh would have put it.
SHELL_SCRIPTS="${CAELESTIA_SHELL_DIR:-$HOME/cykler-caelestia}/scripts"
if [[ ! -f $SHELL_SCRIPTS/distro.sh ]]; then
    echo "install-deps.sh: the shell's checkout is not at ${SHELL_SCRIPTS%/scripts}. Run ./install.sh, which clones it," >&2
    echo "                 or set CAELESTIA_SHELL_DIR to where it is." >&2
    exit 1
fi

# shellcheck source=scripts/distro.sh
source "$SHELL_SCRIPTS/distro.sh"
DISTRO=$(caelestia_distro)
if [[ -z $DISTRO ]]; then
    caelestia_unsupported_msg >&2
    exit 1
fi


# --- Required: not offered, because nothing works without them ---------------
#
# build: nothing compiles without these
# qt: the toolkit the whole shell is
# plugin: pkg_check_modules(... REQUIRED) in plugin/CMakeLists.txt, so the build
#   fails outright if any of them is missing
# translations: the I18n module runs scripts/trs.fish, which is fish and calls
#   msgfmt from gettext, so both are needed even though nothing links them
REQ_REPO=(
    git cmake ninja qt6-shadertools python
    qt6-base qt6-declarative qt6-imageformats qt6-multimedia
    libqalculate libpipewire aubio taglib lm_sensors
    gettext fish
    ttf-material-symbols-variable
)

# quickshell is what the shell runs on, m3shapes is a QML module it imports,
# cava is linked by the plugin, the symbols font draws every icon in the shell,
# and the cli is the `caelestia` command the installer starts the shell with
REQ_AUR=(
    aur/quickshell-git
    qt6-m3shapes-git
    libcava
    caelestia-cli
)

# The same on Fedora. Qt is split differently (the -devel packages carry the
# cmake files the build needs), and the fonts/fetch tools are named their own way
FEDORA_REQ_REPO=(
    git cmake ninja-build python3 gcc-c++ pkgconf-pkg-config
    qt6-qtbase-devel qt6-qtbase-private-devel qt6-qtdeclarative-devel
    qt6-qtshadertools-devel qt6-qtmultimedia-devel qt6-qtimageformats qt6-qtsvg
    libqalculate-devel pipewire-devel aubio-devel taglib-devel lm_sensors-devel
    gettext fish curl fontconfig
    # what the caelestia cli runs. On Arch its package depends on these; here
    # it is a bare venv (fedora-build.sh), so they have to be listed.
    # gpu-screen-recorder is built in fedora-build.sh; dart-sass (only the
    # Discord theme) is not packaged, and the cli skips that theme without it.
    swappy fuzzel cliphist wl-clipboard grim slurp libnotify dconf
)

# quickshell-git from the errornointernet/quickshell COPR: Fedora's own
# quickshell is an older snapshot that leaves the shell blank
FEDORA_COPRS=(errornointernet/quickshell)
# Hyprland is not in Fedora's repos either, so it and its portal come from
# sdegler/hyprland on every install, not only when a feature needs something
# from that COPR
FEDORA_HYPR_COPR=sdegler/hyprland
FEDORA_COPRS+=("$FEDORA_HYPR_COPR")
FEDORA_REQ_COPR=(quickshell-git hyprland xdg-desktop-portal-hyprland xdg-desktop-portal-gtk)


# --- Optional: one line per feature the shell can do without ------------------
#
# id|label|summary|repo packages|aur packages|fedora packages
# Fedora packages marked copr: come from $FEDORA_HYPR_COPR, enabled for every install.
# Keep in step with the installer window, which builds its switches from
# --list-features and hands the chosen ids back on --features.
FEATURES=(
    "screenshots|Screenshots|The area picker, the screenshot editor and copying shots|grim slurp wl-clipboard||grim slurp wl-clipboard"
    "ocr|Screen OCR|Reads the text out of any part of the screen|tesseract tesseract-data-eng||tesseract tesseract-langpack-eng"
    "qr|QR & barcode scanner|Reads QR codes and barcodes from a part of the screen|zbar||zbar"
    "picker|Colour picker|Picks a colour from anywhere on screen|hyprpicker||copr:hyprpicker"
    "brightness|Brightness|The backlight, and external monitors over DDC|brightnessctl ddcutil||brightnessctl ddcutil"
    "nightlight|Night light|Warms the screen's colour temperature in the evening|hyprsunset||copr:hyprsunset"
    "sensors|Sensors & power|Temperatures, fan readings and power profiles|lm_sensors power-profiles-daemon||lm_sensors power-profiles-daemon"
    "network|Network|The network widget, its list and its controls|networkmanager||NetworkManager"
    "web|Weather & tiles|Fetches the weather and the desktop tiles|curl jq||curl jq"
    "calendar|Calendar events|Marks the days with GNOME Calendar events on the dashboard|gnome-calendar evolution-data-server python-gobject||gnome-calendar evolution-data-server python3-gobject"
    "camera|Camera alerts|Says in the notch when an app starts using the camera|inotify-tools||inotify-tools"
    "desktop|Desktop links|Opening links, and notifications from scripts|xdg-utils libnotify||xdg-utils libnotify"
    "fonts|Extra fonts|Rubik and Cascadia Code Nerd Font|ttf-cascadia-code-nerd|ttf-rubik-vf|google-rubik-fonts cascadia-code-nf-fonts"
    "builds|Build watcher|Follows a GitHub repository's deploys in the notch and the builds card|github-cli||gh"
    "updates|System updater|Checks pending system updates and creates pre-update Btrfs snapshots|pacman-contrib snapper||snapper"
    "portals|Desktop portals (Wormhole)|Builds AstraSuite's Wormhole portal backend, for dialogs that match the shell|qt6-svg wayland wayland-protocols glib2||qt6-qtsvg-devel glib2-devel wayland-devel wayland-protocols-devel"
)

feature_field() {
    # -- feature_field <line> <1-indexed field>
    printf '%s' "$1" | cut -d'|' -f"$2"
}

if [[ "$LIST_FEATURES" == true ]]; then
    for f in "${FEATURES[@]}"; do
        id=$(feature_field "$f" 1)
        label=$(feature_field "$f" 2)
        summary=$(feature_field "$f" 3)
        if [[ $DISTRO == fedora ]]; then
            pkgs=$(feature_field "$f" 6)
            pkgs=${pkgs//copr:/}
        else
            pkgs="$(feature_field "$f" 4) $(feature_field "$f" 5)"
        fi
        printf '%s\t%s\t%s\t%s\n' "$id" "$label" "$summary" "$(echo $pkgs)"
    done
    exit 0
fi

feature_wanted() {
    # -- feature_wanted <id>; every group unless --features said otherwise
    [[ "$FEATURES_SET" == false ]] && return 0
    local want
    IFS=',' read -ra want <<< "$WANTED"
    local w
    for w in "${want[@]}"; do
        [[ "$w" == "$1" ]] && return 0
    done
    return 1
}

confirm() {
    # -- confirm "prompt text"
    local prompt="$1"
    if [[ "$ASSUME_YES" == true ]]; then
        return 0
    fi
    read -rp "$prompt [Y/n] " reply
    [[ ! "$reply" =~ ^[Nn]$ ]]
}

# shellcheck source=scripts/deps-check.sh
source "$SHELL_SCRIPTS/deps-check.sh"

if [[ "$REBUILD_LIBCAVA" == true ]]; then
    caelestia_rebuild_libcava
    exit
fi


# --- Fedora ------------------------------------------------------------------
# Its own flow end to end: repos and COPRs through dnf, then the source builds.
# Arch's is below.
if [[ $DISTRO == fedora ]]; then
    # shellcheck source=scripts/fedora-build.sh
    source "$SHELL_SCRIPTS/fedora-build.sh"

    F_PKGS=("${FEDORA_REQ_REPO[@]}" "${CAELESTIA_FEDORA_BUILD_DEPS[@]}")
    F_COPR_PKGS=("${FEDORA_REQ_COPR[@]}")
    PICKED=()
    for f in "${FEATURES[@]}"; do
        id=$(feature_field "$f" 1)
        feature_wanted "$id" || continue
        PICKED+=("$(feature_field "$f" 2)")
        for p in $(feature_field "$f" 6); do
            if [[ $p == copr:* ]]; then
                F_COPR_PKGS+=("${p#copr:}")
            else
                F_PKGS+=("$p")
            fi
        done
    done

    COPRS=("${FEDORA_COPRS[@]}")

    echo "==> Required, from Fedora's repos. The shell cannot build or run"
    echo "    without these, so they are not optional:"
    printf '    %s\n' "${FEDORA_REQ_REPO[@]}"
    echo
    echo "==> From COPR (${COPRS[*]}):"
    printf '    %s\n' "${F_COPR_PKGS[@]}"
    if (( ${#PICKED[@]} )); then
        echo
        echo "==> Also, for the features you asked for: ${PICKED[*]}"
    fi
    echo
    if confirm "Enable the COPRs and install these?"; then
        # dnf5 has copr built in, dnf4 needs the plugin; this name works on both
        sudo dnf install -y 'dnf-command(copr)'
        for c in "${COPRS[@]}"; do
            sudo dnf copr enable -y "$c"
        done
        # --allowerasing: quickshell-git replaces Fedora's own quickshell if it
        # is there. dnf lists what it is about to touch and asks before it does.
        dnf_yes=()
        [[ "$ASSUME_YES" == true ]] && dnf_yes=(-y)
        sudo dnf install "${dnf_yes[@]}" --allowerasing "${F_PKGS[@]}" "${F_COPR_PKGS[@]}"
    else
        echo "==> Skipped. You'll need to install these manually:"
        printf '    %s\n' "${F_PKGS[@]}" "${F_COPR_PKGS[@]}"
    fi

    if [[ "$REPO_ONLY" == true ]]; then
        echo "==> --repo-only set, skipping the source builds. The shell will NOT"
        echo "    run without m3shapes, libcava, caelestia-cli and the Material Symbols font,"
        echo "    and cannot record without gpu-screen-recorder."
        exit 0
    fi

    echo
    echo "==> Fedora does not package these, so they are built here: m3shapes"
    echo "    (a QML module the shell imports), libcava (the visualiser), the"
    echo "    caelestia cli, the Material Symbols font and gpu-screen-recorder"
    echo "    (screen recording). Not optional either."
    if confirm "Build and install them now?"; then
        caelestia_fedora_build_all ||
            echo "==> Rerun ./install-deps.sh to retry what failed."
    else
        echo "==> Skipped. The shell will not run until these are installed."
    fi

    if caelestia_libcava_stale; then
        echo
        echo "==> libcava is installed but does not load; it asks for:"
        caelestia_libcava_missing | sed 's/^/        /'
        if confirm "Rebuild libcava now?"; then
            caelestia_rebuild_libcava || echo "==> Rebuild did not finish."
        fi
    fi

    echo
    echo "==> Done."
    exit 0
fi


# --- Arch --------------------------------------------------------------------

# makepkg needs the base-devel group and does not pull it in itself. A fresh Arch
# install has none of it, so a build stops on "Cannot find the fakeroot binary"
# and "Cannot find the debugedit binary", and neither message names the group
# that fixes it. Every AUR package here, and an AUR helper itself, is built with
# makepkg, so this runs before any of those builds.
BUILD_TOOLS=(gcc make pkgconf fakeroot debugedit)

# One per line, empty when all of them are there.
caelestia_missing_build_tools() {
    local t
    for t in "${BUILD_TOOLS[@]}"; do
        command -v "$t" >/dev/null 2>&1 || printf '%s\n' "$t"
    done
}

# Returns nonzero when a tool is still missing after asking. base-devel is a
# group, so pacman takes it by name and expands it.
caelestia_ensure_build_tools() {
    local missing
    missing=$(caelestia_missing_build_tools)
    [[ -z $missing ]] && return 0
    echo
    echo "==> Missing build tools: $(echo $missing)"
    echo "    makepkg cannot build AUR packages without them. They come with"
    echo "    base-devel, which Arch does not install by default."
    if confirm "Install base-devel now?"; then
        caelestia_pkg_install_quiet base-devel
        missing=$(caelestia_missing_build_tools)
        [[ -z $missing ]] && return 0
        echo "==> Still missing: $(echo $missing)"
    fi
    echo "    Install the group and rerun: sudo pacman -S base-devel"
    return 1
}

REPO_PKGS=("${REQ_REPO[@]}")
AUR_PKGS=("${REQ_AUR[@]}")
PICKED=()
for f in "${FEATURES[@]}"; do
    id=$(feature_field "$f" 1)
    feature_wanted "$id" || continue
    PICKED+=("$(feature_field "$f" 2)")
    # unquoted on purpose: these are space separated lists, not single words
    for p in $(feature_field "$f" 4); do REPO_PKGS+=("$p"); done
    for p in $(feature_field "$f" 5); do AUR_PKGS+=("$p"); done
done

# Where a dependency can be met by more than one package, pacman stops partway through and
# asks which one, and the first in its list is seldom the one these dotfiles use. These are
# the ones this install reaches. Each is only asked for when nothing installed provides it
# yet, so a system that has already chosen (jack2, say) keeps its choice rather than being
# asked to swap it out.
PREFERRED_PROVIDERS=(
    "jack|pipewire-jack"
    "qt6-multimedia-backend|qt6-multimedia-ffmpeg"
    "ttf-font|noto-fonts"
    "libxtables.so|iptables"
)
for entry in "${PREFERRED_PROVIDERS[@]}"; do
    pacman -T "${entry%%|*}" >/dev/null 2>&1 || REPO_PKGS+=("${entry#*|}")
done

# The AUR builds need base-devel. Taking it in the same transaction as the rest saves a
# second pacman run, and a second question, before the first build
if [[ "$REPO_ONLY" != true && -n $(caelestia_missing_build_tools) ]]; then
    REPO_PKGS+=(base-devel)
fi

echo "==> Required, from the official repos. The shell cannot build or run"
echo "    without these, so they are not optional:"
printf '    %s\n' "${REQ_REPO[@]}"
if (( ${#PICKED[@]} )); then
    echo
    echo "==> Also, for the features you asked for: ${PICKED[*]}"
fi
echo
# -Syu, not -S. Arch does not support installing into a half-updated system:
# pulling one package from a newer repo than the rest gives you errors like
# "installing libpipewire breaks dependency 'libpipewire=<older>' required by
# pipewire", because the rest of that stack is still pinned to the old version.
# The question below is the one yes for all of it, so pacman is not asked again; with
# the providers picked above it has nothing left to ask, and a conflict it cannot
# settle on its own still stops it (--noconfirm answers no to removing anything).
echo "==> Arch cannot install into a half-updated system, so this brings the"
echo "    system up to date first."
echo
if confirm "Update the system and install these?"; then
    sudo pacman -Syu --needed --noconfirm "${REPO_PKGS[@]}"
else
    echo "==> Skipped repo packages. You'll need to install these manually:"
    printf '    %s\n' "${REPO_PKGS[@]}"
fi

if [[ "$REPO_ONLY" == true ]]; then
    echo "==> --repo-only set, skipping AUR packages."
    echo "You'll need to install manually: ${AUR_PKGS[*]}"
    exit 0
fi

echo
echo "==> Required, from the AUR. quickshell is what the shell runs on, so these"
echo "    are not optional either:"
printf '    %s\n' "${AUR_PKGS[@]}"
echo
if ! confirm "Build and install these from the AUR?"; then
    echo "==> Skipped AUR packages. You'll need to install these manually:"
    printf '    %s\n' "${AUR_PKGS[@]}"
    exit 0
fi

# --- Find or install an AUR helper ---
AUR_HELPER=""
for helper in yay paru; do
    if command -v "$helper" >/dev/null 2>&1; then
        AUR_HELPER="$helper"
        break
    fi
done

if [[ -z "$AUR_HELPER" ]]; then
    echo
    # neither yay nor paru: the yes above covers building one, since nothing in the
    # AUR can be reached without it
    echo "==> No AUR helper (yay/paru) found, so building yay first."
    caelestia_ensure_build_tools ||
        { echo "==> yay cannot be built, so the AUR packages stay uninstalled."; exit 1; }
    tmpdir=$(mktemp -d)
    git clone --quiet https://aur.archlinux.org/yay.git "$tmpdir/yay"
    (cd "$tmpdir/yay" && makepkg -si --noconfirm)
    rm -rf "$tmpdir"
    AUR_HELPER="yay"
fi

# a helper can be there with base-devel missing: the AUR packages it pulls still
# build here, through makepkg. Without the quiet flags yay stops to ask about clean
# builds and diffs, which mean nothing to someone installing a shell (paru's review
# menu is the same question), and --noconfirm because the yes above already covers it.
# --useask lets the helper answer yes when a package it installs conflicts with one already
# there, but not every yay version does that with --noconfirm: the conflict prompt is still
# answered no and the whole AUR step stops. The one pair that hits this here is the stable
# quickshell from the repos and quickshell-git, so quickshell-git is taken out of the first
# batch, and the stable quickshell is removed for it only after the rest is in. That way an
# installer window drawn by the stable quickshell keeps its files while they build
aur_quiet=(--noconfirm --useask)
case $AUR_HELPER in
    yay) aur_quiet+=(--answerclean All --answerdiff None) ;;
    paru) aur_quiet+=(--skipreview) ;;
esac
if caelestia_ensure_build_tools; then
    AUR_REST=()
    AUR_QUICKSHELL=()
    for p in "${AUR_PKGS[@]}"; do
        if [[ ${p##*/} == quickshell-git ]] && caelestia_pkg_installed quickshell; then
            AUR_QUICKSHELL+=("$p")
        else
            AUR_REST+=("$p")
        fi
    done
    if (( ${#AUR_REST[@]} )); then
        "$AUR_HELPER" -S --needed "${aur_quiet[@]}" "${AUR_REST[@]}"
    fi
    if (( ${#AUR_QUICKSHELL[@]} )); then
        echo
        echo "==> The stable quickshell from the repos conflicts with quickshell-git,"
        echo "    which the shell runs on. quickshell has to go first."
        if confirm "Remove quickshell and install quickshell-git?"; then
            sudo pacman -R --noconfirm quickshell
            "$AUR_HELPER" -S --needed "${aur_quiet[@]}" "${AUR_QUICKSHELL[@]}"
        else
            echo "==> Skipped quickshell-git. The shell will not run until it is installed:"
            echo "    sudo pacman -R quickshell && $AUR_HELPER -S quickshell-git"
        fi
    fi
else
    echo "==> Without base-devel the AUR build cannot run. After installing it:"
    echo "    $AUR_HELPER -S --needed ${AUR_PKGS[*]}"
fi

# --- Check that libcava still loads ------------------------------------------
# --needed leaves an installed libcava alone, and pacman only knows the package
# it depends on, not the sonames inside it: a library taking a soname bump (sndio
# 1.11 dropped libsndio.so.7) leaves the installed libcava unloadable and pacman
# says nothing. The shell links it, so catching that here is the difference
# between a working install and one that will not start. See scripts/deps-check.sh.
if caelestia_libcava_stale; then
    echo
    echo "==> The installed libcava is out of date: it asks for libraries this"
    echo "    system no longer has:"
    caelestia_libcava_missing | sed 's/^/        /'
    echo
    echo "    Something it links changed soname after libcava was built (sndio"
    echo "    1.11 dropping libsndio.so.7 is the usual one). Pacman sees the"
    echo "    dependency as satisfied, and the shell will not start until it is"
    echo "    rebuilt against what is installed now."
    if confirm "Rebuild libcava now?"; then
        caelestia_ensure_build_tools && caelestia_rebuild_libcava ||
            echo "==> Rebuild did not finish. Run 'yay -S --rebuild --answerclean All libcava' by hand."
    else
        echo "==> Skipped. Before starting the shell, run:"
        echo "    yay -S --rebuild --answerclean All libcava"
    fi
fi

echo
echo "==> Done."
echo "Next: ./install.sh builds and installs the shell, if it is not what ran this."
