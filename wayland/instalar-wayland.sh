#!/bin/bash
# CarinaeOS (testes) — a sessão Wayland noutras distribuições (Debian 13, Ubuntu, Fedora, Arch, openSUSE).
# Compila e instala, ao lado da sessão X11 (que não muda):
#   gravidade-wl (gestor de janelas e compositor, wlroots 0.19), aurora-wl (barra, Dock, Launchpad, fundo),
#   carinae-bloqueio-wl, carinae-energia-wl, carinae-captura-wl, carinae-monitores-wl, carinae-telas-wl
#   e a sessão "CarinaeOS Wayland (em teste)" no ecrã de entrada.
# Precisa do ambiente X11 já instalado (instalar-universal.sh): usa as mesmas apps e o mesmo QML.
#   bash wayland/instalar-wayland.sh          (pede a senha para instalar o que falta)
# Se a distribuição não tiver a wlroots 0.19, ela é compilada a partir do código (em /usr/local).
set -u
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/.." && pwd)
SHELL_SRC="$RAIZ/ambiente/shell"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/carinaeos-wl"
REG="$CACHE/compilar.log"
mkdir -p "$CACHE"
: > "$REG"
SUDO=sudo; [ "$(id -u)" = 0 ] && SUDO=""
export PKG_CONFIG_PATH="/usr/local/lib/pkgconfig:/usr/local/lib64/pkgconfig:/usr/local/lib/x86_64-linux-gnu/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
falhar() { echo "  !! $1"; echo "     (registo completo: $REG)"; tail -25 "$REG" | sed 's/^/     | /'; exit 1; }
echo "CarinaeOS Wayland — a preparar"

# --- 0) o que falta, pelo gestor de pacotes da distribuição ------------------------------------
. /etc/os-release 2>/dev/null || true
fam="$ID ${ID_LIKE:-}"
quero_apt="ca-certificates xwayland libxcb-xfixes0-dev libxcb-render0-dev build-essential cmake pkg-config meson ninja-build git wayland-protocols libwayland-dev libxkbcommon-dev
    libcairo2-dev libdrm-dev libxcb1-dev libxcb-res0-dev libxcb-ewmh-dev libinput-dev libudev-dev libseat-dev
    libpixman-1-dev hwdata qt6-base-dev qt6-base-private-dev qt6-declarative-dev qt6-declarative-private-dev
    qt6-wayland qt6-wayland-dev qt6-wayland-dev-tools libpam0g-dev libgbm-dev libegl-dev libgles-dev
    libdisplay-info-dev libliftoff-dev libvulkan-dev glslang-tools libxcb-composite0-dev libxcb-icccm4-dev
    libxcb-render-util0-dev libxcb-xinput-dev libxcb-dri3-dev libxcb-present-dev libxcb-shm0-dev
    libxcb-errors-dev seatd"
quero_dnf="ca-certificates xorg-x11-server-Xwayland xorg-x11-server-Xwayland-devel gcc gcc-c++ cmake pkgconf-pkg-config meson ninja-build git wayland-devel wayland-protocols-devel
    libxkbcommon-devel cairo-devel libdrm-devel libxcb-devel xcb-util-wm-devel libinput-devel systemd-devel
    libseat-devel pixman-devel hwdata hwdata-devel qt6-qtbase-devel qt6-qtbase-private-devel qt6-qtdeclarative-devel
    qt6-qtwayland qt6-qtwayland-devel pam-devel mesa-libgbm-devel mesa-libEGL-devel mesa-libGLES-devel
    libdisplay-info-devel libliftoff-devel vulkan-loader-devel glslang xcb-util-renderutil-devel
    xcb-util-errors-devel"
quero_pacman="ca-certificates xorg-xwayland base-devel cmake pkgconf meson ninja git wayland wayland-protocols libxkbcommon cairo libdrm libxcb
    xcb-util-wm libinput seatd pixman hwdata qt6-base qt6-declarative qt6-wayland pam libdisplay-info
    libliftoff vulkan-headers vulkan-icd-loader glslang xcb-util-renderutil xcb-util-errors"
quero_zypper="ca-certificates xwayland xwayland-devel gcc gcc-c++ cmake pkgconf meson ninja git wayland-devel wayland-protocols-devel libxkbcommon-devel
    cairo-devel libdrm-devel libxcb-devel xcb-util-wm-devel libinput-devel systemd-devel libseat-devel
    pixman-devel hwdata qt6-base-devel qt6-base-private-devel qt6-declarative-devel qt6-declarative-private-devel
    qt6-wayland qt6-wayland-devel qt6-wayland-private-devel pam-devel Mesa-libgbm-devel Mesa-libEGL-devel
    Mesa-libGLESv2-devel libdisplay-info-devel libliftoff-devel vulkan-devel glslang-devel
    xcb-util-renderutil-devel xcb-util-errors-devel"
