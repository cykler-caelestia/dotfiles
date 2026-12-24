#!/usr/bin/env bash
#
# install-deps.sh — installs build and runtime dependencies for novae
#
# Usage:
#   ./install-deps.sh                    # everything, asking before each step
#   ./install-deps.sh --repo-only        # skip AUR packages (Fedora: the source builds)
#   ./install-deps.sh --yes              # don't ask for confirmation (for scripting/CI)
#   ./install-deps.sh --list-features    # the optional feature groups, one per line
#   ./install-deps.sh --known-features   # every id --features takes, offered or not
#   ./install-deps.sh --features a,b     # only these optional groups (empty for none)
#   ./install-deps.sh --rebuild-libcava  # only rebuild libcava, then stop
#
# Arch and its derivatives install from pacman and the AUR. Fedora installs from
# dnf and two COPRs (quickshell, and the Hyprland one for hyprpicker/hyprsunset),
# and builds what neither has from source; see scripts/fedora-build.sh.
#
# On both, caelestia-lib and the cli (the `caelestia` command) are built from this
# fork's own repos, novae-dots/lib and novae-dots/cli, the way install.sh
# builds the shell. The AUR caelestia-lib and caelestia-cli are upstream's builds,
# which install the same files, so they are removed first if they are there.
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
        --known-features) KNOWN_FEATURES=true; shift ;;
        --rebuild-libcava) REBUILD_LIBCAVA=true; shift ;;
        *) shift ;;
    esac
done
LIST_FEATURES="${LIST_FEATURES:-false}"
KNOWN_FEATURES="${KNOWN_FEATURES:-false}"
REBUILD_LIBCAVA="${REBUILD_LIBCAVA:-false}"
# The distro and build helpers are the shell's, from its checkout (install.sh clones it first
# and says where). Run on its own, this looks where install.sh would have put it.
SHELL_SCRIPTS="${CAELESTIA_SHELL_DIR:-$HOME/novae}/scripts"
# a checkout from before the project was renamed from cykler-caelestia
if [[ -z ${CAELESTIA_SHELL_DIR:-} && ! -f $SHELL_SCRIPTS/distro.sh && -f $HOME/cykler-caelestia/scripts/distro.sh ]]; then
    SHELL_SCRIPTS="$HOME/cykler-caelestia/scripts"
fi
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
    # caelestia-lib and the cli, built further down: what they link (the shell's plugin links
    # the lib too), then what the cli runs
    tomlplusplus wayland wayland-protocols qt6-wayland ffmpeg
    dart-sass wl-clipboard gpu-screen-recorder xdg-utils cliphist fuzzel dconf libnotify
)

# quickshell is what the shell runs on, m3shapes is a QML module it imports,
# cava is linked by the plugin, and ftxui (7 or newer) draws the cli's install and
# update screens. The cli itself is built from source below, not taken from here.
REQ_AUR=(
    aur/quickshell-git
    qt6-m3shapes-git
    libcava
    ftxui
)

