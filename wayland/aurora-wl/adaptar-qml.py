#!/usr/bin/env python3
# CarinaeOS — adapta a CÓPIA do QML da Aurora para a sessão Wayland (aurora-wl).
# Só mexe na pasta que recebe (a cópia em ~/.cache/carinaeos-wl): o QML da sessão de hoje não é tocado.
# Cada troca confere o texto original; se ele mudou, pára e avisa (para não adaptar às cegas).
#   python3 adaptar-qml.py PASTA_DO_QML
import re
import sys

pasta = sys.argv[1]
erros = []


def trocar(ficheiro, antes, depois, regex=False):
    caminho = f"{pasta}/{ficheiro}"
    try:
        s = open(caminho, encoding="utf-8").read()
    except OSError as e:
        erros.append(f"{ficheiro}: não abre ({e})")
        return
    if regex:
        novo, n = re.subn(antes, depois, s, count=1, flags=re.S)
    else:
        n = s.count(antes)
        novo = s.replace(antes, depois)
    if n == 0:
        erros.append(f"{ficheiro}: o texto a adaptar já não está lá (o original mudou)")
        return
    open(caminho, "w", encoding="utf-8").write(novo)
    print(f"  adaptado: {ficheiro}")


# 1) a prévia da Dock só pedia a miniatura ao vivo no X11; a Gravidade-wl também as dá
trocar("dock/Previa.qml", "KWindowSystem.isPlatformX11",
       "(KWindowSystem.isPlatformX11 || KWindowSystem.isPlatformWayland)")

# 2) luz noturna e brilho: no Wayland não há xrandr; a Gravidade-wl muda a gama dos monitores.
#    (o estado não é gravado nos ficheiros da sessão de hoje)
trocar("barra/Central.qml",
       r"function aplicarTela\(\) \{\n.*?xrandr.*?\n    \}\n",
       "function aplicarTela() {\n"
       "        // sessão Wayland: a Gravidade-wl muda a gama dos monitores (sem xrandr)\n"
       "        if (luzNoturna) Sistema.definirTela(1.0, 0.84, 0.66, brilho);\n"
       "        else Sistema.definirTela(1.0, 1.0, 1.0, brilho);\n"
       "    }\n",
       regex=True)

# 3) os comandos para "a Aurora" (recarregar, desligar, Launchpad) vão para a aurora-wl desta sessão,
#    nunca para a Aurora X11 da sessão de hoje
import os
total = 0
for raiz, _, ficheiros in os.walk(pasta):
    for f in ficheiros:
        if not f.endswith((".qml", ".js")):
            continue
        caminho = os.path.join(raiz, f)
        s = open(caminho, encoding="utf-8").read()
        novo, n = re.subn(r"(?<![\w-])(aurora|carinae-shell) --enviar", "aurora-wl --enviar", s)
        if n:
            open(caminho, "w", encoding="utf-8").write(novo)
            total += n
print(f"  comandos para a Aurora apontados à aurora-wl: {total}")

# 4) sair, bloquear, suspender, reiniciar, desligar: o carinaeos-wl-sessao desta sessão (o carinae-sessao e o
#    loginctl lock-session são da sessão de hoje — no teste terminariam ou bloqueariam a sessão verdadeira)
total = 0
for raiz, _, ficheiros in os.walk(pasta):
    for f in ficheiros:
        if not f.endswith((".qml", ".js")):
            continue
        caminho = os.path.join(raiz, f)
        s = open(caminho, encoding="utf-8").read()
        novo, n1 = re.subn(r"(?<![\w-])carinae-sessao ", "carinaeos-wl-sessao ", s)
        novo, n2 = re.subn(r"loginctl lock-session", "carinaeos-wl-sessao bloquear", novo)
        if n1 + n2:
            open(caminho, "w", encoding="utf-8").write(novo)
            total += n1 + n2
print(f"  comandos de sessão apontados ao carinaeos-wl-sessao: {total}")
if total == 0:
    erros.append("não encontrei nenhum 'aurora --enviar' no QML (o original mudou?)")

# 4b) a troca de área: o papel de parede da área seguinte fica guardado em memória (a meia resolução, ~2 MB
#     por área) em vez de ser lido do disco e descodificado a cada troca (os papéis 8K davam uma pausa antes
#     da animação, pior no Wayland, onde a imagem ainda passa de uma placa para a outra)
if "cache: false\n                    smooth: true" in open(f"{pasta}/shell/TrocaArea.qml", encoding="utf-8").read():
  trocar("shell/TrocaArea.qml",
       """                    cache: false
                    smooth: true""",
       """                    cache: true
                    smooth: true""")

# 5) os monitores: a Telas desta sessão (carinae-telas-wl, pela Gravidade-wl) e não a do X11 (xrandr)
total = 0
for raiz, _, ficheiros in os.walk(pasta):
    for f in ficheiros:
        if not f.endswith((".qml", ".js")):
            continue
        caminho = os.path.join(raiz, f)
        s = open(caminho, encoding="utf-8").read()
        novo, n = re.subn(r"(?<![\w-])carinae-telas(?![\w-])", "carinae-telas-wl", s)
        if n:
            open(caminho, "w", encoding="utf-8").write(novo)
            total += n
print(f"  a Telas apontada à carinae-telas-wl: {total}")

if erros:
    print("\n".join("  !! " + e for e in erros))
    sys.exit(1)
