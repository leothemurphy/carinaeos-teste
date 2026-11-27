#!/usr/bin/env python3
# CarinaeOS — faz a Telas da sessão Wayland a partir de uma CÓPIA da Telas de hoje (que não é tocada).
# Troca o xrandr pelo carinae-monitores-wl (que fala com a Gravidade-wl) e guarda à parte
# (~/.config/carinaeos/telas-wl.json e ecra-principal-wl).
#   python3 adaptar-telas.py PASTA_COM_A_COPIA    (telas.py e Main.qml)
import re
import sys

pasta = sys.argv[1]
erros = []


def trocar(ficheiro, antes, depois, regex=False):
    caminho = f"{pasta}/{ficheiro}"
    s = open(caminho, encoding="utf-8").read()
    if regex:
        novo, n = re.subn(antes, lambda _m: depois, s, count=1, flags=re.S)
    else:
        n = s.count(antes)
        novo = s.replace(antes, depois)
    if n == 0:
        erros.append(f"{ficheiro}: o texto a adaptar já não está lá (o original mudou): {antes[:60]!r}")
        return
    open(caminho, "w", encoding="utf-8").write(novo)


trocar("telas.py", "(xrandr)\n", "(sessão Wayland: carinae-monitores-wl)\n")
trocar("telas.py", "'carinaeos', 'telas.json')", "'carinaeos', 'telas-wl.json')")
trocar("telas.py", "XRANDR = os.environ.get('CARINAE_XRANDR', 'xrandr')",
       "MONITORES = os.environ.get('CARINAE_MONITORES', 'carinae-monitores-wl')\n"
       "PRINCIPAL = os.path.join(os.path.dirname(CONFIG), 'ecra-principal-wl')   # a Aurora-wl lê este")

# ler(): os monitores vêm da Gravidade-wl, já no formato da Telas
trocar("telas.py", r"def ler\(\):\n.*?\n(?=def tamanho)", '''def _principal():
    try:
        with open(PRINCIPAL, encoding='utf-8') as f:
            return f.read().strip()
    except OSError:
        return ''


def ler():
    """Os monitores, pela Gravidade-wl (carinae-monitores-wl --listar)."""
    try:
        r = subprocess.run([MONITORES, '--listar'], capture_output=True, text=True, timeout=15)
        saidas = json.loads(r.stdout or '[]')
    except Exception:
        return []
    p = _principal()
    for s in saidas:
        s['principal'] = bool(p) and s['ativo'] and s['nome'] == p
    ativas = [s for s in saidas if s['ativo']]
    if ativas and not any(s['principal'] for s in saidas):
        # como a Aurora-wl: sem escolha, o maior monitor
        max(ativas, key=lambda s: tamanho(s)[0] * tamanho(s)[1])['principal'] = True
    return saidas


''', regex=True)

# aplicar: pela Gravidade-wl; a tela principal fica no ficheiro que a Aurora-wl lê
trocar("telas.py", r"def comando\(saidas\):\n.*?\n(?=def chave)", '''def correr_xrandr(saidas):
    """(o nome ficou do X11) Aplica pela Gravidade-wl: carinae-monitores-wl --aplicar."""
    ativas = [s for s in saidas if s['ativo']]
    if not ativas:
        return False, 'Tem de ficar pelo menos uma tela ligada.'
    x0 = min(s['x'] for s in ativas)
    y0 = min(s['y'] for s in ativas)
    if not any(s['principal'] for s in ativas):
        max(ativas, key=lambda s: tamanho(s)[0] * tamanho(s)[1])['principal'] = True
    cmd = [MONITORES, '--aplicar']
    for s in saidas:
        cmd += [s['nome'], '1' if s['ativo'] else '0', s.get('modo') or '0x0', str(s.get('taxa') or '0'),
                str(s['x'] - x0), str(s['y'] - y0), s.get('rotacao', 'normal')]
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=30)
    except Exception as e:
        return False, str(e)
    ok = r.returncode == 0
    if ok:
        principal = next(s['nome'] for s in ativas if s['principal'])
        try:
            os.makedirs(os.path.dirname(PRINCIPAL), exist_ok=True)
            with open(PRINCIPAL, 'w', encoding='utf-8') as f:
                f.write(principal + '\\n')
        except OSError:
            pass
    msg = (r.stdout or r.stderr).strip()
    return ok, msg[6:] if msg.startswith('erro: ') else msg


''', regex=True)
trocar("telas.py", "O xrandr recusou esta configuração.", "A Gravidade-wl recusou esta configuração.")
trocar("telas.py", "(o xrandr demora ~2 s com a NVIDIA)", "(não vale a pena piscar os monitores)")
trocar("Main.qml", "(o xrandr não respondeu)", "(a Gravidade-wl não respondeu)")

s = open(f"{pasta}/telas.py", encoding="utf-8").read()
if re.search(r"\bXRANDR\b|'xrandr'", s):
    erros.append("telas.py: ainda há xrandr na cópia")
if erros:
    print("\n".join("  !! " + e for e in erros))
    sys.exit(1)
print("  ok  Telas adaptada à sessão Wayland")
