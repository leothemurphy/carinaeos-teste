# CarinaeOS — Carinae Tube: aparece no leitor de música da Dock e responde às teclas multimédia (MPRIS).
# Usa o dbus-python com o ciclo do GLib (o Qt no Linux corre por cima do GLib, por isso os dois convivem).
import json

import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop

RAIZ = 'org.mpris.MediaPlayer2'
LEITOR = 'org.mpris.MediaPlayer2.Player'
PROPS = 'org.freedesktop.DBus.Properties'
CAMINHO = '/org/mpris/MediaPlayer2'


class Mpris(dbus.service.Object):
    def __init__(self, janela):
        DBusGMainLoop(set_as_default=True)
        self.janela = janela
        self.posicao_atual = 0.0
        self._ultimo = {}
        bus = dbus.SessionBus()
        self._nome = dbus.service.BusName('org.mpris.MediaPlayer2.carinaetube', bus)
        super().__init__(bus, CAMINHO)

    # ---- o que está a tocar --------------------------------------------------------------------------
    def _e(self):
        return self.janela.estado_tocar() or {}

    def _estado(self):
        e = self._e()
        if not e.get('tem'):
            return 'Stopped'
        return 'Playing' if e.get('tocar') else 'Paused'

    def _meta(self):
        e = self._e()
        m = {'mpris:trackid': dbus.ObjectPath('/org/carinaeos/tube/' + (''.join(
            c if c.isalnum() else '_' for c in (e.get('id') or 'nada'))))}
        if e.get('titulo'):
            m['xesam:title'] = dbus.String(e['titulo'])
        if e.get('artista'):
            m['xesam:artist'] = dbus.Array([dbus.String(e['artista'])], signature='s')
        if e.get('album'):
            m['xesam:album'] = dbus.String(e['album'])
        if e.get('capa'):
            m['mpris:artUrl'] = dbus.String(e['capa'])
        if e.get('duracao'):
            m['mpris:length'] = dbus.Int64(int(e['duracao'] * 1_000_000))
        return dbus.Dictionary(m, signature='sv')

    def _props_leitor(self):
        e = self._e()
        pos = e.get('posicao', 0) if not e.get('tocar') else max(self.posicao_atual, e.get('posicao', 0))
        return {
            'PlaybackStatus': dbus.String(self._estado()), 'LoopStatus': dbus.String('None'),
            'Rate': dbus.Double(1.0), 'Shuffle': dbus.Boolean(False), 'Metadata': self._meta(),
            'Volume': dbus.Double(1.0), 'Position': dbus.Int64(int(pos * 1_000_000)),
            'MinimumRate': dbus.Double(1.0), 'MaximumRate': dbus.Double(1.0),
            'CanGoNext': dbus.Boolean(True), 'CanGoPrevious': dbus.Boolean(True),
            'CanPlay': dbus.Boolean(True), 'CanPause': dbus.Boolean(True),
            'CanSeek': dbus.Boolean(True), 'CanControl': dbus.Boolean(True),
        }

    def _props_raiz(self):
        return {
            'CanQuit': dbus.Boolean(True), 'CanRaise': dbus.Boolean(True), 'HasTrackList': dbus.Boolean(False),
            'Identity': dbus.String('Carinae Tube'), 'DesktopEntry': dbus.String('carinaeos-tube'),
            'SupportedUriSchemes': dbus.Array([], signature='s'), 'SupportedMimeTypes': dbus.Array([], signature='s'),
        }

    def atualizar(self):
        """Avisa a Dock quando muda a música ou o tocar/pausa."""
        novo = {'PlaybackStatus': self._estado(), 'Metadata': json.dumps(dict(self._meta()), default=str)}
        mudou = {k: v for k, v in novo.items() if self._ultimo.get(k) != v}
        if not mudou:
            return
        self._ultimo = novo
        p = self._props_leitor()
        self.PropertiesChanged(LEITOR, {k: p[k] for k in mudou}, [])

    # ---- org.mpris.MediaPlayer2 ---------------------------------------------------------------------
    @dbus.service.method(RAIZ)
    def Raise(self):
        self.janela.showNormal()
        self.janela.raise_()
        self.janela.activateWindow()

    @dbus.service.method(RAIZ)
    def Quit(self):
        self.janela.close()

    # ---- org.mpris.MediaPlayer2.Player --------------------------------------------------------------
    @dbus.service.method(LEITOR)
    def PlayPause(self):
        self.janela.controlar('tocar-pausa')

    @dbus.service.method(LEITOR)
    def Play(self):
        self.janela.controlar('tocar')

    @dbus.service.method(LEITOR)
    def Pause(self):
        self.janela.controlar('pausa')

    @dbus.service.method(LEITOR)
    def Stop(self):
        self.janela.controlar('pausa')

    @dbus.service.method(LEITOR)
    def Next(self):
        self.janela.controlar('seguinte')

    @dbus.service.method(LEITOR)
    def Previous(self):
        self.janela.controlar('anterior')

    @dbus.service.method(LEITOR, in_signature='x')
    def Seek(self, desvio):
        e = self._e()
        self.janela.controlar('ir:%f' % (max(0, e.get('posicao', 0) + desvio / 1_000_000)))

    @dbus.service.method(LEITOR, in_signature='ox')
    def SetPosition(self, faixa, pos):
        self.janela.controlar('ir:%f' % (pos / 1_000_000))

    @dbus.service.method(LEITOR, in_signature='s')
    def OpenUri(self, uri):
        pass

    @dbus.service.signal(LEITOR, signature='x')
    def Seeked(self, pos):
        pass

    # ---- org.freedesktop.DBus.Properties -------------------------------------------------------------
    @dbus.service.method(PROPS, in_signature='ss', out_signature='v')
    def Get(self, interface, prop):
        return self.GetAll(interface)[prop]

    @dbus.service.method(PROPS, in_signature='s', out_signature='a{sv}')
    def GetAll(self, interface):
        if interface == RAIZ:
            return self._props_raiz()
        if interface == LEITOR:
            return self._props_leitor()
        return {}

    @dbus.service.method(PROPS, in_signature='ssv')
    def Set(self, interface, prop, valor):
        pass

    @dbus.service.signal(PROPS, signature='sa{sv}as')
    def PropertiesChanged(self, interface, mudados, invalidados):
        pass
