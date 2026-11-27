#!/usr/bin/python3
# CarinaeOS — Calendário: a janela do calendário. É a MESMA agenda do relógio da barra
# (~/.config/carinaeos/agenda.json): o que se cria aqui aparece lá, e o contrário também.
# Os eventos dos calendários iCal (Central › Calendários) aparecem com a cor deles e só se podem ver.
#   carinaeos-calendario            abre a janela (se já estiver aberta, só a traz para a frente)
#   carinaeos-calendario 2026-12-03 abre nesse dia
import datetime as dt
import json
import os
import random
import socket
import string
import sys
import time

for _c in ('/usr/share/carinaeos/comum', '/usr/local/share/carinaeos/comum'):
    if os.path.isdir(_c):
        sys.path.insert(0, _c)

HOME = os.path.expanduser('~')
PASTA = os.path.join(HOME, '.config', 'carinaeos')
AGENDA = os.path.join(PASTA, 'agenda.json')
LISTA = os.path.join(PASTA, 'calendarios.json')
VISTA = os.path.join(PASTA, 'calendario-app.json')       # calendários escondidos nesta janela
SHELL_JSON = os.path.join(HOME, '.config', 'carinaeos-shell.json')
CANAL = os.path.join(os.environ.get('XDG_RUNTIME_DIR') or '/tmp', 'carinaeos-calendario-%d' % os.getuid())
AMBAR = '#ffb46e'
MEUS = 'meus'          # o "calendário" dos eventos feitos à mão

AVISOS = [[0, 'Na hora'], [5, '5 min antes'], [15, '15 min antes'], [60, '1 hora antes'], [1440, '1 dia antes']]
REPETICOES = [['', 'Não repete'], ['diario', 'Todos os dias'], ['semanal', 'Toda semana'],
              ['mensal', 'Todo mês'], ['anual', 'Todo ano']]
MESES = ['Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho', 'Julho', 'Agosto', 'Setembro',
         'Outubro', 'Novembro', 'Dezembro']
DIAS_SEMANA = ['segunda-feira', 'terça-feira', 'quarta-feira', 'quinta-feira', 'sexta-feira', 'sábado', 'domingo']


# ---- a agenda (as mesmas regras do Agenda.qml da barra) ---------------------------------------
def _ler(f, padrao):
    try:
        with open(f, encoding='utf-8') as x:
            return json.load(x)
    except (OSError, ValueError):
        return padrao


def _gravar(f, d):
    os.makedirs(os.path.dirname(f), exist_ok=True)
    tmp = f + '.tmp'
    with open(tmp, 'w', encoding='utf-8') as x:
        json.dump(d, x, ensure_ascii=False, indent=1)
    os.replace(tmp, f)


def avisar_barra():
    """A Aurora vigia o carinaeos-shell.json: com esta marca a barra relê a agenda na hora."""
    d = _ler(SHELL_JSON, {})
    if isinstance(d, dict):
        d['agendaMudou'] = int(time.time() * 1000)
        try:
            _gravar(SHELL_JSON, d)
        except OSError:
            pass


def data(s):
    try:
        return dt.datetime.strptime(s, '%Y-%m-%d').date()
    except (TypeError, ValueError):
        return None


def ocorre(ev, d):
    base = data(ev.get('data'))
    if not base or d < base:
        return False
    r = ev.get('repetir') or ''
    if r == 'diario':
        return True
    if r == 'semanal':
        return d.weekday() == base.weekday()
    if r == 'mensal':
        return d.day == base.day
    if r == 'anual':
        return d.day == base.day and d.month == base.month
    return d == base


