#!/usr/bin/env python3
# CarinaeOS — Teclado no ecrã (acessibilidade): carregar nas teclas com o rato ou com o toque.
# A janela nunca fica com o teclado: as teclas vão para a janela que se estava a usar.
#   X11: pelo xdotool.  Wayland: pela Gravidade-wl ("tecla …" no socket dos comandos dela).
# Abre/fecha com Windows+Ctrl+O, pelo Launchpad ou nas Configurações › Acessibilidade.
# SPDX-License-Identifier: GPL-2.0-or-later
import os
import shutil
import socket
import subprocess
import sys

from PySide6.QtCore import QObject, QUrl, Slot
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine

AQUI = os.path.dirname(os.path.abspath(__file__))
WAYLAND = bool(os.environ.get('WAYLAND_DISPLAY')) and not os.environ.get('DISPLAY')


class Teclas(QObject):
    def __init__(self):
        super().__init__()
        self._sock = None
        if WAYLAND:
            self._sock = os.path.join(os.environ.get('XDG_RUNTIME_DIR', '/tmp'),
                                      'gravidade-wl-%s.sock' % os.environ.get('WAYLAND_DISPLAY', ''))
        elif not shutil.which('xdotool'):
            print('carinaeos-teclado: falta o xdotool (sudo apt install xdotool)', file=sys.stderr)

    @Slot(str)
    def enviar(self, combo):
        """combo: 'a', 'shift+1', 'ctrl+c', 'altgr+2', 'BackSpace'…"""
        if self._sock:
            try:
                s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
                s.settimeout(1.0)
                s.connect(self._sock)
                s.sendall(('tecla %s\n' % combo).encode())
                r = s.recv(256).decode(errors='replace')
                s.close()
                if not r.startswith('ok'):
                    print('carinaeos-teclado:', r.strip(), file=sys.stderr)
            except OSError as e:
                print('carinaeos-teclado: a Gravidade-wl não respondeu (%s)' % e, file=sys.stderr)
        else:
            x = combo.replace('altgr+', 'ISO_Level3_Shift+')
            subprocess.Popen(['xdotool', 'key', x], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def main():
    app = QGuiApplication(sys.argv)
    app.setApplicationName('Teclado no ecrã')
    app.setDesktopFileName('carinaeos-teclado')     # no Wayland é por este nome que a Gravidade-wl o reconhece
    teclas = Teclas()
    motor = QQmlApplicationEngine()
    motor.rootContext().setContextProperty('teclas', teclas)
    motor.load(QUrl.fromLocalFile(os.path.join(AQUI, 'Main.qml')))
    if not motor.rootObjects():
        return 1
    r = app.exec()
    del motor
    return r


if __name__ == '__main__':
    sys.exit(main())
