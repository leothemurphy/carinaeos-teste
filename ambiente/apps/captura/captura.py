#!/usr/bin/env python3
# CarinaeOS — Captura: tirar fotografias ao ecrã (e riscar, escrever, tapar detalhes) e gravar vídeos do ecrã.
# Funciona nas duas sessões: X11 (a de hoje) e Wayland (a Gravidade-wl, pelo nosso carinae-captura-wl).
#
#   carinae-captura                o ecrã inteiro, e abre o editor
#   carinae-captura regiao         a barra da Captura: região, janela, ecrã inteiro, temporizador ou gravar
#   carinae-captura janela         a janela ativa
#   carinae-captura tempo N        o ecrã inteiro daqui a N segundos
#   carinae-captura gravar         gravar um vídeo do ecrã (escolhe-se a região e o som)
#   carinae-captura parar          pára a gravação que estiver a decorrer
# Com uma gravação a decorrer, carregar outra vez em Print também a pára.
#
# Rapidez: depois do primeiro uso, a Captura fica pronta em segundo plano (sai sozinha ao fim de 3 horas sem
# uso). Os Prints seguintes só lhe mandam um recado por um socket e a barra aparece logo, sem arrancar o
# Python, o Qt e o QML outra vez. Cada fase fica com o tempo no registo da sessão ("captura: [...] ms").
# SPDX-License-Identifier: GPL-2.0-or-later
import json
import os
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import threading
import time

for _c in ('/usr/local/share/carinaeos/comum', '/usr/share/carinaeos/comum'):
    if os.path.isdir(_c):
        sys.path.insert(0, _c)
        break

AQUI = os.path.dirname(os.path.abspath(__file__))
CACHE = os.path.join(os.path.expanduser('~/.cache'), 'carinaeos')
PID_GRAVACAO = os.path.join(CACHE, 'gravacao.pid')
CONFIG = os.path.join(os.path.expanduser('~/.config'), 'carinaeos', 'captura.json')


def wayland():
    return bool(os.environ.get('WAYLAND_DISPLAY')) and shutil.which('carinae-captura-wl') is not None


def pasta_utilizador(tipo, padrao):
    try:
        r = subprocess.run(['xdg-user-dir', tipo], capture_output=True, text=True, timeout=3)
        p = r.stdout.strip()
        if p and p != os.path.expanduser('~'):
            return p
    except Exception:
        pass
    return os.path.expanduser(padrao)


def pasta_capturas():
    p = os.path.join(pasta_utilizador('PICTURES', '~/Imagens'), 'Capturas de tela')
    os.makedirs(p, exist_ok=True)
    return p


def pasta_gravacoes():
    # tudo no mesmo sítio: Imagens › Capturas de tela (as fotografias que se guardam e os vídeos)
    return pasta_capturas()


def ler_config():
    try:
        with open(CONFIG, encoding='utf-8') as f:
            return json.load(f)
    except Exception:
        return {}


def gravar_config(c):
    try:
        os.makedirs(os.path.dirname(CONFIG), exist_ok=True)
        with open(CONFIG + '.tmp', 'w', encoding='utf-8') as f:
            json.dump(c, f, ensure_ascii=False, indent=1)
        os.replace(CONFIG + '.tmp', CONFIG)
    except Exception:
        pass


