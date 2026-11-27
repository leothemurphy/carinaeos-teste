#!/usr/bin/env python3
# CarinaeOS — Zonas: desenhar no ecrã os lugares onde as janelas encaixam (como o FancyZones do Windows).
# Grava ~/.config/carinaeos/zonas.conf ("zona = x y largura altura", em frações da área útil do monitor)
# e avisa a Gravidade (kill -HUP). Usar: arrastar uma janela com Shift e largá-la numa zona, ou
# Windows+Alt+1…9 para a pôr na zona com esse número.
import os
import subprocess
import sys

for _c in ('/usr/local/share/carinaeos/comum', '/usr/share/carinaeos/comum'):
    if os.path.isdir(_c):
        sys.path.insert(0, _c)
        break

FICHEIRO = os.path.expanduser('~/.config/carinaeos/zonas.conf')
PADRAO = [[0, 0, 0.25, 1], [0.25, 0, 0.5, 1], [0.75, 0, 0.25, 1]]


def ler():
    r = []
    try:
        for linha in open(FICHEIRO, encoding='utf-8'):
            if '=' not in linha or linha.lstrip().startswith('#'):
                continue
            k, v = linha.split('=', 1)
            if k.strip() != 'zona':
                continue
            try:
                x, y, w, h = [float(p) for p in v.split()[:4]]
            except ValueError:
                continue
            if w > 0.01 and h > 0.01 and x >= 0 and y >= 0 and x + w <= 1.001 and y + h <= 1.001:
                r.append([x, y, w, h])
    except OSError:
        pass
    return r or [list(z) for z in PADRAO]


def gravar(lista):
    """lista: [[x, y, l, a], ...] em frações. Devolve '' ou o erro."""
    linhas = ['# CarinaeOS — zonas para encaixar janelas (escrito pelo editor: carinaeos-zonas).',
              '# zona = x y largura altura   (frações da área útil do monitor, de 0 a 1)']
    n = 0
    for z in lista[:16]:
        try:
            x, y, w, h = [min(1.0, max(0.0, float(v))) for v in z[:4]]
        except (TypeError, ValueError):
            continue
        w = min(w, 1 - x)
        h = min(h, 1 - y)
        if w < 0.02 or h < 0.02:
            continue
        linhas.append('zona = %.4f %.4f %.4f %.4f' % (x, y, w, h))
        n += 1
    if not n:
        return 'Desenhe pelo menos uma zona.'
    try:
        os.makedirs(os.path.dirname(FICHEIRO), exist_ok=True)
        tmp = FICHEIRO + '.tmp'
        with open(tmp, 'w', encoding='utf-8') as f:
            f.write('\n'.join(linhas) + '\n')
        os.replace(tmp, FICHEIRO)
    except OSError as e:
        return 'Não consegui gravar: %s' % e
    # a Gravidade relê a configuração (e as zonas) com SIGHUP
    subprocess.run(['pkill', '-HUP', '-u', str(os.getuid()), '-x', 'gravidade'], capture_output=True)
    return ''


def principal():
    if '--ler' in sys.argv:          # para testar sem ecrã
        print(ler())
        return 0
    from base import iniciar
    from PySide6.QtCore import Property, QObject, Signal, Slot

    class Zonas(QObject):
        mudou = Signal()

        def __init__(self):
            super().__init__()
            self._msg = ''

        @Property('QVariantList', notify=mudou)
        def guardadas(self):
            return ler()

        @Property('QVariantList', constant=True)
        def area(self):
            """A área útil do ecrã principal (sem a barra de cima nem a Dock): é aí que as zonas contam."""
            from PySide6.QtGui import QGuiApplication
            e = QGuiApplication.primaryScreen()
            g = e.availableGeometry() if e else None
            if not g or g.width() < 200 or g.height() < 200:
                g = e.geometry() if e else None
            return [g.x(), g.y(), g.width(), g.height()] if g else [0, 0, 1280, 720]

        @Property(str, notify=mudou)
        def mensagem(self):
            return self._msg

        @Slot('QVariantList', result=bool)
        def gravar(self, lista):
            erro = gravar([list(z) for z in lista])
            self._msg = erro
            self.mudou.emit()
            return erro == ''

    return iniciar('carinaeos-zonas', 'Zonas', 'view-grid',
                   os.path.join(os.path.dirname(os.path.abspath(__file__)), 'Main.qml'), {'zonas': Zonas})


if __name__ == '__main__':
    sys.exit(principal())