instalar() {   # instala, um a um, os pacotes que existem (um nome que não exista não pára nada)
    local p
    case "$1" in
    apt)    $SUDO apt-get update -qq >>"$REG" 2>&1
            local l=""; for p in $quero_apt; do apt-cache show "$p" >/dev/null 2>&1 && l="$l $p"; done
            DEBIAN_FRONTEND=noninteractive $SUDO apt-get install -y --no-install-recommends $l >>"$REG" 2>&1
            # a wlroots 0.19, se existir neste Debian/Ubuntu
            apt-cache show libwlroots-0.19-dev >/dev/null 2>&1 && DEBIAN_FRONTEND=noninteractive $SUDO apt-get install -y libwlroots-0.19-dev >>"$REG" 2>&1 ;;
    dnf)    for p in $quero_dnf wlroots-devel; do $SUDO dnf install -y "$p" >>"$REG" 2>&1 || echo "  (sem o pacote $p)"; done ;;
    pacman) $SUDO pacman -Sy --noconfirm >>"$REG" 2>&1
            for p in $quero_pacman wlroots0.19; do $SUDO pacman -S --needed --noconfirm "$p" >>"$REG" 2>&1 || echo "  (sem o pacote $p)"; done ;;
    zypper) for p in $quero_zypper wlroots-devel; do $SUDO zypper -n install "$p" >>"$REG" 2>&1 || echo "  (sem o pacote $p)"; done ;;
    esac
}
case "$fam" in
    *debian*|*ubuntu*)      instalar apt ;;
    *fedora*|*rhel*)        instalar dnf ;;
    *arch*)                 instalar pacman ;;
    *suse*)                 instalar zypper ;;
    *) echo "  (distribuição $ID não conhecida: instale à mão a wlroots 0.19, Qt6 Wayland, libinput, libseat…)" ;;
esac
echo "  ok  pacotes"

# --- 0b) a wlroots 0.19: a da distribuição, ou compilada daqui (fica em /usr/local) ----------------
if ! pkg-config --exists wlroots-0.19; then
    echo "  a distribuição não tem a wlroots 0.19: a compilar a 0.19.3 (uns minutos)…"
    (
        set -e
        cd "$CACHE"
        rm -rf wlroots
        git clone -q --depth 1 --branch 0.19.3 https://gitlab.freedesktop.org/wlroots/wlroots.git wlroots
        cd wlroots
        meson setup build --prefix=/usr/local --buildtype=release -Dexamples=false -Dxwayland=enabled \
            -Dbackends=drm,libinput -Drenderers=gles2,vulkan
        ninja -C build
        $SUDO ninja -C build install
        $SUDO ldconfig || true
    ) >>"$REG" 2>&1 || falhar "não consegui compilar a wlroots 0.19"
    pkg-config --exists wlroots-0.19 || falhar "a wlroots 0.19 compilou mas o pkg-config não a encontra"
fi
echo "  ok  wlroots $(pkg-config --modversion wlroots-0.19)"
scanner=$(pkg-config --variable=wayland_scanner wayland-scanner 2>/dev/null)
[ -x "$scanner" ] || scanner=$(command -v wayland-scanner)
[ -n "$scanner" ] || falhar "falta o wayland-scanner"
protos=$(pkg-config --variable=pkgdatadir wayland-protocols)

