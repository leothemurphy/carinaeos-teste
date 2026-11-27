#!/usr/bin/env python3
# CarinaeOS — Escudo: o painel do bloqueador de anúncios por DNS (como o Pi-hole).
# Fala com o serviço carinaeos-escudo pelo /run/carinaeos-escudo.sock.
import json
import os
import socket
import subprocess
import sys
import threading

for _c in ('/usr/local/share/carinaeos/comum', '/usr/share/carinaeos/comum'):
    if os.path.isdir(_c):
        sys.path.insert(0, _c)
        break

SOCK = os.environ.get('ESCUDO_SOCK', '/run/carinaeos-escudo.sock')

# listas conhecidas (as mesmas que se põem no Pi-hole, em "Adlists")
SUGESTOES = [
    dict(nome='StevenBlack — anúncios e malware (a padrão do Pi-hole)',
         url='https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts'),
    dict(nome='HaGeZi Light — leve, quase nada se estraga',
         url='https://raw.githubusercontent.com/hagezi/dns-blocklists/main/adblock/light.txt'),
    dict(nome='HaGeZi Pro — mais forte (recomendada por muitos)',
         url='https://raw.githubusercontent.com/hagezi/dns-blocklists/main/adblock/pro.txt'),
    dict(nome='OISD Big — grande e bem mantida',
         url='https://big.oisd.nl'),
    dict(nome='AdGuard DNS filter',
         url='https://adguardteam.github.io/AdGuardSDNSFilter/Filters/filter.txt'),
    dict(nome='StevenBlack + sites de jogo e de adultos',
         url='https://raw.githubusercontent.com/StevenBlack/hosts/master/alternates/gambling-porn/hosts'),
]


def pedir(dados, tempo=6):
    try:
        s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        s.settimeout(tempo)
        s.connect(SOCK)
        s.sendall((json.dumps(dados) + '\n').encode())
        b = b''
        while True:
            p = s.recv(1 << 20)
            if not p:
                break
            b += p
        s.close()
        return json.loads(b.decode() or '{}')
    except FileNotFoundError:
        return dict(servico=False, erro='O serviço do Escudo não está a correr.')
    except Exception as e:
        return dict(servico=False, erro='Sem resposta do serviço: %s' % e)


