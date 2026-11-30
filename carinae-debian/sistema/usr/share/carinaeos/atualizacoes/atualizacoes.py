#!/usr/bin/python3
# CarinaeOS - Atualizações: o que há para atualizar (sistema e Flatpak), atualizar com um ponto de
# restauro antes, e voltar atrás a um ponto de restauro (Timeshift). A parte de administrador é o
# /usr/lib/carinaeos/atualizar, corrido com pkexec (a senha fica válida uns minutos).
#   atualizacoes.py [verificar]   sem argumento abre a janela; "verificar" só avisa (temporizador)
import datetime
import json
import os
import subprocess
import sys

sys.path.insert(0, '/usr/share/carinaeos/comum')

AQUI = os.path.dirname(os.path.abspath(__file__))
AJUDANTE = '/usr/lib/carinaeos/atualizar'
PONTOS = '/timeshift/snapshots'
ESTADO = os.path.join(os.environ.get('XDG_CACHE_HOME', os.path.expanduser('~/.cache')), 'carinaeos', 'atualizacoes.json')
INFO = os.path.join(os.path.dirname(ESTADO), 'pontos-info.json')


def cmd(args, timeout=60):
    try:
        r = subprocess.run(args, capture_output=True, text=True, timeout=timeout)
        return r.stdout
    except Exception:
        return ''


def pendentes():
    """[{nome, versao, origem}] — sistema (apt) e Flatpak. Não precisa de administrador:
    a lista do apt é atualizada todos os dias pelo próprio Debian (apt-daily)."""
    r = []
    for l in cmd(['apt', 'list', '--upgradable'], 60).splitlines():
        if '/' in l and '[' in l:
            nome = l.split('/')[0]
            partes = l.split()
            r.append(dict(nome=nome, versao=partes[1] if len(partes) > 1 else '', origem='Sistema'))
    if os.path.exists('/usr/bin/flatpak'):
        for l in cmd(['flatpak', 'remote-ls', '--updates', '--columns=name,application,version'], 60).splitlines():
            p = l.split('\t')
            if p and p[0].strip():
                r.append(dict(nome=p[0].strip(), versao=(p[2].strip() if len(p) > 2 else ''), origem='Flatpak'))
    return r


def pontos():
    """Pontos de restauro (mais recentes primeiro), lidos dos info.json do Timeshift."""
    r = []
    try:
        nomes = sorted(os.listdir(PONTOS), reverse=True)
    except OSError:
        return r
    for n in nomes:
        try:
            with open(os.path.join(PONTOS, n, 'info.json')) as f:
                i = json.load(f)
        except (OSError, ValueError):
            continue
        try:
            quando = datetime.datetime.strptime(n[:19], '%Y-%m-%d_%H-%M-%S').strftime('%d/%m/%Y às %H:%M')
        except ValueError:
            quando = n
        m = ler_info().get(n) or {}
        r.append(dict(nome=n, quando=quando, comentario=(i.get('comments') or '').replace('CarinaeOS:', '').strip()
                      or 'Ponto de restauro', tamanho=i.get('snapshot-size', ''), medido=bool(m),
                      bytes=m.get('bytes', 0), pacotes=m.get('pacotes', 0), flatpaks=m.get('flatpaks', 0)))
    return r


def ler_info():
    try:
        with open(INFO) as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def medir(nome):
    """Tamanho e conteúdo de um ponto (lido como utilizador: o que não se consegue ler conta pouco)."""
    raiz = os.path.join(PONTOS, nome, 'localhost')
    b = cmd(['du', '-sb', '--one-file-system', raiz], 900).split('\t')[0].strip()
    pacotes = 0
    try:
        with open(os.path.join(raiz, 'var/lib/dpkg/status'), errors='replace') as f:
            pacotes = sum(1 for l in f if l.startswith('Package: '))
    except OSError:
        pass
    try:
        flatpaks = len(os.listdir(os.path.join(raiz, 'var/lib/flatpak/app')))
    except OSError:
        flatpaks = 0
    return dict(bytes=int(b) if b.isdigit() else 0, pacotes=pacotes, flatpaks=flatpaks)


