#!/bin/bash
# CarinaeOS (testes) — instala o ambiente (Gravidade, Aurora e os apps Carinae) na distribuição que já usa:
# Debian, Ubuntu, Fedora, Arch/Manjaro e openSUSE. Num terminal:
#
#   curl -fsSL https://raw.githubusercontent.com/leothemurphy/carinaeos-teste/main/instalar-ambiente.sh | bash
#
# Descarrega a versão mais recente deste repositório para ~/carinaeos-teste, instala o que falta (pede a
# senha), compila e instala em /usr/local, e põe por cima a "camada Carinae" (instalar-camada.sh: ícones,
# Central, Boas-vindas, Supernova, Música, papéis de parede…). O ambiente que já tem fica onde está: no ecrã de entrada passa a
# haver também a sessão "CarinaeOS (Gravidade)".
set -e
DEST="$HOME/carinaeos-teste"
URL=https://github.com/leothemurphy/carinaeos-teste/archive/refs/heads/main.tar.gz
echo "== A descarregar o CarinaeOS (testes) para $DEST"
rm -rf "$DEST.novo" && mkdir -p "$DEST.novo"
curl -fsSL "$URL" | tar -xz -C "$DEST.novo" --strip-components=1
rm -rf "$DEST" && mv "$DEST.novo" "$DEST"
cd "$DEST/ambiente"
# os scripts leem o teclado do utilizador (senha do sudo) mesmo quando este ficheiro chega por um "| bash"
./instalar-universal.sh "$@" < /dev/tty
# por cima: os ícones (a estrela da Dock), a Central, Boas-vindas, Supernova, Música, papéis de parede…
sudo bash "$DEST/instalar-camada.sh" "$DEST" < /dev/tty
# a sessão Wayland (em teste), ao lado da X11; se não compilar nesta distribuição, a X11 fica na mesma
bash "$DEST/wayland/instalar-wayland.sh" < /dev/tty || echo "  (a sessão Wayland não ficou instalada; a X11 está pronta)"
echo
echo "Pronto. Termine a sessão e, no ecrã de entrada, escolha \"CarinaeOS (Gravidade)\" (X11) ou \"CarinaeOS Wayland (em teste)\"."
echo "As áreas de trabalho criam-se com Windows+Seta para baixo (e mudam com Windows+Setas)."