# --- 1) a Gravidade-wl -------------------------------------------------------------------------
compilar_gravidade() {
    cd "$AQUI/gravidade-wl" || return 1
    "$scanner" server-header "$protos/stable/xdg-shell/xdg-shell.xml" xdg-shell-protocol.h || return 1
    "$scanner" server-header "$protos/unstable/xdg-decoration/xdg-decoration-unstable-v1.xml" xdg-decoration-unstable-v1-protocol.h || return 1
    "$scanner" server-header "$protos/unstable/idle-inhibit/idle-inhibit-unstable-v1.xml" idle-inhibit-unstable-v1-protocol.h || return 1
    local p
    for p in shell lock screenshot power output; do
        "$scanner" server-header "$AQUI/protocolos/carinae-$p-v1.xml" carinae-$p-v1-protocol.h || return 1
        "$scanner" private-code "$AQUI/protocolos/carinae-$p-v1.xml" carinae-$p-v1-protocol.c || return 1
    done
    # shellcheck disable=SC2046
    cc -O2 -g -std=c11 -Wall -Wno-unused-parameter -DWLR_USE_UNSTABLE -I. \
        $(pkg-config --cflags wlroots-0.19 wayland-server xkbcommon cairo libdrm xcb libinput) \
        -o gravidade-wl gravidade-wl.c carinae-shell-v1-protocol.c carinae-lock-v1-protocol.c \
        carinae-screenshot-v1-protocol.c carinae-power-v1-protocol.c carinae-output-v1-protocol.c \
        $(pkg-config --libs wlroots-0.19 wayland-server xkbcommon cairo libdrm xcb libinput) -lm
}
compilar_gravidade >>"$REG" 2>&1 || falhar "a Gravidade-wl não compilou"
echo "  ok  Gravidade-wl"

# --- 2) a Aurora-wl: uma cópia da Aurora (X11) com as peças Wayland -----------------------------
montar_aurora() {
    local fonte="$CACHE/aurora-fonte" cons="$CACHE/aurora-construcao"
    rm -rf "$fonte" "$cons"
    mkdir -p "$fonte/protocolos"
    cp -a "$SHELL_SRC/src" "$SHELL_SRC/qml-modulos" "$SHELL_SRC/qml" "$fonte/" || return 1
    find "$fonte" -name '*.antes-carinae*' -delete
    rm -f "$fonte/src/x11.h" "$fonte/src/x11.cpp"
    rm -rf "$fonte/src/energia" "$fonte/src/vigia"
    cp -a "$AQUI/aurora-wl/src/." "$fonte/src/" || return 1
    cp "$AQUI/aurora-wl/CMakeLists-wl.txt" "$fonte/CMakeLists.txt" || return 1
    cp "$AQUI/protocolos/carinae-shell-v1.xml" "$fonte/protocolos/" || return 1
    sed -i 's#/.config/carinaeos/dock.json#/.config/carinaeos/dock-wl.json#' "$fonte/src/base/plasmoid.cpp"
    python3 "$AQUI/aurora-wl/adaptar-qml.py" "$fonte/qml" || return 1
    # peças que no Wayland são diferentes de propósito (a luz noturna da barra)
    [ -d "$AQUI/aurora-wl/qml-wl" ] && cp -a "$AQUI/aurora-wl/qml-wl/." "$fonte/qml/"
    cmake -S "$fonte" -B "$cons" -DCMAKE_BUILD_TYPE=RelWithDebInfo -DCMAKE_INSTALL_PREFIX=/usr/local || return 1
    cmake --build "$cons" -j"$(nproc)" || return 1
}
montar_aurora >>"$REG" 2>&1 || falhar "a Aurora-wl não compilou"
echo "  ok  Aurora-wl"

# --- 3) captura, monitores, Telas, bloqueio e energia -------------------------------------------
compilar_clientes() {
    cd "$AQUI/captura-wl" || return 1
    "$scanner" client-header "$AQUI/protocolos/carinae-screenshot-v1.xml" carinae-screenshot-v1-client-protocol.h || return 1
    "$scanner" private-code "$AQUI/protocolos/carinae-screenshot-v1.xml" carinae-screenshot-v1-protocol.c || return 1
    # shellcheck disable=SC2046
    cc -O2 -std=c11 -I. $(pkg-config --cflags wayland-client cairo) -o carinae-captura-wl carinae-captura-wl.c \
        carinae-screenshot-v1-protocol.c $(pkg-config --libs wayland-client cairo) || return 1
    cd "$AQUI/monitores-wl" || return 1
    "$scanner" client-header "$AQUI/protocolos/carinae-output-v1.xml" carinae-output-v1-client-protocol.h || return 1
    "$scanner" private-code "$AQUI/protocolos/carinae-output-v1.xml" carinae-output-v1-protocol.c || return 1
    # shellcheck disable=SC2046
    cc -O2 -std=c11 -I. $(pkg-config --cflags wayland-client) -o carinae-monitores-wl carinae-monitores-wl.c \
        carinae-output-v1-protocol.c $(pkg-config --libs wayland-client) || return 1
    rm -rf "$CACHE/telas-fonte"; mkdir -p "$CACHE/telas-fonte"
    cp "$RAIZ/ambiente/apps/telas/telas.py" "$RAIZ/ambiente/apps/telas/Main.qml" "$CACHE/telas-fonte/" || return 1
    python3 "$AQUI/telas-wl/adaptar-telas.py" "$CACHE/telas-fonte" || return 1
    local n
    for n in bloqueio energia; do
        local fonte="$CACHE/$n-fonte" cons="$CACHE/$n-construcao"
        rm -rf "$fonte" "$cons"; mkdir -p "$fonte"
        cp "$AQUI/$n-wl/"*.cpp "$fonte/" || return 1
        [ -f "$AQUI/$n-wl/Ecra.qml" ] && cp "$AQUI/$n-wl/Ecra.qml" "$fonte/"
        cp "$AQUI/protocolos/"carinae-*-v1.xml "$fonte/" || return 1
        cp "$AQUI/$n-wl/CMakeLists-wl.txt" "$fonte/CMakeLists.txt" || return 1
        cmake -S "$fonte" -B "$cons" -DCMAKE_BUILD_TYPE=RelWithDebInfo -DCMAKE_INSTALL_PREFIX=/usr/local || return 1
        cmake --build "$cons" -j"$(nproc)" || return 1
    done
}
compilar_clientes >>"$REG" 2>&1 || falhar "a captura, os monitores, o bloqueio ou a energia não compilaram"
echo "  ok  captura, monitores, bloqueio e energia"