# The same on Fedora. Qt is split differently (the -devel packages carry the
# cmake files the build needs), and the fonts/fetch tools are named their own way
FEDORA_REQ_REPO=(
    git cmake ninja-build python3 gcc-c++ pkgconf-pkg-config
    qt6-qtbase-devel qt6-qtbase-private-devel qt6-qtdeclarative-devel
    qt6-qtshadertools-devel qt6-qtmultimedia-devel qt6-qtimageformats qt6-qtsvg
    libqalculate-devel pipewire-devel aubio-devel taglib-devel lm_sensors-devel
    gettext fish curl fontconfig
    # caelestia-lib and the cli, built from source below: what they link (the
    # shell's plugin links the lib too)
    qt6-qtwayland-devel wayland-devel wayland-protocols-devel tomlplusplus-devel
    libavcodec-free-devel libavformat-free-devel libavutil-free-devel libswscale-free-devel
    # and what the cli runs. gpu-screen-recorder is built in fedora-build.sh;
    # dart-sass (only the Discord theme) is not packaged, and the cli skips that
    # theme without it. ftxui is built from source as well, below, since the cli
    # needs version 7 or newer.
    ffmpeg-free xdg-utils fuzzel cliphist wl-clipboard libnotify dconf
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
# The installer's own questions are built from --list-features, and hand the chosen ids back on
# --features. What the Wormhole portals need is not here: that add-on installs it itself.
FEATURES=(
    "screenshots|Screenshots|Copying shots from the region picker and the annotation tool|wl-clipboard||wl-clipboard"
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
    "updates|System updater|Checks for system updates, and takes a Btrfs snapshot first where snapper is set up|pacman-contrib snapper||snapper"
)

feature_field() {
    # -- feature_field <line> <1-indexed field>
    printf '%s' "$1" | cut -d'|' -f"$2"
}

# Whether a group brings anything the required packages do not. One that does not is never
# offered: switched off, its packages would be installed all the same
feature_adds() {
    local p req
    if [[ $DISTRO == fedora ]]; then
        req=" ${FEDORA_REQ_REPO[*]} "
        for p in $(feature_field "$1" 6); do [[ $req == *" $p "* ]] || return 0; done
    else
        req=" ${REQ_REPO[*]} "
        for p in $(feature_field "$1" 4) $(feature_field "$1" 5); do [[ $req == *" $p "* ]] || return 0; done
    fi
    return 1
}

if [[ "$KNOWN_FEATURES" == true ]]; then
    # portals was a group of its own once, and a command written down back then should still run
    printf '%s\n' all portals "${FEATURES[@]%%|*}"
    exit 0
fi

if [[ "$LIST_FEATURES" == true ]]; then
    for f in "${FEATURES[@]}"; do
        feature_adds "$f" || continue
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
    [[ "$FEATURES_SET" == false || "$WANTED" == all ]] && return 0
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


# --- caelestia-lib and the cli -----------------------------------------------
# Built from this fork's repos, for both distros, into /usr, where the shell's
# build finds the lib with find_package and where the AUR packages would have
# put them. Each is kept in a checkout of its own, like the plugins, and brought
# up to date on the next run when it is clean, so a rerun builds what is current.
CAELESTIA_LIB_URL=https://github.com/novae-dots/lib.git
CAELESTIA_CLI_URL=https://github.com/novae-dots/cli.git
CAELESTIA_SRC_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/novae"
# ftxui from source, for where no package has 7 or newer (Fedora, or Arch with
# --repo-only). Into /usr/local, so it never steps on a package's files
CAELESTIA_FTXUI_VER=7.0.3
CAELESTIA_FTXUI_URL=https://github.com/ArthurSonzogni/FTXUI.git
# Packages that own the files these builds install: the old Python cli, and
# upstream's and this fork's own packages of the C++ cli and the lib
CAELESTIA_CLI_PKGS=(caelestia-cli caelestia-cli-git caelestia-lib caelestia-lib-git novae-cli novae-lib)

# -- caelestia_checkout <url> <dir>; clones it, or pulls when the checkout is clean
caelestia_checkout() {
    local url=$1 dir=$2
    if [[ -d $dir/.git ]]; then
        if [[ -n $(git -C "$dir" status --porcelain 2>/dev/null) ]]; then
            echo "==> Using $dir as it is: it has local changes."
        elif ! git -C "$dir" pull --ff-only --quiet; then
            echo "==> Could not update $dir; using it as it is."
        fi
    elif [[ -e $dir ]]; then
        echo "==> $dir is there but is not a git checkout. Move it aside and run this again." >&2
        return 1
    else
        mkdir -p "$(dirname "$dir")"
        # all of the history: the version comes from its tags
        git clone --quiet "$url" "$dir"
    fi
}

# -- caelestia_cmake_install <dir> [cmake args...]; configures, builds and installs into /usr.
# The version is read from `git describe --tags`, which a checkout without tags cannot answer,
# so there it falls back to a fixed one, as the shell's build does
caelestia_cmake_install() {
    local dir=$1
    shift
    local args=(-S "$dir" -B "$dir/build" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
        -DDISTRIBUTOR=novae "$@")
    git -C "$dir" describe --tags --abbrev=0 &>/dev/null || args+=(-DVERSION=0.0.0)
    cmake "${args[@]}" && cmake --build "$dir/build" && sudo cmake --install "$dir/build"
}

# The newest ftxui any installed cmake config says it is, or nothing
caelestia_ftxui_version() {
    local f
    for f in /usr/lib*/cmake/ftxui/ftxui-config-version.cmake /usr/local/lib*/cmake/ftxui/ftxui-config-version.cmake; do
        if [[ -f $f ]]; then
            sed -n 's/^set(PACKAGE_VERSION "\([0-9.]*\)").*/\1/p' "$f"
        fi
    done | sort -V | tail -n1
}

caelestia_ftxui_ok() {
    local v
    v=$(caelestia_ftxui_version)
    [[ -n $v && $(printf '%s\n' 7 "$v" | sort -V | head -n1) == 7 ]]
}

caelestia_build_ftxui() {
    local tmp rc
    tmp=$(mktemp -d "${TMPDIR:-/tmp}/novae-build.XXXXXX")
    echo "==> Building ftxui $CAELESTIA_FTXUI_VER, which the cli needs and no package here has new enough"
    (
        set -e
        git clone --quiet --depth 1 --branch "v$CAELESTIA_FTXUI_VER" "$CAELESTIA_FTXUI_URL" "$tmp/ftxui"
        cmake -S "$tmp/ftxui" -B "$tmp/ftxui/build" -G Ninja -DCMAKE_BUILD_TYPE=Release \
            -DCMAKE_INSTALL_PREFIX=/usr/local -DFTXUI_BUILD_EXAMPLES=OFF -DFTXUI_BUILD_DOCS=OFF \
            -DFTXUI_BUILD_TESTS=OFF -DFTXUI_ENABLE_INSTALL=ON
        cmake --build "$tmp/ftxui/build"
        sudo cmake --install "$tmp/ftxui/build"
    )
    rc=$?
    rm -rf "$tmp"
    return $rc
}

# The packages and the Fedora venv that would sit on the same files, or on PATH ahead of them
caelestia_remove_old_cli() {
    local pkg found=()
    for pkg in "${CAELESTIA_CLI_PKGS[@]}"; do
        caelestia_pkg_installed_exact "$pkg" && found+=("$pkg")
    done
    if (( ${#found[@]} )); then
        echo
        echo "==> ${found[*]} would conflict with the lib and cli built here (the AUR ones are"
        echo "    upstream's builds, and caelestia-cli is the old Python cli), so they have to go."
        confirm "Remove ${found[*]}?" || return 1
        # -dd: what they provided is about to be put back by the build, so nothing that
        # depends on them should go with them
        if [[ $DISTRO == fedora ]]; then
            sudo dnf remove -y "${found[@]}"
        else
            sudo pacman -Rdd --noconfirm "${found[@]}"
        fi
    fi
    # The old Python cli on Fedora: a venv in /opt, linked into /usr/local/bin, which comes
    # before /usr/bin on PATH and would keep answering to `caelestia`
    if [[ -d /opt/caelestia-cli ]]; then
        echo "==> Removing the old Python cli from /opt/caelestia-cli"
        [[ $(readlink /usr/local/bin/caelestia 2>/dev/null) == /opt/caelestia-cli/* ]] &&
            sudo rm -f /usr/local/bin/caelestia
        sudo rm -rf /opt/caelestia-cli
    fi
    return 0
}

# Everything above, in order: the lib first, since the cli (and the shell) build against it
caelestia_build_cli_stack() {
    local src_lib="$CAELESTIA_SRC_DIR/lib" src_cli="$CAELESTIA_SRC_DIR/cli"
    # checkouts from before the rename are used where they are
    local old_src="${XDG_DATA_HOME:-$HOME/.local/share}/cykler-caelestia"
    if [[ ! -d $src_lib/.git && -d $old_src/lib/.git ]]; then src_lib="$old_src/lib"; fi
    if [[ ! -d $src_cli/.git && -d $old_src/cli/.git ]]; then src_cli="$old_src/cli"; fi
    caelestia_remove_old_cli || {
        echo "==> Kept them, so caelestia-lib and the cli were not built. The shell will not build without the lib."
        return 1
    }
    if ! caelestia_ftxui_ok; then
        caelestia_build_ftxui || return 1
    fi
    echo
    echo "==> Building caelestia-lib from $CAELESTIA_LIB_URL"
    caelestia_checkout "$CAELESTIA_LIB_URL" "$src_lib" &&
        caelestia_cmake_install "$src_lib" || return 1
    sudo ldconfig
    echo
    echo "==> Building the cli from $CAELESTIA_CLI_URL"
    caelestia_checkout "$CAELESTIA_CLI_URL" "$src_cli" &&
        caelestia_cmake_install "$src_cli" || return 1
}

# Asked once, on both distros, and not optional either: the shell builds against the lib
caelestia_offer_cli_stack() {
    echo
    echo "==> caelestia-lib and the cli (the \`caelestia\` command) are built from source, from"
    echo "    novae-dots/lib and novae-dots/cli. The shell builds against the lib,"
    echo "    so neither is optional."
    if confirm "Build and install them now?"; then
        caelestia_build_cli_stack ||
            echo "==> caelestia-lib and the cli did not build. Rerun ./install-deps.sh to retry."
    else
        echo "==> Skipped. The shell will not build until caelestia-lib is installed."
    fi
}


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
        echo "    run without m3shapes, libcava and the Material Symbols font, and"
        echo "    cannot record without gpu-screen-recorder."
        # these come from this fork's own repos, not from outside Fedora's, so they are built all the same
        caelestia_offer_cli_stack
        exit 0
    fi

    echo
    echo "==> Fedora does not package these, so they are built here: m3shapes"
    echo "    (a QML module the shell imports), libcava (the visualiser), the"
    echo "    Material Symbols font and gpu-screen-recorder (screen recording)."
    echo "    Not optional either."
    if confirm "Build and install them now?"; then
        caelestia_fedora_build_all ||
            echo "==> Rerun ./install-deps.sh to retry what failed."
    else
        echo "==> Skipped. The shell will not run until these are installed."
    fi

    caelestia_offer_cli_stack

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
    # not from the AUR, so built all the same (ftxui then comes from source too)
    caelestia_offer_cli_stack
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
    caelestia_offer_cli_stack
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
        if [[ ${p##*/} == quickshell-git ]] && caelestia_pkg_installed_exact quickshell; then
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

caelestia_offer_cli_stack

echo
echo "==> Done."
echo "Next: ./install.sh builds and installs the shell, if it is not what ran this."
