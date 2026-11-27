#!/bin/bash
# CarinaeOS (testes) — instala o ambiente (Gravidade, Aurora e os apps Carinae) na distribuição que já usa:
# Debian, Ubuntu, Fedora, Arch/Manjaro e openSUSE. Num terminal:
#
#   curl -fsSL https://raw.githubusercontent.com/leothemurphy/carinaeos-teste/main/instalar-ambiente.sh | bash
#
# Descarrega a versão mais recente deste repositório para ~/carinaeos-teste, instala o que falta (pede a
# senha), compila e instala em /usr/local. O ambiente que já tem fica onde está: no ecrã de entrada passa a
# haver também a sessão "CarinaeOS (Gravidade)".
set -e
DEST="$HOME/carinaeos-teste"
URL=https://github.com/leothemurphy/carinaeos-teste/archive/refs/heads/main.tar.gz
echo "== A descarregar o CarinaeOS (testes) para $DEST"
rm -rf "$DEST.novo" && mkdir -p "$DEST.novo"
curl -fsSL "$URL" | tar -xz -C "$DEST.novo" --strip-components=1
rm -rf "$DEST" && mv "$DEST.novo" "$DEST"
cd "$DEST/ambiente"
# o script lê o teclado do utilizador (senha do sudo) mesmo quando este ficheiro chega por um "| bash"
exec ./instalar-universal.sh "$@" < /dev/tty
