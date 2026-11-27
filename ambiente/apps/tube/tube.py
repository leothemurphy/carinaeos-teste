#!/usr/bin/env python3
# CarinaeOS — Carinae Tube: YouTube e YouTube Music sem anúncios (como o TizenTube), com SponsorBlock.
#   carinaeos-tube            abre o YouTube
#   carinaeos-tube --musica   abre o YouTube Music
#   carinaeos-tube --tv       abre o modo TV (o mesmo ecrã das televisões; ótimo em ecrã inteiro)
# Uma janela só: se já estiver aberta, a segunda chamada só muda de separador.
import hashlib
import json
import os
import sys
import threading
import time
import urllib.parse
import urllib.request

AQUI = os.path.dirname(os.path.abspath(__file__))
DADOS = os.path.join(os.path.expanduser('~'), '.local', 'share', 'carinaeos', 'tube')
AJUSTES = os.path.join(os.path.expanduser('~'), '.config', 'carinaeos', 'tube.json')
SB = 'https://sponsor.ajay.app/api/skipSegments/'
CATEGORIAS = ['sponsor', 'selfpromo', 'interaction', 'music_offtopic']
ENDERECOS = {'youtube': 'https://www.youtube.com/', 'musica': 'https://music.youtube.com/',
             'tv': 'https://www.youtube.com/tv'}
# o Google recusa entrar em "aplicações" com Chromium embutido; como Firefox deixa (é o que o qutebrowser faz)
UA_FIREFOX = 'Mozilla/5.0 (X11; Linux x86_64; rv:140.0) Gecko/20100101 Firefox/140.0'
QUIRK_GOOGLE = r'''
(() => {
    if (location.hostname !== "accounts.google.com") return;
    const ua = %s;
    const def = (o, k, v) => { try { Object.defineProperty(o, k, { get: () => v, configurable: true }); } catch (e) {} };
    def(Navigator.prototype, "userAgent", ua);
    def(Navigator.prototype, "appVersion", "5.0 (X11)");
    def(Navigator.prototype, "vendor", "");
    def(Navigator.prototype, "platform", "Linux x86_64");
    def(Navigator.prototype, "userAgentData", undefined);
    def(Navigator.prototype, "webdriver", false);
    try { delete window.chrome; } catch (e) {}
})();
''' % json.dumps(UA_FIREFOX)
UA_TV = ('Mozilla/5.0 (SMART-TV; LINUX; Tizen 6.5) AppleWebKit/537.36 (KHTML, like Gecko) '
         '85.0.4183.93/6.5 TV Safari/537.36')

# o Chromium do Qt não deve pôr o seu próprio leitor nas teclas multimédia (fazemos nós, para a Dock)
os.environ['QTWEBENGINE_CHROMIUM_FLAGS'] = (os.environ.get('QTWEBENGINE_CHROMIUM_FLAGS', '') +
    ' --disable-features=HardwareMediaKeyHandling,MediaSessionService --autoplay-policy=no-user-gesture-required').strip()


def ler_ajustes():
    a = dict(categorias=CATEGORIAS, ultimo='youtube', anuncios=0, patrocinios=0, segundos=0)
    try:
        with open(AJUSTES) as f:
            a.update(json.load(f))
    except (OSError, ValueError):
        pass
    return a


def gravar_ajustes(a):
    try:
        os.makedirs(os.path.dirname(AJUSTES), exist_ok=True)
        with open(AJUSTES + '.tmp', 'w') as f:
            json.dump(a, f, indent=1)
        os.replace(AJUSTES + '.tmp', AJUSTES)
    except OSError:
        pass


