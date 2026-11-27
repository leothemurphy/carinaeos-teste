#!/bin/bash
# CarinaeOS (testes) — a "camada Carinae" noutras distribuições: o que na ISO vem por cima do ambiente e que o
# instalar-universal.sh (só Gravidade, Aurora e apps) não traz:
#   ícones do CarinaeOS (a estrela da Dock, Casa, Música, Órbita, Supernova…), a Central, Boas-vindas,
#   Supernova, Música, Órbita, Céu, Casa, Encerrar, Manual, os papéis de parede CarinaeOS-*, os comandos
#   carinaeos-* e a letra Inter.
# Corre como root (o instalar-ambiente.sh chama-o com sudo):   sudo bash instalar-camada.sh [pasta do repositório]
# O que já existir e for substituído fica ao lado com o fim .antes-carinae-DATA.
set -e
R=${1:-$(cd "$(dirname "$0")" && pwd)}
S=$R/carinae-debian/sistema
T=$R/carinae/tema
DATA=$(date +%Y%m%d-%H%M%S)
[ -d "$S" ] && [ -d "$T" ] || { echo "não encontro $S ou $T"; exit 1; }
[ "$(id -u)" = 0 ] || { echo "corra com sudo"; exit 1; }
copiar() {   # copiar <origem (pasta ou ficheiro)> <destino (pasta)>
    install -d "$2"
    cp -a --backup=simple --suffix=".antes-carinae-$DATA" "$1" "$2"/
}
echo "== Camada Carinae"
# ícones (a estrela da Dock é o carinaeos-estrela)
install -d /usr/share/icons/hicolor/scalable/apps
for f in "$T"/icones/*.svg; do install -m644 "$f" /usr/share/icons/hicolor/scalable/apps/; done
[ -d "$S/usr/share/icons/hicolor" ] && cp -a "$S/usr/share/icons/hicolor/." /usr/share/icons/hicolor/
command -v gtk-update-icon-cache >/dev/null && gtk-update-icon-cache -qtf /usr/share/icons/hicolor || true
echo "  ok  ícones"
# os apps da camada (Central, Boas-vindas, Supernova, Música, Órbita, Céu, Casa, Encerrar, Manual…)
install -d /usr/share/carinaeos
for d in "$S"/usr/share/carinaeos/*; do copiar "$d" /usr/share/carinaeos; done
find /usr/share/carinaeos -name __pycache__ -prune -exec rm -rf {} +
echo "  ok  /usr/share/carinaeos"
# os comandos carinaeos-* (Central, Boas-vindas, Música, …)
for f in "$S"/usr/bin/carinaeos-*; do install -m755 "$f" /usr/bin/; done
[ -d "$S/usr/lib/carinaeos" ] && copiar "$S/usr/lib/carinaeos" /usr/lib
echo "  ok  comandos carinaeos-*"
# atalhos dos apps no Launchpad
for f in "$S"/usr/share/applications/carina*.desktop; do install -m644 "$f" /usr/share/applications/; done
command -v update-desktop-database >/dev/null && update-desktop-database -q /usr/share/applications || true
echo "  ok  atalhos"
# papéis de parede CarinaeOS-*
[ -d "$S/usr/share/wallpapers" ] && { install -d /usr/share/wallpapers; cp -a "$S/usr/share/wallpapers/." /usr/share/wallpapers/; echo "  ok  papéis de parede"; }
# manual
install -d /usr/share/doc/carinaeos/manual
install -m644 "$R"/docs/manual/*.md /usr/share/doc/carinaeos/manual/ 2>/dev/null || true
# boas-vindas no primeiro arranque da sessão
install -m644 "$S/etc/xdg/autostart/carinaeos-boasvindas.desktop" /etc/xdg/autostart/ 2>/dev/null || true
# a letra Inter (a do CarinaeOS) — o nome do pacote muda de distribuição para distribuição
if   command -v dnf    >/dev/null; then dnf install -y rsms-inter-fonts google-noto-color-emoji-fonts >/dev/null 2>&1 || true
elif command -v apt-get >/dev/null; then apt-get install -y fonts-inter fonts-noto-color-emoji >/dev/null 2>&1 || true
elif command -v pacman >/dev/null; then pacman -S --needed --noconfirm inter-font noto-fonts-emoji >/dev/null 2>&1 || true
elif command -v zypper >/dev/null; then zypper -n install google-inter-fonts noto-coloremoji-fonts >/dev/null 2>&1 || true
fi
fc-list 2>/dev/null | grep -qi "Inter" && echo "  ok  letra Inter" || echo "  (a letra Inter não ficou instalada: usa-se a do sistema)"
# o ecrã de bloqueio (carinae-bloqueio) usa o PAM: o "common-auth" só existe no Debian/Ubuntu/openSUSE;
# no Fedora e no Arch é o "system-auth" (sem isto a senha nunca era aceite ao desbloquear)
if [ -f /etc/pam.d/carinae-bloqueio ] && grep -q '@include common-auth' /etc/pam.d/carinae-bloqueio && [ ! -f /etc/pam.d/common-auth ]; then
    printf '%s\n' '# CarinaeOS — ecrã de bloqueio' 'auth include system-auth' 'account include system-auth' > /etc/pam.d/carinae-bloqueio
    echo "  ok  ecrã de bloqueio com o PAM desta distribuição (system-auth)"
fi
echo "== Camada Carinae instalada"
