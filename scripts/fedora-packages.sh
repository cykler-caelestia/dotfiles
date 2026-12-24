# shellcheck shell=bash
#
# fedora-packages.sh - the packages manifest.toml's components need, on Fedora. Sourced by
# install.sh, after the shell's scripts/distro.sh.
#
# `caelestia install` only installs packages on Arch, and manifest.toml names them the way Arch
# does. On Fedora it puts the configs in place and leaves out everything they configure, so this
# installs the same set first, under Fedora's names.

NOVAE_NERD_VER=3.5.1
NOVAE_NERD_SHA256=04d5e8f903693f9dd13e16f867e994834e681eb3c72c0d337a770dcda09010cf
NOVAE_QTENGINE_VER=0.2.4
NOVAE_QTENGINE_SHA256=8f70dd48c7c2d6d897a1cc023a5436574cfdc288be4f5c0648c6474dd0b4ce87
NOVAE_PAPIRUS_FOLDERS_VER=1.9.0
NOVAE_PAPIRUS_FOLDERS_SHA256=fe8dd8c366f65d51c30462d96cce0dee57a34803fd4e8673a73e05db2e696300
NOVAE_FONT_DIR=/usr/local/share/fonts/novae

# What each of manifest.toml's packages is on Fedora: names from its repos, copr:<owner>/<project>:<name>,
# build:<what> for one of the functions below, or none for what Fedora has no package of. A name
# that is not listed is the same on both.
declare -A NOVAE_FEDORA_NAMES=(
    [ttf-jetbrains-mono-nerd]="build:nerd_font"
    [networkmanager]="NetworkManager"
    [bluez-utils]="bluez-tools"
    [pipewire-pulse]="pipewire-pulseaudio"
    [pipewire-audio]=""
    [pipewire-jack]="pipewire-jack-audio-connection-kit"
    [pwvucontrol]="pavucontrol"
    [noto-fonts]="google-noto-sans-fonts"
    [noto-fonts-cjk]="google-noto-sans-cjk-fonts"
    [noto-fonts-emoji]="google-noto-color-emoji-fonts"
    [hyprpicker]="copr:sdegler/hyprland:hyprpicker"
    [hyprland]="copr:sdegler/hyprland:hyprland"
    [xdg-desktop-portal-hyprland]="copr:sdegler/hyprland:xdg-desktop-portal-hyprland"
    [uwsm]="copr:sdegler/hyprland:uwsm"
    [starship]="copr:atim/starship:starship"
    [adw-gtk-theme]="adw-gtk3-theme"
    [papirus-folders]="build:papirus_folders"
    [qtengine]="build:qtengine"
    [frameworkintegration]="kf6-frameworkintegration"
    [darkly-bin]="copr:deltacopy/darkly:darkly-qt6"
    [local:packages/caelestia-firefox-theme]=none
    [vscodium-bin]=none
    [vscodium-bin-marketplace]=none
    [code]=none
    [zed]=none
    [spotify]=none
    [spicetify-cli]=none
    [spicetify-marketplace-bin]=none
    [equibop-bin]=none
    [todoist-appimage]=none
    [zen-browser-bin]=none
    [obsidian]=none
    [pear-desktop-bin]=none
)

_novae_fetch() {
    # -- _novae_fetch <url> <sha256> <file>
    curl -fsSL -o "$3" "$1" && echo "$2  $3" | sha256sum --check --quiet -
}

novae_fedora_nerd_font_installed() {
    [[ -n $(fc-list "JetBrainsMono Nerd Font" family 2>/dev/null) ]]
}

novae_fedora_build_nerd_font() {
    local tmp=$1
    echo "==> Fetching the JetBrains Mono Nerd Font $NOVAE_NERD_VER"
    _novae_fetch "https://github.com/ryanoasis/nerd-fonts/releases/download/v$NOVAE_NERD_VER/JetBrainsMono.tar.xz" \
        "$NOVAE_NERD_SHA256" "$tmp/font.tar.xz" &&
        mkdir "$tmp/font" && tar -xJf "$tmp/font.tar.xz" -C "$tmp/font" &&
        sudo install -d "$NOVAE_FONT_DIR/JetBrainsMono" &&
        sudo install -m644 "$tmp"/font/JetBrainsMonoNerdFont-*.ttf "$NOVAE_FONT_DIR/JetBrainsMono/" &&
        sudo fc-cache -f "$NOVAE_FONT_DIR"
}

novae_fedora_papirus_folders_installed() {
    command -v papirus-folders >/dev/null 2>&1
}