def medir_casa():
    casa = os.path.expanduser('~')
    b = cmd(['du', '-sb', '--one-file-system', '--exclude=' + os.path.join(casa, '.cache'),
             '--exclude=' + os.path.join(casa, '.local/share/Trash'), casa], 900).split('\t')[0].strip()
    return int(b) if b.isdigit() else 0


def destinos():
    """Onde guardar a cópia: discos e pens montados (e os que se podem montar), mais a pasta Transferências."""
    try:
        j = json.loads(cmd(['lsblk', '-J', '-b', '-o', 'NAME,PATH,SIZE,FSAVAIL,FSTYPE,LABEL,MOUNTPOINTS,RM,HOTPLUG,TYPE,PARTTYPE'], 20) or '{}')
    except ValueError:
        j = {}
    r, sistema = [], ('/', '/boot', '/boot/efi', '/efi', '[SWAP]')

    def ver(d, removivel):
        removivel = removivel or bool(d.get('rm')) or bool(d.get('hotplug'))
        pontos_m = [m for m in (d.get('mountpoints') or []) if m]
        fs = d.get('fstype') or ''
        nome = d.get('label') or d.get('name') or ''
        tam = int(d.get('size') or 0)
        if d.get('type') == 'part' or (d.get('type') == 'disk' and fs):
            if pontos_m:
                m = pontos_m[0]
                if m not in sistema and not m.startswith(('/snap', '/timeshift', '/run/timeshift')) and fs not in ('swap', 'squashfs'):
                    r.append(dict(pasta=m, nome=nome, livre=int(d.get('fsavail') or 0), tamanho=tam, fs=fs,
                                  removivel=removivel, montado=True, dispositivo=d.get('path') or ''))
            elif fs in ('ext4', 'ext3', 'vfat', 'exfat', 'ntfs', 'ntfs3', 'btrfs', 'xfs') and tam > 1500 * 1024 * 1024:
                r.append(dict(pasta='', nome=nome, livre=0, tamanho=tam, fs=fs, removivel=removivel, montado=False,
                              dispositivo=d.get('path') or ''))
        for c in d.get('children') or []:
            ver(c, removivel)

    for d in j.get('blockdevices') or []:
        ver(d, False)
    r.sort(key=lambda x: (not x['removivel'], not x['montado'], x['nome'].lower()))
    transf = cmd(['xdg-user-dir', 'DOWNLOAD'], 5).strip()
    if not transf or transf == os.path.expanduser('~') or not os.path.isdir(transf):
        transf = next((p for p in (os.path.expanduser('~/Transferências'), os.path.expanduser('~/Downloads')) if os.path.isdir(p)), '')
    if transf and os.path.isdir(transf):
        st = os.statvfs(transf)
        r.append(dict(pasta=transf, nome='A sua pasta ' + os.path.basename(transf), livre=st.f_bavail * st.f_frsize,
                      tamanho=0, fs='', removivel=False, montado=True, dispositivo='', local=True))
    return r


def verificar():
    """Aviso (uma vez por dia e só se houver novidades), com o botão para abrir o app."""
    p = pendentes()
    try:
        with open(ESTADO) as f:
            e = json.load(f)
    except (OSError, ValueError):
        e = {}
    # as correções de segurança instalam-se sozinhas (unattended-upgrades); algumas pedem reinício
    try:
        quando = int(os.path.getmtime('/run/reboot-required'))
    except OSError:
        quando = 0
    if quando and e.get('reinicio') != quando:
        e['reinicio'] = quando
        os.makedirs(os.path.dirname(ESTADO), exist_ok=True)
        with open(ESTADO, 'w') as f:
            json.dump(e, f)
        subprocess.Popen(['notify-send', '-a', 'Atualizações', '-i', 'system-reboot',
                          'Correções de segurança instaladas',
                          'Reinicie o computador quando puder, para ficarem ativas.'], start_new_session=True)
    hoje = datetime.date.today().isoformat()
    if not p or (e.get('dia') == hoje and e.get('n') == len(p)):
        return 0
    os.makedirs(os.path.dirname(ESTADO), exist_ok=True)
    with open(ESTADO, 'w') as f:
        json.dump({'dia': hoje, 'n': len(p), 'reinicio': e.get('reinicio')}, f)
    n = len(p)
    r = cmd(['notify-send', '-a', 'Atualizações', '-i', 'system-software-update', '--wait',
             '-A', 'abrir=Ver e atualizar', 'Há %d atualizaç%s' % (n, 'ão' if n == 1 else 'ões'),
             'Antes de atualizar, o CarinaeOS cria um ponto de restauro para poder voltar atrás.'], 3600)
    if r.strip() == 'abrir':
        subprocess.Popen(['carinaeos-atualizacoes'], start_new_session=True)
    return 0


