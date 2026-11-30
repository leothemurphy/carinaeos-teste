#!/usr/bin/python3
# CarinaeOS — põe os QML de um app a seguir o modo claro/escuro (Tema.c / Tema.rgba).
#   reescrever.py [--testar] ficheiro.qml ...      (escreve por cima; guarda <f>.antes-carinae-DATA)
# Também converte as cores com nome ("white", "black") nas linhas de cor, mesmo em ficheiros já convertidos.
# As linhas com "tema:fixo" ficam como estão.
import re, sys, time, shutil
IMPORT = 'import "file:///usr/local/share/carinaeos/comum/tema"'
HEX = re.compile(r'''(?<![\w(])(["'])#([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})\1''')
NOMES = {'white': 'ffffff', 'black': '000000'}
NOMEADA = re.compile(r'''(?<![\w(])(["'])(white|black)\1''')
COR = re.compile(r'[cC]olor|Cor\b|cor\w*\s*[:=]|fillStyle|strokeStyle')

def reescrever(s):
    ja = 'carinaeos/comum/tema' in s
    if not ja and re.search(r'\bTema\b', s):
        return None, 'já usa o nome Tema'
    linhas = s.split('\n')
    ult = -1
    for i, l in enumerate(linhas):
        if re.match(r'\s*import\s', l): ult = i
        elif l.strip() and not l.strip().startswith(('//', '/*', '*', 'pragma')) and ult >= 0: break
    if ult < 0:
        return None, 'sem imports'
    n = 0
    for i, l in enumerate(linhas):
        if re.match(r'\s*import\s', l) or 'tema:fixo' in l: continue
        k1 = k2 = 0
        l2 = l
        if not ja:
            l2, k1 = HEX.subn(lambda m: 'Tema.c("#%s")' % m.group(2), l2)
            l2, k2 = re.subn(r'\bQt\.rgba\(', 'Tema.rgba(', l2)
        k3 = 0
        if COR.search(l2):
            l2, k3 = NOMEADA.subn(lambda m: 'Tema.c("#%s")' % NOMES[m.group(2)], l2)
        n += k1 + k2 + k3
        linhas[i] = l2
    if n == 0:
        return None, 'já estava' if ja else 'sem cores'
    if not ja:
        linhas.insert(ult + 1, IMPORT)
    return '\n'.join(linhas), '%d cores' % n

if __name__ == '__main__':
    testar = '--testar' in sys.argv
    data = time.strftime('%Y%m%d-%H%M%S')
    for f in [a for a in sys.argv[1:] if not a.startswith('--')]:
        try:
            s = open(f, encoding='utf-8').read()
        except OSError as e:
            print('  !!', f, e); continue
        novo, msg = reescrever(s)
        if novo and not testar:
            shutil.copy2(f, f + '.antes-carinae-' + data)
            open(f, 'w', encoding='utf-8').write(novo)
        print('  %s %s (%s)' % ('ok ' if novo else '-- ', f, msg))