# --- 4) instalar ---------------------------------------------------------------------------------
instalar_tudo() {
    set -e
    $SUDO install -m 755 "$AQUI/gravidade-wl/gravidade-wl" /usr/local/bin/gravidade-wl
    $SUDO cmake --install "$CACHE/aurora-construcao"
    $SUDO cmake --install "$CACHE/bloqueio-construcao"
    $SUDO cmake --install "$CACHE/energia-construcao"
    for f in carinaeos-wl-testar carinaeos-wl-abrir carinaeos-wl-sessao startcarinae-wl; do
        $SUDO install -m 755 "$AQUI/$f" /usr/local/bin/$f
    done
    $SUDO install -m 755 "$AQUI/captura-wl/carinae-captura-wl" /usr/local/bin/carinae-captura-wl
    $SUDO install -m 755 "$AQUI/monitores-wl/carinae-monitores-wl" /usr/local/bin/carinae-monitores-wl
    $SUDO install -d /usr/local/share/carinaeos-wl/telas
    $SUDO install -m 644 "$CACHE/telas-fonte/telas.py" "$CACHE/telas-fonte/Main.qml" /usr/local/share/carinaeos-wl/telas/
    $SUDO install -m 755 "$AQUI/telas-wl/carinae-telas-wl" /usr/local/bin/carinae-telas-wl
    $SUDO install -d /usr/share/wayland-sessions
    $SUDO install -m 644 "$AQUI/carinaeos-wayland.desktop" /usr/share/wayland-sessions/carinaeos-wayland.desktop
    # o serviço PAM do ecrã de bloqueio: no Debian/Ubuntu/openSUSE há o common-auth; no Fedora/Arch, o system-auth
    if [ ! -f /etc/pam.d/carinae-bloqueio ]; then
        if [ -f /etc/pam.d/common-auth ]; then
            printf '%s\n' '# CarinaeOS — ecrã de bloqueio' '@include common-auth' '@include common-account' | $SUDO tee /etc/pam.d/carinae-bloqueio >/dev/null
        else
            printf '%s\n' '# CarinaeOS — ecrã de bloqueio' 'auth include system-auth' 'account include system-auth' | $SUDO tee /etc/pam.d/carinae-bloqueio >/dev/null
        fi
    fi
    $SUDO ldconfig 2>/dev/null || true
}
( instalar_tudo ) >>"$REG" 2>&1 || falhar "a instalação falhou"
falta=0
for b in gravidade-wl aurora-wl carinae-bloqueio-wl carinae-energia-wl startcarinae-wl; do
    if [ -x /usr/local/bin/$b ]; then
        if ldd /usr/local/bin/$b | grep -q 'not found'; then echo "  !! $b sem bibliotecas:"; ldd /usr/local/bin/$b | grep 'not found'; falta=1; fi
    else echo "  !! falta /usr/local/bin/$b"; falta=1; fi
done
[ $falta = 0 ] || exit 1
echo "  ok  instalado: no ecrã de entrada passa a haver a sessão \"CarinaeOS Wayland (em teste)\""
echo "      (a sessão X11 \"CarinaeOS (Gravidade)\" continua igual)"