novae_fedora_build_papirus_folders() {
    local tmp=$1
    echo "==> Fetching papirus-folders $NOVAE_PAPIRUS_FOLDERS_VER"
    _novae_fetch "https://raw.githubusercontent.com/PapirusDevelopmentTeam/papirus-folders/v$NOVAE_PAPIRUS_FOLDERS_VER/papirus-folders" \
        "$NOVAE_PAPIRUS_FOLDERS_SHA256" "$tmp/papirus-folders" &&
        sudo install -Dm755 "$tmp/papirus-folders" /usr/bin/papirus-folders
}

novae_fedora_qtengine_installed() {
    compgen -G "/usr/lib64/qt6/plugins/platformthemes/libqt6engine*" >/dev/null
}

# Qt 6 only: its Qt 5 half needs a second set of KDE's libraries, for apps Fedora hardly has left
novae_fedora_build_qtengine() {
    local tmp=$1 src="$1/qtengine-$NOVAE_QTENGINE_VER"
    echo "==> Building qtengine $NOVAE_QTENGINE_VER, which gives Qt apps their icons and colours"
    caelestia_pkg_install_quiet cmake ninja-build gcc-c++ extra-cmake-modules qt6-qtbase-devel \
        qt6-qtbase-private-devel qt6-qtdeclarative-devel kf6-kconfig-devel kf6-kcolorscheme-devel kf6-kiconthemes-devel &&
        _novae_fetch "https://github.com/kossLAN/qtengine/archive/refs/tags/$NOVAE_QTENGINE_VER.tar.gz" \
            "$NOVAE_QTENGINE_SHA256" "$tmp/qtengine.tar.gz" &&
        tar -xzf "$tmp/qtengine.tar.gz" -C "$tmp" &&
        cmake -S "$src" -B "$src/build" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr \
            -DBUILD_QT5=OFF -DQT6_PLUGINDIR=lib64/qt6/plugins -Wno-dev &&
        cmake --build "$src/build" && sudo cmake --install "$src/build"
}

# -- novae_fedora_build <name>; one of the builds above, unless it is already in
novae_fedora_build() {
    local tmp rc=0
    "novae_fedora_$1_installed" && return 0
    if ${REPO_ONLY:-false}; then
        echo "WARNING: ${1//_/-} is not packaged by Fedora, and --repo-only leaves it out."
        return 0
    fi
    tmp=$(mktemp -d "${TMPDIR:-/var/tmp}/novae-build.XXXXXX") || return 1
    "novae_fedora_build_$1" "$tmp" || rc=1
    rm -rf "$tmp"
    return $rc
}

# -- novae_fedora_packages <manifest.toml> <dots config>; everything the chosen components need.
# Nothing in here stops the install: what is missing is named at the end instead
novae_fedora_packages() {
    local pkg to word project
    local -a wanted=() pkgs=() builds=() missing=() failed=()
    local -A coprs=()
    mapfile -t wanted < <(python3 - "$1" "$2" <<'PY'
import json, sys, tomllib

groups = tomllib.load(open(sys.argv[1], "rb"))["groups"]
picks = json.load(open(sys.argv[2]))["groups"]
seen = {}
for g in groups:
    if g["name"] != "aur_helper":
        for m in g.get("members", []):
            if m["name"] in picks.get(g["name"], []):
                seen.update(dict.fromkeys(m.get("packages", [])))
print(*seen, sep="\n")
PY
    )
    for pkg in "${wanted[@]}"; do
        [[ -n $pkg ]] || continue
        to=${NOVAE_FEDORA_NAMES[$pkg]-$pkg}
        for word in $to; do
            case "$word" in
                none) [[ $pkg == local:* ]] || missing+=("$pkg") ;;
                build:*) builds+=("${word#build:}") ;;
                copr:*)
                    word=${word#copr:}
                    project=${word%%:*}
                    pkgs+=("${word#*:}")
                    coprs[$project]=1
                    ;;
                *) pkgs+=("$word") ;;
            esac
        done
    done

    echo "==> Installing what the dotfiles configure"
    for project in "${!coprs[@]}"; do
        sudo dnf copr enable -y "$project" || echo "WARNING: could not enable the $project COPR."
    done
    if (( ${#pkgs[@]} )) && ! caelestia_pkg_install_quiet "${pkgs[@]}"; then
        # one that cannot be had fails the lot, so go through them one at a time
        for pkg in "${pkgs[@]}"; do
            caelestia_pkg_installed "$pkg" || caelestia_pkg_install_quiet "$pkg" || failed+=("$pkg")
        done
    fi
    for pkg in "${builds[@]+"${builds[@]}"}"; do
        novae_fedora_build "$pkg" || failed+=("${pkg//_/-}")
    done
    if (( ${#failed[@]} )); then
        echo "WARNING: these were not installed: ${failed[*]}. Run the installer again to retry."
    fi
    if (( ${#missing[@]} )); then
        echo "==> Fedora does not package these, so only their configs were installed: ${missing[*]}"
    fi
    return 0
}