def janela():
    from base import iniciar
    from PySide6.QtCore import Property, QObject, QProcess, Signal, Slot

    class Atualizacoes(QObject):
        mudou = Signal()

        def __init__(self):
            super().__init__()
            self._lista, self._pontos = [], pontos()
            self._lendo, self._ocupado = True, False
            self._passo, self._log, self._erro, self._feito, self._reiniciar = '', [], '', False, False
            self._p = None
            self._casa, self._destinos, self._arquivo, self._medindo = -1, [], '', False
            self.ler()

        lista = Property('QVariantList', lambda s: s._lista, notify=mudou)
        pontosRestauro = Property('QVariantList', lambda s: s._pontos, notify=mudou)
        lendo = Property(bool, lambda s: s._lendo, notify=mudou)
        ocupado = Property(bool, lambda s: s._ocupado, notify=mudou)
        passo = Property(str, lambda s: s._passo, notify=mudou)
        registo = Property(str, lambda s: '\n'.join(s._log[-200:]), notify=mudou)
        erro = Property(str, lambda s: s._erro, notify=mudou)
        feito = Property(bool, lambda s: s._feito, notify=mudou)
        reiniciar = Property(bool, lambda s: s._reiniciar, notify=mudou)
        temTimeshift = Property(bool, lambda s: os.path.exists('/usr/bin/timeshift'), constant=True)
        tamanhoCasa = Property('double', lambda s: s._casa, notify=mudou)
        listaDestinos = Property('QVariantList', lambda s: s._destinos, notify=mudou)
        arquivoGuardado = Property(str, lambda s: s._arquivo, notify=mudou)
        medindo = Property(bool, lambda s: s._medindo, notify=mudou)

        def _medir_pontos(self):
            """Mede os pontos ainda sem tamanho, um de cada vez, num processo à parte."""
            if self._medindo:
                return
            falta = [p['nome'] for p in self._pontos if not p.get('medido')]
            if not falta:
                return
            self._medindo = True
            self.mudou.emit()
            p = QProcess(self)
            p.finished.connect(lambda *_: self._medido(p))
            p.start(sys.executable, [os.path.abspath(__file__), 'medir', falta[0]])

        def _medido(self, p):
            self._medindo = False
            self._pontos = pontos()
            self.mudou.emit()
            self._medir_pontos()

        @Slot()
        def prepararCopia(self):
            self._destinos = destinos()
            self._arquivo = ''
            self.mudou.emit()
            if self._casa < 0:
                p = QProcess(self)
                p.finished.connect(lambda *_: self._casaMedida(p))
                p.start(sys.executable, [os.path.abspath(__file__), 'casa'])

        def _casaMedida(self, p):
            try:
                self._casa = float(bytes(p.readAllStandardOutput()).decode().strip() or 0)
            except ValueError:
                self._casa = 0
            self.mudou.emit()

        @Slot(str)
        def montar(self, dispositivo):
            if not dispositivo.startswith('/dev/'):
                return
            p = QProcess(self)
            p.finished.connect(lambda *_: self.prepararCopia())
            p.start('udisksctl', ['mount', '-b', dispositivo])

        @Slot(str, str, bool, str)
        def exportar(self, nome, pasta, casa, senha):
            self._arquivo = ''
            self._correr(['exportar', nome, pasta, 'sim' if casa else 'nao', os.environ.get('USER') or ''], senha)

        @Slot()
        def ler(self):
            self._lendo = True
            self.mudou.emit()
            p = QProcess(self)
            p.finished.connect(lambda *_: self._lido(p))
            p.start(sys.executable, [os.path.abspath(__file__), 'lista'])

        def _lido(self, p):
            try:
                self._lista = json.loads(bytes(p.readAllStandardOutput()).decode() or '[]')
            except ValueError:
                self._lista = []
            self._pontos = pontos()
            self._lendo = False
            self.mudou.emit()
            self._medir_pontos()

        def _correr(self, args, entrada=None):
            if self._ocupado:
                return
            self._ocupado, self._erro, self._feito, self._log, self._passo = True, '', False, [], 'Pedindo autorização…'
            self.mudou.emit()
            p = QProcess(self)
            p.setProcessChannelMode(QProcess.ProcessChannelMode.MergedChannels)
            p.readyReadStandardOutput.connect(lambda: self._linhas(p))
            p.finished.connect(lambda codigo, *_: self._fim(codigo))
            p.start('pkexec', [AJUDANTE] + args)
            if entrada is not None:
                p.write((entrada + '\n').encode())
                p.closeWriteChannel()
            self._p = p

        def _linhas(self, p):
            for l in bytes(p.readAllStandardOutput()).decode(errors='replace').splitlines():
                l = l.strip()
                if not l:
                    continue
                if l.startswith('@passo '):
                    self._passo = l[7:]
                elif l.startswith('@erro '):
                    self._erro = l[6:]
                elif l.startswith('@arquivo '):
                    self._arquivo = l[9:]
                elif l == '@feito':
                    self._feito = True
                elif l == '@reiniciar':
                    self._reiniciar = True
                else:
                    self._log.append(l)
            self.mudou.emit()

        def _fim(self, codigo):
            self._ocupado = False
            if codigo in (126, 127) and not self._erro:
                self._erro = 'Cancelado: é preciso a senha de administrador.'
            elif codigo != 0 and not self._erro:
                self._erro = 'Não funcionou (código %d). Veja os detalhes.' % codigo
            self._passo = ''
            self.mudou.emit()
            self.ler()

        @Slot()
        def atualizar(self):
            self._correr(['sistema'])

        @Slot()
        def criarPonto(self):
            self._correr(['ponto', 'Criado em ' + datetime.datetime.now().strftime('%d/%m/%Y %H:%M')])

        @Slot(str)
        def restaurar(self, nome):
            self._correr(['restaurar', nome])

        @Slot(str)
        def apagar(self, nome):
            self._correr(['apagar', nome])

        @Slot()
        def reiniciarAgora(self):
            wl = os.environ.get('XDG_SESSION_TYPE') == 'wayland' or bool(os.environ.get('WAYLAND_DISPLAY'))
            subprocess.Popen(['carinaeos-wl-sessao' if wl else 'carinae-sessao', 'reiniciar'], start_new_session=True)

    return iniciar('carinaeos-atualizacoes', 'Atualizações', 'system-software-update',
                   os.path.join(AQUI, 'Main.qml'), {'atu': Atualizacoes})


if __name__ == '__main__':
    a = sys.argv[1:]
    if a and a[0] == 'verificar':
        sys.exit(verificar())
    if a and a[0] == 'lista':
        print(json.dumps(pendentes()))
        sys.exit(0)
    if len(a) == 2 and a[0] == 'medir':
        info = ler_info()
        info[a[1]] = medir(a[1])
        os.makedirs(os.path.dirname(INFO), exist_ok=True)
        with open(INFO + '.novo', 'w') as f:
            json.dump(info, f)
        os.replace(INFO + '.novo', INFO)
        sys.exit(0)
    if a and a[0] == 'casa':
        print(medir_casa())
        sys.exit(0)
    sys.exit(janela())