def principal():
    if '--estado' in sys.argv:
        print(json.dumps(pedir(dict(acao='estado')), ensure_ascii=False, indent=1))
        return 0
    from base import iniciar
    from PySide6.QtCore import Property, QObject, QTimer, Signal, Slot

    class Escudo(QObject):
        mudou = Signal()
        registoMudou = Signal()
        _chegou = Signal(object, object)

        def __init__(self):
            super().__init__()
            self._e = dict(servico=None)
            self._registo = []
            self._msg = ''
            self._filtro = ''
            self._so = ''
            self._ver_registo = False
            self._chegou.connect(lambda f, r: f(r))
            self._relogio = QTimer(self)
            self._relogio.timeout.connect(self.ler)
            self._relogio.start(2000)
            self.ler()

        def _fundo(self, dados, depois=None, tempo=6):
            def t():
                r = pedir(dados, tempo)
                self._chegou.emit(depois or self._recebido, r)
            threading.Thread(target=t, daemon=True).start()

        def _recebido(self, r):
            if ('totalDia' in r or r.get('servico') is False) and r != self._e:
                self._e = r
                self.mudou.emit()

        estado = Property('QVariantMap', lambda s: s._e, notify=mudou)
        mensagem = Property(str, lambda s: s._msg, notify=mudou)
        registo = Property('QVariantList', lambda s: s._registo, notify=registoMudou)
        sugestoes = Property('QVariantList', lambda s: SUGESTOES, constant=True)

        @Slot()
        def ler(self):
            self._fundo(dict(acao='estado'))
            if self._ver_registo:
                self._fundo(dict(acao='registo', filtro=self._filtro, so=self._so, max=400), self._chegou_registo)

        def _chegou_registo(self, r):
            self._registo = r.get('linhas', [])
            self.registoMudou.emit()

        @Slot(bool, str, str)
        def verRegisto(self, ver, filtro, so):
            self._ver_registo, self._filtro, self._so = ver, filtro, so
            if ver:
                self._fundo(dict(acao='registo', filtro=filtro, so=so, max=400), self._chegou_registo)

        @Slot(str)
        def aviso(self, m):
            self._msg = m
            self.mudou.emit()

        def _acao(self, msg_ok, **dados):
            def depois(r):
                self._msg = r.get('erro') or msg_ok
                if 'totalDia' in r:
                    self._e = r
                self.mudou.emit()
            self._fundo(dados, depois, 30)

        @Slot(bool)
        def ligar(self, v):
            self._acao('Escudo ligado ✓ Os anúncios deixam de carregar (pode ser preciso recarregar a página).'
                       if v else 'Escudo desligado.', acao='ligar', valor=v)

        @Slot(int)
        def pausar(self, segundos):
            self._acao(('Em pausa durante %d min.' % (segundos // 60)) if segundos else 'A bloquear de novo ✓',
                       acao='pausar', segundos=segundos)

        @Slot(str)
        def permitir(self, d):
            self._acao('%s passa a ser permitido ✓' % d, acao='permitir', dominio=d)

        @Slot(str)
        def bloquear(self, d):
            self._acao('%s passa a ser bloqueado ✓' % d, acao='bloquear', dominio=d)

        @Slot(str)
        def tirarPermitido(self, d):
            self._acao('Tirado: %s' % d, acao='tirarPermitido', dominio=d)

        @Slot(str)
        def tirarBloqueado(self, d):
            self._acao('Tirado: %s' % d, acao='tirarBloqueado', dominio=d)

        @Slot(str, bool)
        def regex(self, x, bloquear):
            self._acao('Expressão adicionada ✓', acao='regexBloquear' if bloquear else 'regexPermitir', regex=x)

        @Slot(str)
        def tirarRegex(self, x):
            self._acao('Expressão tirada', acao='tirarRegex', regex=x)

        @Slot(str, str)
        def adicionarLista(self, url, nome):
            self._acao('Lista adicionada ✓ A descarregar…', acao='adicionarLista', url=url, nome=nome)

        @Slot(str)
        def tirarLista(self, url):
            self._acao('Lista tirada', acao='tirarLista', url=url)

        @Slot(str, bool)
        def ligarLista(self, url, v):
            self._acao('Lista ligada ✓' if v else 'Lista desligada', acao='ligarLista', url=url, valor=v)

        @Slot()
        def atualizar(self):
            self._acao('A atualizar as listas… (pode levar um minuto)', acao='atualizar')

        @Slot(str, str)
        def servidores(self, escolha, ips):
            self._acao('Servidores de DNS mudados ✓', acao='servidores', escolha=escolha, ips=ips)

        @Slot(bool)
        def rede(self, v):
            self._acao('O Escudo serve agora a rede de casa ✓' if v else 'Só este computador usa o Escudo.',
                       acao='rede', valor=v)

        @Slot()
        def limpar(self):
            self._acao('Estatísticas apagadas', acao='limparEstatisticas')

        @Slot()
        def iniciarServico(self):
            self._msg = 'A iniciar o serviço…'
            self.mudou.emit()

            def t():
                subprocess.run(['pkexec', 'systemctl', 'enable', '--now', 'carinaeos-escudo.service'],
                               capture_output=True)
                self._chegou.emit(lambda r: self.ler(), None)
            threading.Thread(target=t, daemon=True).start()

        @Slot(str)
        def copiar(self, texto):
            from PySide6.QtGui import QGuiApplication
            QGuiApplication.clipboard().setText(texto)
            self._msg = 'Copiado: %s' % texto
            self.mudou.emit()

    return iniciar('carinaeos-escudo', 'Escudo', 'security-high',
                   os.path.join(os.path.dirname(os.path.abspath(__file__)), 'Main.qml'), {'escudo': Escudo})


if __name__ == '__main__':
    sys.exit(principal())