def avisar(titulo, texto):
    try:
        subprocess.Popen(['notify-send', '-a', 'Captura', '-i', 'camera-photo', titulo, texto],
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    except Exception:
        pass


def som_disparo():
    for f in ('/usr/share/sounds/freedesktop/stereo/camera-shutter.oga',):
        if os.path.exists(f) and shutil.which('paplay'):
            subprocess.Popen(['paplay', f], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                             start_new_session=True)


def caminho_socket():
    """um socket por sessão (a de hoje e a de teste do Wayland partilham a pasta, mas não o ecrã)"""
    base = os.environ.get('XDG_RUNTIME_DIR') or '/tmp'
    if wayland():
        sessao = 'wl-' + os.environ.get('WAYLAND_DISPLAY', '')
    else:
        sessao = 'x' + os.environ.get('DISPLAY', '')
    sessao = ''.join(c if c.isalnum() or c in '-_' else '_' for c in sessao)
    return os.path.join(base, 'carinae-captura-%s-%d.sock' % (sessao, os.getuid()))


def enviar_ao_residente(args):
    """a Captura já está pronta em segundo plano? manda-lhe o pedido (True) — senão False"""
    try:
        s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        s.settimeout(2)
        s.connect(caminho_socket())
        s.sendall((json.dumps(args) + '\n').encode())
        ok = s.recv(8).startswith(b'ok')
        s.close()
        return ok
    except Exception:
        return False


def gravacao_a_decorrer():
    try:
        pid = int(open(PID_GRAVACAO).read().strip())
        os.kill(pid, 0)
        return pid
    except Exception:
        return 0


def principal():
    t_inicio = time.monotonic()
    args = sys.argv[1:] or ['tela']
    if args[0] in ('-h', '--help', 'ajuda'):
        print(open(__file__, encoding='utf-8').read().split('\nimport')[0])
        return 0
    # a Captura já está pronta em segundo plano: é só mandar-lhe o pedido (instantâneo)
    if enviar_ao_residente(args):
        return 0
    # (uma gravação de uma versão antiga, sem o socket: pára-a)
    pid = gravacao_a_decorrer()
    if pid:
        os.kill(pid, signal.SIGUSR1)
        return 0
    if args[0] == 'parar':
        return 0

    from PySide6.QtCore import (Property, QObject, QPoint, QPointF, QRect, QRectF, QSize, Qt, QTimer,
                                QUrl, Signal, Slot)
    from PySide6.QtGui import (QBrush, QColor, QFont, QGuiApplication, QIcon, QImage, QPainter,
                               QPainterPath, QPen, QPolygonF)
    from PySide6.QtQml import QQmlComponent, QQmlEngine
    from PySide6.QtQuick import QQuickImageProvider
    from PySide6.QtQuickControls2 import QQuickStyle
    import shiboken6

    relogio = {'t0': t_inicio}

    def tempo(fase):
        sys.stderr.write('captura: [%s] %d ms\n' % (fase, (time.monotonic() - relogio['t0']) * 1000))
        sys.stderr.flush()
    tempo('Python e Qt carregados')

    QQuickStyle.setStyle('Basic')
    app = QGuiApplication(sys.argv)
    app.setApplicationName('carinaeos-captura')
    app.setApplicationDisplayName('Captura')
    app.setDesktopFileName('carinaeos-captura')
    app.setWindowIcon(QIcon.fromTheme('camera-photo'))
    app.setQuitOnLastWindowClosed(False)
    # deixa o Python tratar os sinais (SIGUSR1 = parar a gravação) com o Qt a correr
    pulso = QTimer()
    pulso.timeout.connect(lambda: None)
    pulso.start(250)

    # ---- tirar a fotografia ao ecrã ------------------------------------------------------------
    def capturar():
        """(imagem do ecrã todo, origem x, origem y, caixa da janela ativa ou None)"""
        if wayland():
            fd, tmp = tempfile.mkstemp(suffix='.png', prefix='carinae-captura-')
            os.close(fd)
            try:
                r = subprocess.run(['carinae-captura-wl', '--png', tmp], capture_output=True, text=True, timeout=15)
                img = QImage(tmp)
            finally:
                try:
                    os.unlink(tmp)
                except OSError:
                    pass
            ox = oy = 0
            janela = None
            for linha in (r.stdout or '').splitlines():
                p = linha.split()
                if len(p) == 5 and p[0] == 'ecra':
                    ox, oy = int(p[1]), int(p[2])
                elif len(p) == 5 and p[0] == 'janela':
                    janela = [int(v) for v in p[1:]]
            if img.isNull():
                sys.stderr.write('captura: o carinae-captura-wl falhou: %s\n' % (r.stderr or '').strip())
            return img, ox, oy, janela
        # X11: cada ecrã, juntos numa imagem do tamanho do ecrã virtual
        ecras = app.screens()
        caixa = QRect()
        for e in ecras:
            caixa = caixa.united(e.geometry())
        img = QImage(caixa.size(), QImage.Format.Format_ARGB32_Premultiplied)
        img.fill(QColor('black'))
        p = QPainter(img)
        for e in ecras:
            g = e.geometry()
            pm = e.grabWindow(0)
            p.drawPixmap(QRect(g.topLeft() - caixa.topLeft(), g.size()), pm)
        p.end()
        janela = None
        if shutil.which('xdotool'):
            try:
                r = subprocess.run(['xdotool', 'getactivewindow', 'getwindowgeometry', '--shell'],
                                   capture_output=True, text=True, timeout=3)
                v = dict(l.split('=', 1) for l in r.stdout.split() if '=' in l)
                janela = [int(v['X']), int(v['Y']), int(v['WIDTH']), int(v['HEIGHT'])]
            except Exception:
                janela = None
        return img, caixa.x(), caixa.y(), janela

    # ---- as imagens para o QML ------------------------------------------------------------------
    class Imagens(QQuickImageProvider):
        def __init__(self):
            super().__init__(QQuickImageProvider.ImageType.Image)
            self.base = QImage()
            self.pixel = QImage()

        def definir(self, img):
            self.base = img
            self.pixel = None           # a versão pixelada só se faz quando for precisa

        def pixelada(self):
            """a versão pixelada (para "ocultar" detalhes): reduzir muito e voltar a aumentar sem suavizar"""
            if self.pixel is None:
                img = self.base
                if img.isNull():
                    self.pixel = QImage()
                else:
                    passo = max(8, min(img.width(), img.height()) // 90)
                    pequena = img.scaled(max(1, img.width() // passo), max(1, img.height() // passo),
                                         Qt.AspectRatioMode.IgnoreAspectRatio, Qt.TransformationMode.SmoothTransformation)
                    self.pixel = pequena.scaled(img.width(), img.height(), Qt.AspectRatioMode.IgnoreAspectRatio,
                                                Qt.TransformationMode.FastTransformation)
            return self.pixel

        def requestImage(self, ident, tamanho, pedido):
            return self.pixelada() if ident.startswith('pixel') else self.base

    imagens = Imagens()

    # ---- desenhar as anotações na imagem (o mesmo que o editor mostra) --------------------------
    def desenhar(img, formas):
        out = img.convertToFormat(QImage.Format.Format_ARGB32_Premultiplied)
        p = QPainter(out)
        p.setRenderHint(QPainter.RenderHint.Antialiasing)
        # primeiro o que se ocultou (pixelar), depois o resto pela ordem
        for f in formas:
            if f.get('t') == 'ocultar':
                r = QRectF(f['x'], f['y'], f['w'], f['h']).normalized().toRect()
                p.drawImage(r, imagens.pixelada(), r)
        for f in formas:
            t = f.get('t')
            cor = QColor(f.get('cor', '#ff3b30'))
            esp = float(f.get('esp', 4))
            if t in ('lapis', 'marcador'):
                pts = f.get('pts', [])
                if len(pts) < 2:
                    continue
                c = QColor(cor)
                largura = esp
                if t == 'marcador':
                    c.setAlphaF(0.38)
                    largura = esp * 4
                p.setPen(QPen(c, largura, Qt.PenStyle.SolidLine, Qt.PenCapStyle.RoundCap, Qt.PenJoinStyle.RoundJoin))
                p.setBrush(Qt.BrushStyle.NoBrush)
                caminho = QPainterPath(QPointF(pts[0], pts[1]))
                for i in range(2, len(pts) - 1, 2):
                    caminho.lineTo(pts[i], pts[i + 1])
                if len(pts) == 2:
                    caminho.lineTo(pts[0] + 0.1, pts[1])
                p.drawPath(caminho)
            elif t == 'seta':
                x1, y1, x2, y2 = f['x1'], f['y1'], f['x2'], f['y2']
                p.setPen(QPen(cor, esp, Qt.PenStyle.SolidLine, Qt.PenCapStyle.RoundCap, Qt.PenJoinStyle.RoundJoin))
                import math
                a = math.atan2(y2 - y1, x2 - x1)
                ponta = max(12.0, esp * 4)
                base_x, base_y = x2 - ponta * 0.8 * math.cos(a), y2 - ponta * 0.8 * math.sin(a)
                p.drawLine(QPointF(x1, y1), QPointF(base_x, base_y))
                p.setBrush(QBrush(cor))
                p.setPen(Qt.PenStyle.NoPen)
                tri = QPolygonF([QPointF(x2, y2),
                                 QPointF(x2 - ponta * math.cos(a - 0.45), y2 - ponta * math.sin(a - 0.45)),
                                 QPointF(x2 - ponta * math.cos(a + 0.45), y2 - ponta * math.sin(a + 0.45))])
                p.drawPolygon(tri)
            elif t in ('retangulo', 'elipse'):
                r = QRectF(f['x'], f['y'], f['w'], f['h']).normalized()
                p.setPen(QPen(cor, esp, Qt.PenStyle.SolidLine, Qt.PenCapStyle.RoundCap, Qt.PenJoinStyle.RoundJoin))
                p.setBrush(Qt.BrushStyle.NoBrush)
                if t == 'retangulo':
                    p.drawRoundedRect(r, 3, 3)
                else:
                    p.drawEllipse(r)
            elif t == 'tarja':
                r = QRectF(f['x'], f['y'], f['w'], f['h']).normalized()
                p.setPen(Qt.PenStyle.NoPen)
                p.setBrush(QBrush(cor))
                p.drawRect(r)
            elif t == 'texto':
                fonte = QFont('Inter')
                fonte.setPixelSize(int(f.get('tam', 22)))
                fonte.setWeight(QFont.Weight.DemiBold)
                p.setFont(fonte)
                p.setPen(QPen(cor))
                y = f['y']
                for linha in str(f.get('texto', '')).split('\n'):
                    y += int(f.get('tam', 22))
                    p.drawText(QPointF(f['x'], y - int(f.get('tam', 22)) * 0.2), linha)
        p.end()
        return out

    # ---- copiar para a área de transferência (que fique depois de a Captura fechar) --------------
    def copiar_em_fundo(img):
        """copia sem atrasar o editor: o PNG e o xclip/wl-copy correm noutro fio"""
        tem = shutil.which('wl-copy') if wayland() else shutil.which('xclip')
        if not tem:
            QGuiApplication.clipboard().setImage(img)
            return
        copia = img.copy()
        threading.Thread(target=lambda: copiar_imagem(copia), daemon=True).start()

    def copiar_imagem(img, caminho=None):
        if caminho is None:
            fd, caminho = tempfile.mkstemp(suffix='.png', prefix='carinae-copia-')
            os.close(fd)
            img.save(caminho, 'PNG')
        prog = None
        if wayland() and shutil.which('wl-copy'):
            prog = ['wl-copy', '--type', 'image/png']
        elif not wayland() and shutil.which('xclip'):
            prog = ['xclip', '-selection', 'clipboard', '-t', 'image/png', '-i', caminho]
        if prog:
            try:
                if prog[0] == 'wl-copy':
                    with open(caminho, 'rb') as f:
                        subprocess.Popen(prog, stdin=f, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                         start_new_session=True)
                else:
                    subprocess.Popen(prog, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                     start_new_session=True)
                return
            except Exception:
                pass
        QGuiApplication.clipboard().setImage(img)

    # ---- a gravação de vídeo ------------------------------------------------------------------------
    class Gravador(QObject):
        mudou = Signal()
        _fim = Signal(int, str)          # do fio que espera pelo ffmpeg para o fio principal
        _pronto = Signal()

        def __init__(self):
            super().__init__()
            self._fim.connect(self._acabou)
            self._pronto.connect(self.mudou.emit)
            self._proc = None
            self._fonte = None
            self._inicio = 0.0
            self._ficheiro = ''
            self._erro = ''
            self._relogio = QTimer(self)
            self._relogio.timeout.connect(self.mudou.emit)

        gravando = Property(bool, lambda s: s._proc is not None, notify=mudou)
        segundos = Property(int, lambda s: int(time.time() - s._inicio) if s._proc else 0, notify=mudou)
        erro = Property(str, lambda s: s._erro, notify=mudou)
        temFfmpeg = Property(bool, lambda s: shutil.which('ffmpeg') is not None, notify=mudou)

        def _audio(self, som):
            """argumentos de entrada do ffmpeg para o som pedido (PipeWire/PulseAudio)"""
            if som == 'nenhum' or not shutil.which('pactl'):
                return [], 0
            entradas = []
            if som in ('computador', 'ambos'):
                try:
                    pia = subprocess.run(['pactl', 'get-default-sink'], capture_output=True, text=True,
                                         timeout=3).stdout.strip()
                    if pia:
                        entradas += ['-f', 'pulse', '-i', pia + '.monitor']
                except Exception:
                    pass
            if som in ('microfone', 'ambos'):
                entradas += ['-f', 'pulse', '-i', 'default']
            return entradas, entradas.count('-i')

        @Slot(int, int, int, int, str)
        def iniciar(self, x, y, w, h, som):
            if self._proc:
                return
            if not shutil.which('ffmpeg'):
                self._erro = 'Para gravar é preciso o ffmpeg.'
                self.mudou.emit()
                return
            w -= w % 2
            h -= h % 2
            if w < 16 or h < 16:
                self._erro = 'A região é pequena demais.'
                self.mudou.emit()
                return
            self._ficheiro = os.path.join(pasta_gravacoes(), time.strftime('Gravacao_%Y-%m-%d_%H-%M-%S.mp4'))
            audio, n_audio = self._audio(som)
            fps = '30'
            if wayland():
                # os quadros chegam ao ritmo a que a Gravidade-wl os dá: o relógio decide o tempo de cada um
                video = ['-f', 'rawvideo', '-pix_fmt', 'bgra', '-s', '%dx%d' % (w, h),
                         '-use_wallclock_as_timestamps', '1', '-i', 'pipe:0']
            else:
                video = ['-f', 'x11grab', '-framerate', fps, '-video_size', '%dx%d' % (w, h),
                         '-i', '%s+%d,%d' % (os.environ.get('DISPLAY', ':0'), x, y)]
            saida = ['-map', '0:v']
            if n_audio == 1:
                saida += ['-map', '1:a', '-c:a', 'aac', '-b:a', '160k']
            elif n_audio == 2:
                saida += ['-filter_complex', '[1:a][2:a]amix=inputs=2:duration=longest[a]', '-map', '[a]',
                          '-c:a', 'aac', '-b:a', '160k']
            saida += ['-r', fps, '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '23', '-pix_fmt', 'yuv420p',
                      '-movflags', '+faststart', self._ficheiro]
            cmd = ['ffmpeg', '-hide_banner', '-loglevel', 'error', '-y'] + video + audio + saida
            try:
                if wayland():
                    self._fonte = subprocess.Popen(['carinae-captura-wl', '--video', fps, str(x), str(y), str(w), str(h)],
                                                   stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
                    self._proc = subprocess.Popen(cmd, stdin=self._fonte.stdout, stderr=subprocess.PIPE)
                    self._fonte.stdout.close()
                else:
                    self._proc = subprocess.Popen(cmd, stdin=subprocess.PIPE, stderr=subprocess.PIPE)
            except Exception as e:
                self._erro = 'Não consegui começar a gravar: %s' % e
                self._proc = None
                self.mudou.emit()
                return
            self._erro = ''
            self._inicio = time.time()
            os.makedirs(CACHE, exist_ok=True)
            with open(PID_GRAVACAO, 'w') as f:
                f.write(str(os.getpid()))
            self._relogio.start(500)
            threading.Thread(target=self._esperar, daemon=True).start()
            self.mudou.emit()

        def _esperar(self):
            proc = self._proc
            err = proc.stderr.read() or b''
            proc.wait()
            self._fim.emit(proc.returncode, err.decode(errors='replace'))

        def _acabou(self, codigo, err):
            self._relogio.stop()
            self._proc = None
            self._fonte = None
            try:
                os.unlink(PID_GRAVACAO)
            except OSError:
                pass
            ok = os.path.exists(self._ficheiro) and os.path.getsize(self._ficheiro) > 1024
            if ok:
                avisar('Gravação guardada', self._ficheiro)
            else:
                self._erro = 'A gravação falhou.' + ((' ' + err.strip().splitlines()[-1]) if err.strip() else '')
                avisar('A gravação falhou', self._erro)
            self.mudou.emit()
            QTimer.singleShot(300, fim_trabalho)

        @Slot()
        def parar(self):
            if not self._proc:
                fim_trabalho()
                return
            proc = self._proc
            try:
                if self._fonte:
                    # Wayland: pára quem manda as imagens e diz ao ffmpeg para acabar (com o som a entrar,
                    # o fim das imagens não chega para ele parar); o SIGINT faz o ffmpeg fechar bem o ficheiro
                    self._fonte.terminate()
                    proc.send_signal(signal.SIGINT)
                else:
                    proc.stdin.write(b'q')
                    proc.stdin.flush()
            except Exception:
                try:
                    proc.send_signal(signal.SIGINT)
                except Exception:
                    pass

            def insistir():
                # se ao fim de 5 s ainda não acabou: outra vez, e depois à força
                if self._proc is proc and proc.poll() is None:
                    proc.send_signal(signal.SIGINT)
                    QTimer.singleShot(4000, lambda: proc.poll() is None and proc.kill())
            QTimer.singleShot(5000, insistir)

        @Slot()
        def instalarFfmpeg(self):
            self._erro = 'A instalar o ffmpeg…'
            self.mudou.emit()

            def t():
                subprocess.run(['pkexec', 'apt-get', 'install', '-y', 'ffmpeg'], capture_output=True)
                self._erro = '' if shutil.which('ffmpeg') else 'O ffmpeg não foi instalado.'
                self._pronto.emit()
            threading.Thread(target=t, daemon=True).start()

    # ---- o que o QML usa ----------------------------------------------------------------------------
    class Captura(QObject):
        mudou = Signal()
        aviso = Signal(str)
        _escolheu = Signal(str, str)

        def __init__(self):
            super().__init__()
            self._escolheu.connect(self._guardar_em)
            self._img = QImage()
            self._ox = self._oy = 0
            self._janela = None
            self._versao = 0
            self._guardado = ''
            self._cfg = ler_config()

        def definir(self, img, ox, oy, janela):
            self._img, self._ox, self._oy, self._janela = img, ox, oy, janela
            imagens.definir(img)
            self._versao += 1
            self.mudou.emit()

        largura = Property(int, lambda s: s._img.width(), notify=mudou)
        altura = Property(int, lambda s: s._img.height(), notify=mudou)
        origemX = Property(int, lambda s: s._ox, notify=mudou)
        origemY = Property(int, lambda s: s._oy, notify=mudou)
        versao = Property(int, lambda s: s._versao, notify=mudou)
        guardado = Property(str, lambda s: s._guardado, notify=mudou)
        wayland = Property(bool, lambda s: wayland(), constant=True)
        cores = Property('QVariantList', lambda s: s._cfg.get('cores', []), notify=mudou)
        cor = Property(str, lambda s: s._cfg.get('cor', '#ff3b30'), notify=mudou)
        espessura = Property(int, lambda s: int(s._cfg.get('espessura', 4)), notify=mudou)
        som = Property(str, lambda s: s._cfg.get('som', 'computador'), notify=mudou)

        @Slot(str, int)
        def lembrar(self, cor, esp):
            self._cfg['cor'] = cor
            self._cfg['espessura'] = esp
            gravar_config(self._cfg)

        @Slot(str)
        def lembrarSom(self, som):
            self._cfg['som'] = som
            gravar_config(self._cfg)

        @Slot(result='QVariantList')
        def janelaAtiva(self):
            return list(self._janela) if self._janela else []

        @Slot(int, int, int, int)
        def recortar(self, x, y, w, h):
            """fica só com este retângulo (coordenadas da imagem)"""
            r = QRect(x, y, w, h).normalized().intersected(QRect(0, 0, self._img.width(), self._img.height()))
            if r.width() < 2 or r.height() < 2:
                return
            self.definir(self._img.copy(r), self._ox + r.x(), self._oy + r.y(), None)

        @Slot(str, result=str)
        def guardar(self, formas_json):
            img = desenhar(self._img, json.loads(formas_json or '[]'))
            caminho = os.path.join(pasta_capturas(), time.strftime('Captura_%Y-%m-%d_%H-%M-%S.png'))
            if not img.save(caminho, 'PNG'):
                self.aviso.emit('Não consegui guardar em %s' % caminho)
                return ''
            self._guardado = caminho
            self.mudou.emit()
            self.aviso.emit('Guardada em Imagens › Capturas de tela ✓')
            return caminho

        @Slot(str)
        def guardarComo(self, formas_json):
            """pergunta onde (a janela de escolher do CarinaeOS) e guarda lá"""
            sugerido = os.path.join(pasta_capturas(), time.strftime('Captura_%Y-%m-%d_%H-%M-%S.png'))

            def t():
                try:
                    r = subprocess.run(['carinae-escolher', 'salvar', 'Guardar a captura como', sugerido],
                                       capture_output=True, text=True)
                    caminho = r.stdout.strip().splitlines()[-1] if r.returncode == 0 and r.stdout.strip() else ''
                except Exception:
                    caminho = ''
                if caminho:
                    self._escolheu.emit(formas_json, caminho)
            threading.Thread(target=t, daemon=True).start()

        def _guardar_em(self, formas_json, caminho):
            if not caminho:
                return False
            if not os.path.splitext(caminho)[1]:
                caminho += '.png'
            img = desenhar(self._img, json.loads(formas_json or '[]'))
            fmt = 'JPG' if caminho.lower().endswith(('.jpg', '.jpeg')) else 'PNG'
            if fmt == 'JPG':
                img = img.convertToFormat(QImage.Format.Format_RGB32)
            ok = img.save(caminho, fmt, 92 if fmt == 'JPG' else -1)
            if ok:
                self._guardado = caminho
                self.mudou.emit()
                self.aviso.emit('Guardada ✓')
            else:
                self.aviso.emit('Não consegui guardar em %s' % caminho)
            return ok

        @Slot(str)
        def copiar(self, formas_json):
            copiar_imagem(desenhar(self._img, json.loads(formas_json or '[]')))
            self.aviso.emit('Copiada — cole com Ctrl+V ✓')

        @Slot(result=str)
        def pastaCapturas(self):
            return QUrl.fromLocalFile(pasta_capturas()).toString()

        @Slot()
        def abrirPasta(self):
            subprocess.Popen(['xdg-open', pasta_capturas()], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                             start_new_session=True)

        @Slot(str, int)
        def nova(self, modo, atraso):
            """uma captura nova (primeiro saem estas janelas, para não aparecerem na fotografia)"""
            fechar_janelas()
            QTimer.singleShot(350, lambda: tratar([modo, str(atraso)] if modo == 'tempo' else [modo]))

        @Slot()
        def sair(self):
            fim_trabalho()

    captura = Captura()
    gravador = Gravador()

    motor = QQmlEngine()
    motor.addImageProvider('captura', imagens)
    motor.rootContext().setContextProperty('captura', captura)
    motor.rootContext().setContextProperty('gravador', gravador)
    componentes = {}
    janelas = []

    def ao_sinal(*_):
        QTimer.singleShot(0, gravador.parar)
    signal.signal(signal.SIGUSR1, ao_sinal)

    # sem uso durante 3 horas: sai (para não ocupar memória à toa)
    saida = QTimer()
    saida.setSingleShot(True)
    saida.setInterval(3 * 3600 * 1000)
    saida.timeout.connect(app.quit)

    def abrir(qml, props=None):
        """cria uma janela do QML (o QML fica compilado de uma vez para as seguintes)"""
        c = componentes.get(qml)
        if c is None:
            c = QQmlComponent(motor, QUrl.fromLocalFile(os.path.join(AQUI, qml)))
            componentes[qml] = c
        if c.isError():
            sys.stderr.write('captura: %s: %s\n' % (qml, '; '.join(e.toString() for e in c.errors())))
            return None
        o = c.createWithInitialProperties(props or {})
        if o is None:
            sys.stderr.write('captura: %s: %s\n' % (qml, '; '.join(e.toString() for e in c.errors())))
            return None
        janelas.append(o)
        tempo('janela ' + qml)
        return o

    def fechar_janelas():
        while janelas:
            w = janelas.pop()
            try:
                w.close()
                w.deleteLater()
            except Exception:
                pass

    def fim_trabalho():
        """acabou (editor fechado, cancelado, gravação guardada): fica pronta em segundo plano"""
        if gravador.gravando:
            return
        fechar_janelas()
        imagens.definir(QImage())          # larga a imagem (memória)
        captura._img = QImage()
        captura._guardado = ''
        saida.start()

    def cobrir_ecra(janela_qml):
        """a janela da escolha tapa o ecrã (no X11 todos os monitores; no Wayland o principal, em ecrã inteiro)"""
        if wayland():
            janela_qml.showFullScreen()
            return
        caixa = QRect(captura.origemX, captura.origemY, captura.largura, captura.altura)
        janela_qml.setFlags(Qt.WindowType.FramelessWindowHint | Qt.WindowType.WindowStaysOnTopHint
                            | Qt.WindowType.X11BypassWindowManagerHint)
        janela_qml.setGeometry(caixa)
        janela_qml.show()
        QTimer.singleShot(50, janela_qml.requestActivate)
        QTimer.singleShot(300, janela_qml.requestActivate)

    def abrir_editor():
        som_disparo()
        abrir('Editor.qml')
        # a fotografia (sem anotações) vai para a área de transferência, depois de o editor aparecer
        QTimer.singleShot(250, lambda: copiar_em_fundo(captura._img) if not captura._img.isNull() else None)

    def executar(modo):
        relogio['t0'] = time.monotonic()
        img, ox, oy, janela = capturar()
        tempo('fotografia do ecrã')
        if img.isNull():
            avisar('Captura', 'Não consegui tirar a fotografia ao ecrã.')
            fim_trabalho()
            return
        captura.definir(img, ox, oy, janela)
        if modo == 'janela':
            j = captura.janelaAtiva()
            if j:
                captura.recortar(j[0] - ox, j[1] - oy, j[2], j[3])
            abrir_editor()
        elif modo in ('regiao', 'gravar'):
            # a barra da Captura: região, janela, ecrã inteiro, temporizador ou gravar um vídeo
            sel = abrir('Selecao.qml', {'modo': 'gravar' if modo == 'gravar' else 'regiao'})
            if sel is None:
                fim_trabalho()
                return

            def fotografar(x, y, w, h):
                fechar_janelas()
                captura.recortar(x, y, w, h)
                abrir_editor()

            def gravar(x, y, w, h, som):
                fechar_janelas()
                captura.lembrarSom(som)
                abrir('Gravando.qml', {'regiao': [x + captura.origemX, y + captura.origemY, w, h]})
                gravador.iniciar(x + captura.origemX, y + captura.origemY, w, h, som)

            def temporizar(n):
                fechar_janelas()
                QTimer.singleShot(200, lambda: tratar(['tempo', str(n)]))
            sel.fotografar.connect(fotografar)
            sel.gravar.connect(gravar)
            sel.temporizar.connect(temporizar)
            sel.cancelado.connect(fim_trabalho)
            cobrir_ecra(sel)
        else:
            abrir_editor()

    def tratar(args):
        """um pedido (o primeiro, ou um que chegou pelo socket)"""
        saida.stop()
        modo = args[0] if args else 'tela'
        # com uma gravação a decorrer, qualquer pedido (Print outra vez) pára-a
        if gravador.gravando:
            gravador.parar()
            return
        if modo == 'parar':
            return
        atraso = 0
        if modo == 'tempo':
            try:
                atraso = max(0, min(60, int(args[1])))
            except Exception:
                atraso = 3
            modo = 'tela'
        # se ainda há janelas da Captura abertas (o editor), saem antes da fotografia
        espera = 350 if janelas else 0
        fechar_janelas()
        QTimer.singleShot(espera + atraso * 1000, lambda: executar(modo))

    # ---- o socket: os Prints seguintes chegam aqui ---------------------------------------------------
    class Correio(QObject):
        chegou = Signal(object)
    correio = Correio()
    correio.chegou.connect(tratar)

    def ouvir():
        caminho = caminho_socket()
        try:
            os.unlink(caminho)
        except OSError:
            pass
        srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        try:
            srv.bind(caminho)
            os.chmod(caminho, 0o600)
            srv.listen(4)
        except OSError as e:
            sys.stderr.write('captura: sem socket (%s): cada Print arranca do zero\n' % e)
            return
        while True:
            try:
                c, _ = srv.accept()
                c.settimeout(2)
                dados = b''
                while not dados.endswith(b'\n') and len(dados) < 4096:
                    p = c.recv(4096)
                    if not p:
                        break
                    dados += p
                pedido = json.loads(dados.decode() or '[]')
                if isinstance(pedido, list) and all(isinstance(a, str) for a in pedido):
                    c.sendall(b'ok\n')
                    correio.chegou.emit(pedido)
                c.close()
            except Exception:
                continue
    threading.Thread(target=ouvir, daemon=True).start()

    tratar(args)
    codigo = app.exec()
    # sair arrumado: as janelas e o motor do QML antes dos objetos do Python (sem erros "null" no registo)
    fechar_janelas()
    try:
        os.unlink(caminho_socket())
    except OSError:
        pass
    shiboken6.delete(motor)
    return codigo


if __name__ == '__main__':
    sys.exit(principal())
