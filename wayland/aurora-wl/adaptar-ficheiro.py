#!/usr/bin/env python3
# CarinaeOS — adapta UM ficheiro de QML/JS da Aurora para a sessão Wayland (as mesmas trocas de texto do
# adaptar-qml.py: aurora-wl, carinaeos-wl-sessao, carinae-telas-wl), para o instalar-tudo poder atualizar
# um ficheiro do /usr/local/share/carinaeos-wl/shell sem recompilar a Aurora-wl.
#   python3 adaptar-ficheiro.py ORIGEM DESTINO
import re
import sys

s = open(sys.argv[1], encoding="utf-8").read()
s = re.sub(r"(?<![\w-])(aurora|carinae-shell) --enviar", "aurora-wl --enviar", s)
s = re.sub(r"(?<![\w-])carinae-sessao ", "carinaeos-wl-sessao ", s)
s = re.sub(r"loginctl lock-session", "carinaeos-wl-sessao bloquear", s)
s = re.sub(r"(?<![\w-])carinae-telas(?![\w-])", "carinae-telas-wl", s)
open(sys.argv[2], "w", encoding="utf-8").write(s)