def texto_aviso(ev):
    if ev.get('lembrete') is False:
        return 'sem lembrete'
    m = int(ev.get('aviso') or 0)
    for v, t in AVISOS:
        if v == m:
            return t
    return '%d dia(s) antes' % (m // 1440) if m % 1440 == 0 else '%d h antes' % (m // 60) if m % 60 == 0 else '%d min antes' % m


def novo_id():
    return hex(int(time.time() * 1000))[2:] + ''.join(random.choice(string.ascii_lowercase + string.digits) for _ in range(3))


class Agenda:
    def __init__(self):
        self.eventos, self.cals, self.escondidos = [], {}, set()
        self.ler()

    def ler(self):
        self.eventos = [e for e in _ler(AGENDA, {}).get('eventos', []) if isinstance(e, dict)]
        self.cals = {c['id']: c for c in _ler(LISTA, []) if isinstance(c, dict) and c.get('id')}
        self.escondidos = set(_ler(VISTA, {}).get('escondidos', []))

    def fonte(self, ev):
        return ev.get('fonte') or MEUS

    def cor(self, ev):
        return ev.get('cor') or self.cals.get(ev.get('fonte'), {}).get('cor') or AMBAR

    def visiveis(self):
        return [e for e in self.eventos if self.fonte(e) not in self.escondidos]

    def do_dia(self, d):
        l = [e for e in self.visiveis() if ocorre(e, d)]
        return sorted(l, key=lambda e: (e.get('hora') or '99:99', e.get('titulo') or ''))

    def calendarios(self):
        n = {}
        for e in self.eventos:
            n[self.fonte(e)] = n.get(self.fonte(e), 0) + 1
        r = [dict(id=MEUS, nome='Os meus eventos', cor=AMBAR, n=n.get(MEUS, 0), visivel=MEUS not in self.escondidos, proprio=True)]
        for c in self.cals.values():
            r.append(dict(id=c['id'], nome=c.get('nome') or c['id'], cor=c.get('cor') or AMBAR, n=n.get(c['id'], 0),
                          visivel=c['id'] not in self.escondidos, proprio=False))
        return r

    def mostrar(self, ident, sim):
        (self.escondidos.discard if sim else self.escondidos.add)(ident)
        _gravar(VISTA, {'escondidos': sorted(self.escondidos)})

    def guardar(self, ev):
        """Grava um evento feito à mão (os dos calendários iCal não se mudam aqui: voltavam na sincronização)."""
        titulo = (ev.get('titulo') or '').strip()
        if not titulo:
            raise ValueError('escreva um título')
        if not data(ev.get('data')):
            raise ValueError('data inválida (use AAAA-MM-DD)')
        hora = (ev.get('hora') or '').strip()
        if hora:
            try:
                hora = dt.datetime.strptime(hora, '%H:%M').strftime('%H:%M')
            except ValueError:
                raise ValueError('hora inválida (use HH:MM, ou deixe em branco para o dia todo)')
        ag = _ler(AGENDA, {})       # sempre do disco: a barra pode ter mudado entretanto
        eventos = ag.get('eventos', [])
        ident = ev.get('id') or novo_id()
        atual = next((e for e in eventos if e.get('id') == ident), None)
        if atual and atual.get('fonte'):
            raise ValueError('este evento vem de um calendário importado: só se pode ver')
        novo = dict(atual or {}, id=ident, titulo=titulo, data=ev['data'], hora=hora,
                    aviso=int(ev.get('aviso') or 0), repetir=ev.get('repetir') or '', nota=(ev.get('nota') or '').strip())
        ag['eventos'] = [novo if e.get('id') == ident else e for e in eventos] if atual else eventos + [novo]
        ag.setdefault('lidos', {})
        ag.setdefault('adiados', {})
        _gravar(AGENDA, ag)
        avisar_barra()
        self.ler()
        return ident

    def apagar(self, ident):
        ag = _ler(AGENDA, {})
        ev = next((e for e in ag.get('eventos', []) if e.get('id') == ident), None)
        if not ev:
            return
        if ev.get('fonte'):
            raise ValueError('este evento vem de um calendário importado: remova o calendário na Central')
        ag['eventos'] = [e for e in ag['eventos'] if e.get('id') != ident]
        _gravar(AGENDA, ag)
        avisar_barra()
        self.ler()


# ---- só uma janela ------------------------------------------------------------------------------
def pedir_a_outra(arg):
    """Se o Calendário já estiver aberto, pede-lhe para vir para a frente (e ir ao dia pedido) e sai."""
    s = socket.socket(socket.AF_UNIX)
    s.settimeout(0.5)
    try:
        s.connect(CANAL)
        s.sendall(('mostrar %s\n' % (arg or '')).encode())
        return True
    except OSError:
        return False
    finally:
        s.close()


def principal():
    arg = sys.argv[1] if len(sys.argv) > 1 and data(sys.argv[1]) else ''
    if pedir_a_outra(arg):
        return 0

    from base import correr, iniciar
    from PySide6.QtCore import Property, QFileSystemWatcher, QObject, QTimer, Signal, Slot
    from PySide6.QtNetwork import QLocalServer

    class Calendario(QObject):
        mudou = Signal()
        mostrar = Signal(str)
        _aviso = Signal(str)

        def __init__(self):
            super().__init__()
            self.a = Agenda()
            self._msg = ''
            self._versao = 0
            self.diaInicial = arg or dt.date.today().isoformat()
            # o ficheiro muda por fora (a barra, a Central): relê
            self._vigia = QFileSystemWatcher(self)
            os.makedirs(PASTA, exist_ok=True)
            self._vigia.addPath(PASTA)
            self._vigia.directoryChanged.connect(lambda *_: QTimer.singleShot(200, self.reler))
            # outra cópia aberta pede para mostrar
            QLocalServer.removeServer(CANAL)
            self._srv = QLocalServer(self)
            self._srv.listen(CANAL)
            self._srv.newConnection.connect(self._ligacao)
            self._aviso.connect(self._mostrar_aviso)

        def _ligacao(self):
            c = self._srv.nextPendingConnection()
            if not c:
                return

            def ler():
                t = bytes(c.readAll()).decode(errors='replace').strip()
                if t.startswith('mostrar'):
                    self.mostrar.emit(t[7:].strip())
            c.readyRead.connect(ler)
            c.disconnected.connect(c.deleteLater)

        def _mostrar_aviso(self, t):
            self._msg = t
            self.mudou.emit()

        def reler(self):
            self.a.ler()
            self._versao += 1
            self.mudou.emit()

        versao = Property(int, lambda s: s._versao, notify=mudou)
        mensagem = Property(str, lambda s: s._msg, notify=mudou)
        calendarios = Property('QVariantList', lambda s: s.a.calendarios(), notify=mudou)
        avisos = Property('QVariantList', lambda s: AVISOS, constant=True)
        repeticoes = Property('QVariantList', lambda s: REPETICOES, constant=True)
        hoje = Property(str, lambda s: dt.date.today().isoformat(), notify=mudou)
        inicial = Property(str, lambda s: s.diaInicial, constant=True)

        @Slot(int, int, result=str)
        def tituloMes(self, ano, mes):
            return '%s %d' % (MESES[mes], ano)

        @Slot(str, result=str)
        def tituloDia(self, d):
            x = data(d)
            if not x:
                return ''
            dif = (x - dt.date.today()).days
            pre = {0: 'Hoje, ', 1: 'Amanhã, ', -1: 'Ontem, '}.get(dif, '')
            return '%s%s, %d de %s' % (pre, DIAS_SEMANA[x.weekday()], x.day, MESES[x.month - 1].lower())

        @Slot(int, int, result='QVariantList')
        def mes(self, ano, mes):
            """As 42 células (6 semanas, de segunda a domingo) do mês, com os eventos de cada dia."""
            primeiro = dt.date(ano, mes + 1, 1)
            ini = primeiro - dt.timedelta(days=primeiro.weekday())
            hoje = dt.date.today()
            r = []
            for i in range(42):
                d = ini + dt.timedelta(days=i)
                evs = self.a.do_dia(d)
                r.append(dict(data=d.isoformat(), dia=d.day, doMes=d.month == mes + 1, hoje=d == hoje,
                              fimDeSemana=d.weekday() >= 5,
                              eventos=[dict(titulo=e.get('titulo', ''), hora=e.get('hora', ''), cor=self.a.cor(e))
                                       for e in evs[:3]],
                              mais=max(0, len(evs) - 3)))
            return r

        @Slot(str, result='QVariantList')
        def dia(self, d):
            x = data(d)
            if not x:
                return []
            r = []
            for e in self.a.do_dia(x):
                f = e.get('fonte')
                r.append(dict(e, cor=self.a.cor(e), soLeitura=bool(f), textoAviso=texto_aviso(e),
                              calendario=(self.a.cals.get(f, {}).get('nome') or f) if f else 'Os meus eventos',
                              textoRepetir=dict(REPETICOES).get(e.get('repetir'), '') if e.get('repetir') else ''))
            return r

        @Slot('QVariantMap', result=bool)
        def guardar(self, ev):
            try:
                self.a.guardar(dict(ev))
            except ValueError as e:
                self._aviso.emit('Não gravei: %s.' % e)
                return False
            self._versao += 1
            self._aviso.emit('Guardado ✓ Também aparece no relógio da barra.')
            return True

        @Slot(str)
        def apagar(self, ident):
            try:
                self.a.apagar(ident)
            except ValueError as e:
                self._aviso.emit('%s.' % str(e).capitalize())
                return
            self._versao += 1
            self._aviso.emit('Evento apagado.')

        @Slot(str, bool)
        def mostrarCalendario(self, ident, sim):
            self.a.mostrar(ident, sim)
            self._versao += 1
            self.mudou.emit()

        @Slot()
        def adicionarCalendario(self):
            correr(['carinaeos-central', 'calendarios'], espera=False)

        @Slot()
        def atualizar(self):
            # relê os calendários iCal (o mesmo que o temporizador faz de 30 em 30 min)
            for c in ('/usr/share/carinaeos/central/central.py', '/usr/local/share/carinaeos/central/central.py'):
                if os.path.exists(c):
                    correr(['python3', c, '--sincronizar'], espera=False)
                    self._aviso.emit('Atualizando os calendários…')
                    QTimer.singleShot(4000, lambda: self._aviso.emit(''))
                    return

        @Slot()
        def esquecerMensagem(self):
            self._msg = ''
            self.mudou.emit()

    return iniciar('carinaeos-calendario', 'Calendário', 'x-office-calendar',
                   os.path.join(os.path.dirname(os.path.abspath(__file__)), 'Main.qml'), {'agenda': Calendario})


if __name__ == '__main__':
    sys.exit(principal())