def segmentos_sponsorblock(video_id, categorias):
    """Pede ao SponsorBlock só pelos 4 primeiros caracteres do hash (o servidor não fica a saber o vídeo)."""
    prefixo = hashlib.sha256(video_id.encode()).hexdigest()[:4]
    url = SB + prefixo + '?' + urllib.parse.urlencode({'categories': json.dumps(categorias), 'actionType': 'skip'})
    try:
        pedido = urllib.request.Request(url, headers={'User-Agent': 'CarinaeOS-Tube/1.0'})
        with urllib.request.urlopen(pedido, timeout=8) as r:
            dados = json.loads(r.read().decode())
    except Exception:
        return []
    for v in dados:
        if v.get('videoID') == video_id:
            return [dict(segment=s['segment'], category=s.get('category', 'sponsor'), UUID=s.get('UUID', ''))
                    for s in v.get('segments', []) if s.get('actionType', 'skip') == 'skip']
    return []


def ler_js(nome):
    with open(os.path.join(AQUI, nome), encoding='utf-8') as f:
        return f.read()


def principal():
    try:
        from PySide6.QtCore import QObject, QTimer, QUrl, Qt, Signal, Slot, QFile, QIODevice
        from PySide6.QtGui import QAction, QKeySequence, QIcon, QDesktopServices
        from PySide6.QtNetwork import QLocalServer, QLocalSocket, QNetworkCookie
        from PySide6.QtCore import QDateTime
        from PySide6.QtWebEngineCore import QWebEngineUrlRequestInterceptor
        from PySide6.QtWebChannel import QWebChannel
        from PySide6.QtWebEngineCore import (QWebEnginePage, QWebEngineProfile, QWebEngineScript,
                                             QWebEngineSettings)
        from PySide6.QtWebEngineWidgets import QWebEngineView
        from PySide6.QtWidgets import (QApplication, QHBoxLayout, QLabel, QMainWindow,
                                       QPushButton, QStackedWidget, QToolButton, QVBoxLayout, QWidget,
                                       QMenu, QMessageBox, QInputDialog)
    except ImportError as e:
        try:
            import subprocess
            subprocess.run(['zenity', '--error', '--width=420', '--title=Carinae Tube',
                            '--text=Falta o motor de páginas do Qt (QtWebEngine).\n\nCorra o instalador do CarinaeOS '
                            'outra vez, ou:\nsudo apt install python3-pyside6.qtwebenginewidgets python3-pyside6.qtwebchannel'])
        except Exception:
            pass
        print('carinae-tube: falta o QtWebEngine:', e, file=sys.stderr)
        return 1

    pedido = 'musica' if '--musica' in sys.argv else 'tv' if '--tv' in sys.argv else 'youtube'

    app = QApplication(sys.argv)
    app.setApplicationName('carinaeos-tube')
    app.setApplicationDisplayName('Carinae Tube')
    app.setDesktopFileName('carinaeos-tube')
    try:
        for c in ('/usr/local/share/carinaeos/comum', '/usr/share/carinaeos/comum'):
            if os.path.isdir(c):
                sys.path.insert(0, c)
                break
        from base import paleta_carinae
        app.setPalette(paleta_carinae())
    except Exception:
        pass

    # uma janela só
    NOME_SOCK = 'carinaeos-tube-%d' % os.getuid()
    outro = QLocalSocket()
    outro.connectToServer(NOME_SOCK)
    if outro.waitForConnected(300):
        outro.write(pedido.encode())
        outro.waitForBytesWritten(500)
        return 0
    QLocalServer.removeServer(NOME_SOCK)
    servidor = QLocalServer()
    servidor.listen(NOME_SOCK)

    ajustes = ler_ajustes()

    def _num(e):
        return e.value if hasattr(e, 'value') else int(e)
    MUNDO_PAGINA = _num(QWebEngineScript.ScriptWorldId.MainWorld)
    MUNDO_NOSSO = _num(QWebEngineScript.ScriptWorldId.ApplicationWorld)
    motor = ler_js('motor.js')
    ajudante = ler_js('ajudante.js')
    f = QFile(':/qtwebchannel/qwebchannel.js')
    canal_js = bytes(f.readAll()).decode() if f.open(QIODevice.OpenModeFlag.ReadOnly) else ''

    def perfil(nome, ua_tv=False):
        p = QWebEngineProfile(nome, app)
        p.setPersistentStoragePath(os.path.join(DADOS, nome))
        p.setCachePath(os.path.join(DADOS, nome, 'cache'))
        p.setPersistentCookiesPolicy(QWebEngineProfile.PersistentCookiesPolicy.ForcePersistentCookies)
        p.setHttpCacheType(QWebEngineProfile.HttpCacheType.DiskHttpCache)
        if ua_tv:
            p.setHttpUserAgent(UA_TV)
        else:
            # sem a palavra "QtWebEngine", para o Google deixar entrar na conta
            ua = ' '.join(x for x in p.httpUserAgent().split() if not x.startswith('QtWebEngine/'))
            p.setHttpUserAgent(ua)
        p.setHttpAcceptLanguage('pt-PT,pt;q=0.9,en;q=0.6')
        for nome_s, codigo, mundo in (('carinae-google', QUIRK_GOOGLE, MUNDO_PAGINA),
                                      ('carinae-motor', motor, MUNDO_PAGINA),
                                      ('carinae-canal', canal_js, MUNDO_NOSSO),
                                      ('carinae-ajudante', ajudante, MUNDO_NOSSO)):
            s = QWebEngineScript()
            s.setName(nome_s)
            s.setSourceCode(codigo)
            s.setInjectionPoint(QWebEngineScript.InjectionPoint.DocumentCreation)
            s.setWorldId(mundo)
            s.setRunsOnSubFrames(False)
            p.scripts().insert(s)
        return p

    class Intercetor(QWebEngineUrlRequestInterceptor):
        def interceptRequest(self, info):
            if info.requestUrl().host() == 'accounts.google.com':
                info.setHttpHeader(b'User-Agent', UA_FIREFOX.encode())

    perfil_web = perfil('web')
    intercetor = Intercetor(app)
    perfil_web.setUrlRequestInterceptor(intercetor)
    perfil_tv = perfil('tv', ua_tv=True)

    cache_sb = {}

    class Ponte(QObject):
        """O que a página (no mundo à parte) pode pedir ao programa."""
        segmentosProntos = Signal(str, str)   # id do vídeo, json dos segmentos (o JS está à escuta)
        mudouEstado = Signal(str, str)        # separador, json
        _pronto = Signal(str, str)

        def __init__(self, separador):
            super().__init__()
            self.separador = separador
            self._pronto.connect(self._entregar)

        def _entregar(self, vid, js):
            cache_sb[vid] = js
            self.segmentosProntos.emit(vid, js)

        @Slot(str)
        def pedirSegmentos(self, video_id):
            if video_id in cache_sb:
                self.segmentosProntos.emit(video_id, cache_sb[video_id])
                return
            cats = list(ajustes.get('categorias', CATEGORIAS))
            threading.Thread(target=lambda: self._pronto.emit(
                video_id, json.dumps(segmentos_sponsorblock(video_id, cats))), daemon=True).start()

        @Slot()
        def anuncioSaltado(self):
            janela.contar('anuncios', 1)

        @Slot(str, float)
        def patrocinioSaltado(self, uuid, segundos):
            janela.contar('patrocinios', 1, segundos)

            def visto():  # avisa o SponsorBlock que o segmento serviu (como a extensão oficial faz)
                try:
                    urllib.request.urlopen(urllib.request.Request(
                        'https://sponsor.ajay.app/api/viewedVideoSponsorTime?UUID=' + urllib.parse.quote(uuid),
                        method='POST', headers={'User-Agent': 'CarinaeOS-Tube/1.0'}), timeout=8).close()
                except Exception:
                    pass
            if uuid:
                threading.Thread(target=visto, daemon=True).start()

        @Slot(str)
        def estado(self, js):
            self.mudouEstado.emit(self.separador, js)

        @Slot(float)
        def posicao(self, t):
            janela.posicao(self.separador, t)

    class Pagina(QWebEnginePage):
        def __init__(self, perfil_, pai):
            super().__init__(perfil_, pai)
            self.fullScreenRequested.connect(self._ecra)
            self.newWindowRequested.connect(self._nova)
            try:
                self.featurePermissionRequested.connect(self._permissao)
            except (AttributeError, RuntimeError):
                pass

        def _ecra(self, pedido_):
            pedido_.accept()
            janela.ecra_inteiro(pedido_.toggleOn())

        def _permissao(self, origem, recurso):
            # só as notificações do YouTube; câmara, microfone, localização… recusados
            ok = recurso in (QWebEnginePage.Feature.Notifications,) and 'youtube.com' in origem.host()
            self.setFeaturePermission(origem, recurso, QWebEnginePage.PermissionPolicy.PermissionGrantedByUser if ok
                                      else QWebEnginePage.PermissionPolicy.PermissionDeniedByUser)

        def _nova(self, pedido_):
            u = pedido_.requestedUrl()
            h = u.host()
            if h.endswith('youtube.com') or h.endswith('google.com') or h.endswith('youtu.be'):
                self.setUrl(u)        # contas Google / outro vídeo: fica aqui
            else:
                QDesktopServices.openUrl(u)  # links para fora: no navegador

        def acceptNavigationRequest(self, url, tipo, principal_):
            h = url.host()
            if principal_ and tipo == QWebEnginePage.NavigationType.NavigationTypeLinkClicked and h and not (
                    h.endswith('youtube.com') or h.endswith('google.com') or h.endswith('youtu.be')
                    or h.endswith('gstatic.com') or h.endswith('googleusercontent.com')):
                QDesktopServices.openUrl(url)
                return False
            return True

    class Janela(QMainWindow):
        sessaoLida = Signal(object, str, bool, str)

        def __init__(self):
            super().__init__()
            self._a_perguntar = False
            self.sessaoLida.connect(self.sessao_chegou)
            self.setWindowTitle('Carinae Tube')
            self.setWindowIcon(QIcon.fromTheme('multimedia-video-player'))
            self.resize(1280, 800)
            self.vistas, self.pontes, self.canais, self.estados = {}, {}, {}, {}
            meio = QWidget()
            col = QVBoxLayout(meio)
            col.setContentsMargins(0, 0, 0, 0)
            col.setSpacing(0)
            self.barra = QWidget()
            self.barra.setObjectName('barra')
            self.barra.setStyleSheet(
                '#barra{background:#1c1b21;border-bottom:1px solid rgba(255,255,255,.07)}'
                'QPushButton{color:#f2f0f6;background:transparent;border:none;padding:7px 14px;border-radius:7px;font-weight:600}'
                'QPushButton:hover{background:rgba(255,255,255,.07)}'
                'QPushButton:checked{background:rgba(242,193,78,.16);color:#f2c14e}'
                'QToolButton{color:#f2f0f6;background:transparent;border:none;padding:6px 9px;border-radius:7px;font-size:15px}'
                'QToolButton:hover{background:rgba(255,255,255,.07)}'
                'QLabel{color:#a8a3b6;padding:0 10px}')
            linha = QHBoxLayout(self.barra)
            linha.setContentsMargins(8, 5, 8, 5)
            linha.setSpacing(4)
            for simbolo, dica, f in (('◀', 'Voltar (Alt+←)', lambda: self.vista().back()),
                                     ('▶', 'Avançar (Alt+→)', lambda: self.vista().forward()),
                                     ('⟳', 'Recarregar (F5)', lambda: self.vista().reload()),
                                     ('⌂', 'Início', lambda: self.vista().setUrl(QUrl(ENDERECOS[self.atual])))):
                b = QToolButton()
                b.setText(simbolo)
                b.setToolTip(dica)
                b.clicked.connect(f)
                linha.addWidget(b)
            linha.addSpacing(10)
            self.botoes = {}
            for chave, nome, atalho in (('youtube', 'YouTube', 'Ctrl+1'), ('musica', 'YouTube Music', 'Ctrl+2'),
                                        ('tv', 'Modo TV', 'Ctrl+3')):
                b = QPushButton(nome)
                b.setCheckable(True)
                b.setToolTip('%s (%s)' % (nome, atalho))
                b.clicked.connect(lambda _=False, c=chave: self.mostrar(c))
                linha.addWidget(b)
                self.botoes[chave] = b
                a = QAction(self)
                a.setShortcut(QKeySequence(atalho))
                a.triggered.connect(lambda _=False, c=chave: self.mostrar(c))
                self.addAction(a)
            linha.addStretch(1)
            conta = QToolButton()
            conta.setText('👤 Conta')
            conta.setToolTip('Entrar na conta Google')
            menu = QMenu(conta)
            menu.addAction('Entrar aqui (página do Google)', lambda: self.vista_web().setUrl(QUrl(
                'https://accounts.google.com/ServiceLogin?service=youtube&continue=' +
                urllib.parse.quote(ENDERECOS['musica' if self.atual == 'musica' else 'youtube']))))
            menu.addAction('Entrar com a sessão do navegador (Chrome, Firefox…)', self.escolher_navegador)
            menu.addSeparator()
            menu.addAction('Sair da conta (apagar a sessão desta aplicação)', self.sair_conta)
            conta.setMenu(menu)
            conta.setPopupMode(QToolButton.ToolButtonPopupMode.InstantPopup)
            linha.addWidget(conta)
            self.contador = QLabel()
            linha.addWidget(self.contador)
            col.addWidget(self.barra)
            self.pilha = QStackedWidget()
            col.addWidget(self.pilha, 1)
            self.setCentralWidget(meio)
            for tecla, f in (('F11', lambda: self.ecra_inteiro(not self.isFullScreen())),
                             ('F5', lambda: self.vista().reload()),
                             ('Alt+Left', lambda: self.vista().back()), ('Alt+Right', lambda: self.vista().forward()),
                             ('Ctrl+Q', self.close)):
                a = QAction(self)
                a.setShortcut(QKeySequence(tecla))
                a.triggered.connect(f)
                self.addAction(a)
            self.atual = ''
            self.atualizar_contador()

        def vista(self):
            return self.vistas[self.atual]

        def vista_web(self):
            if self.atual == 'tv':
                self.mostrar('youtube')
            return self.vistas[self.atual]

        # ---- conta Google -------------------------------------------------------------------------
        def url_mudou(self, url):
            if url.host() == 'accounts.google.com' and 'rejected' in url.path() and not self._a_perguntar:
                self._a_perguntar = True
                r = QMessageBox.question(
                    self, 'Entrar na conta Google',
                    'O Google não deixou entrar dentro desta aplicação.\n\n'
                    'Faça assim: entre na sua conta do YouTube no Chrome ou no Firefox (como sempre) e '
                    'depois carregue em "Sim" — o Carinae Tube traz de lá a sessão.\n\n'
                    'Já entrou no navegador?',
                    QMessageBox.StandardButton.Yes | QMessageBox.StandardButton.No)
                self._a_perguntar = False
                if r == QMessageBox.StandardButton.Yes:
                    self.escolher_navegador()
                else:
                    self.vista().setUrl(QUrl(ENDERECOS[self.atual]))

        def escolher_navegador(self):
            import sessao_tube
            fontes = sessao_tube.encontrar()
            if not fontes:
                QMessageBox.information(self, 'Entrar na conta Google',
                                        'Não encontrei nenhum Chrome, Chromium, Brave, Edge ou Firefox neste computador.')
                return
            nomes = [f['nome'] for f in fontes]
            nome, ok = QInputDialog.getItem(self, 'Entrar com a sessão do navegador',
                                            'Em que navegador já entrou no YouTube?', nomes, 0, False)
            if not ok:
                return
            fonte = fontes[nomes.index(nome)]
            self.contador.setText('A ler a sessão do %s…' % nome)

            def ler():
                try:
                    cookies, aviso = sessao_tube.ler(fonte)
                    ok_ = sessao_tube.tem_sessao(cookies)
                except Exception as e:
                    cookies, aviso, ok_ = [], str(e), False
                self.sessaoLida.emit(cookies, aviso, ok_, nome)
            threading.Thread(target=ler, daemon=True).start()

        def sessao_chegou(self, cookies, aviso, ok_, nome):
            self.atualizar_contador()
            if not ok_:
                QMessageBox.warning(self, 'Entrar na conta Google',
                                    ((aviso + '\n\n') if aviso else '') +
                                    'Não encontrei uma sessão do Google no %s.\nAbra o %s, entre em youtube.com com a '
                                    'sua conta e tente de novo.' % (nome, nome))
                return
            loja = perfil_web.cookieStore()
            postos = 0
            for c in cookies:
                try:
                    k = QNetworkCookie(c['nome'].encode(), c['valor'].encode())
                    k.setDomain(c['dominio'])
                    k.setPath(c['caminho'] or '/')
                    k.setSecure(c['seguro'] or c['nome'].startswith(('__Secure-', '__Host-')))
                    k.setHttpOnly(c['http'])
                    if c['expira']:
                        k.setExpirationDate(QDateTime.fromSecsSinceEpoch(int(c['expira'])))
                    try:
                        ss = QNetworkCookie.SameSite
                        k.setSameSitePolicy({'none': getattr(ss, 'None_', ss.Default), 'lax': ss.Lax,
                                             'strict': ss.Strict}.get(c['samesite'], ss.Lax))
                    except Exception:
                        pass
                    if c['nome'].startswith('__Host-'):
                        k.setDomain('')
                    origem = QUrl('https://' + c['dominio'].lstrip('.') + (c['caminho'] or '/'))
                    loja.setCookie(k, origem)
                    postos += 1
                except Exception as e:
                    print('carinae-tube: cookie', c.get('nome'), e, file=sys.stderr)
            for chave in ('youtube', 'musica'):
                if chave in self.vistas:
                    self.vistas[chave].setUrl(QUrl(ENDERECOS[chave]))
            self.contador.setText('✓ Sessão do %s trazida (%d cookies)' % (nome, postos))
            QTimer.singleShot(6000, self.atualizar_contador)

        def sair_conta(self):
            if QMessageBox.question(self, 'Sair da conta', 'Sair da conta Google nesta aplicação?\n'
                                    '(No navegador continua com a sessão.)') != QMessageBox.StandardButton.Yes:
                return
            perfil_web.cookieStore().deleteAllCookies()
            for chave in ('youtube', 'musica'):
                if chave in self.vistas:
                    self.vistas[chave].setUrl(QUrl(ENDERECOS[chave]))

        def criar(self, chave):
            v = QWebEngineView()
            pg = Pagina(perfil_tv if chave == 'tv' else perfil_web, v)
            ponte = Ponte(chave)
            ponte.mudouEstado.connect(self.recebe_estado)
            canal = QWebChannel(pg)
            canal.registerObject('ponte', ponte)
            pg.setWebChannel(canal, MUNDO_NOSSO)
            s = pg.settings()
            s.setAttribute(QWebEngineSettings.WebAttribute.PlaybackRequiresUserGesture, False)
            s.setAttribute(QWebEngineSettings.WebAttribute.FullScreenSupportEnabled, True)
            s.setAttribute(QWebEngineSettings.WebAttribute.ScrollAnimatorEnabled, True)
            v.setPage(pg)
            v.titleChanged.connect(lambda t, c=chave: self.atual == c and self.setWindowTitle(
                (t + ' — Carinae Tube') if t else 'Carinae Tube'))
            if chave != 'tv':
                v.urlChanged.connect(self.url_mudou)
            v.setUrl(QUrl(ENDERECOS[chave]))
            self.vistas[chave], self.pontes[chave], self.canais[chave] = v, ponte, canal
            self.pilha.addWidget(v)

        def mostrar(self, chave):
            if chave not in self.vistas:
                self.criar(chave)
            self.atual = chave
            self.pilha.setCurrentWidget(self.vistas[chave])
            for c, b in self.botoes.items():
                b.setChecked(c == chave)
            self.setWindowTitle((self.vistas[chave].title() or '') + ' — Carinae Tube')
            ajustes['ultimo'] = chave
            if chave == 'tv' and not self.isFullScreen():
                self.vistas[chave].setFocus()

        def ecra_inteiro(self, sim):
            self.barra.setVisible(not sim)
            if sim:
                if not self.isFullScreen():
                    self._maximizada = self.isMaximized()
                self.showFullScreen()
            elif getattr(self, '_maximizada', False):
                self.showMaximized()
            else:
                self.showNormal()

        def contar(self, chave, n, segundos=0):
            ajustes[chave] = ajustes.get(chave, 0) + n
            ajustes['segundos'] = ajustes.get('segundos', 0) + segundos
            self.atualizar_contador()

        def atualizar_contador(self):
            m = int(ajustes.get('segundos', 0) // 60)
            self.contador.setText('🛡 %d anúncios · ⏭ %d patrocínios%s' % (
                ajustes.get('anuncios', 0) + sum(self._tirados().values()), ajustes.get('patrocinios', 0),
                (' (%d min poupados)' % m) if m else ''))

        def _tirados(self):
            return {c: json.loads(e).get('anuncios', 0) for c, e in self.estados.items() if e}

        def recebe_estado(self, separador, js):
            self.estados[separador] = js
            self.atualizar_contador()
            if mpris:
                mpris.atualizar()

        def posicao(self, separador, t):
            if mpris:
                mpris.posicao_atual = t

        def controlar(self, acao, separador=None):
            sep = separador or self.quem_toca() or self.atual
            v = self.vistas.get(sep)
            if v:
                v.page().runJavaScript('window.__carinaeControlo && window.__carinaeControlo(%s)' % json.dumps(acao),
                                       MUNDO_NOSSO)

        def quem_toca(self):
            """O separador que está a tocar (ou o último que tocou)."""
            melhor = None
            for c, js in self.estados.items():
                try:
                    e = json.loads(js)
                except ValueError:
                    continue
                if e.get('tocar'):
                    return c
                if e.get('tem') and not melhor:
                    melhor = c
            return melhor

        def estado_tocar(self):
            c = self.quem_toca()
            if not c:
                return {}
            try:
                return json.loads(self.estados[c])
            except (ValueError, KeyError):
                return {}

        def closeEvent(self, ev):
            # os anúncios contados pelo motor nesta sessão juntam-se ao total
            ajustes['anuncios'] = ajustes.get('anuncios', 0) + sum(self._tirados().values())
            gravar_ajustes(ajustes)
            super().closeEvent(ev)

    janela = Janela()

    # ---- leitor de música da Dock / teclas multimédia (MPRIS) ----------------------------------------
    mpris = None
    try:
        from mpris_tube import Mpris
        mpris = Mpris(janela)
    except Exception as e:
        print('carinae-tube: sem MPRIS:', e, file=sys.stderr)

    def outra_chamada():
        s = servidor.nextPendingConnection()
        if not s:
            return
        s.waitForReadyRead(500)
        c = bytes(s.readAll()).decode() or 'youtube'
        janela.mostrar(c if c in ENDERECOS else 'youtube')
        janela.showNormal() if janela.isMinimized() else None
        janela.raise_()
        janela.activateWindow()
    servidor.newConnection.connect(outra_chamada)

    janela.mostrar(pedido)
    janela.show()
    r = app.exec()
    gravar_ajustes(ajustes)
    return r


if __name__ == '__main__':
    sys.exit(principal())
