# CarinaeOS - as opções do ambiente (Aurora) que os aplicativos mudam: Alt+Tab, canto, clique na mesa,
# papel de parede, marcas da agenda…
# A sessão X11 lê ~/.config/carinaeos-shell.json; a sessão Wayland (aurora-wl) lê ~/.config/carinaeos-shell-wl.json.
# Quem muda uma opção grava-a nos dois, para valer na sessão em que se está e na outra.
import json
import os

HOME = os.path.expanduser('~')
X11 = os.path.join(HOME, '.config', 'carinaeos-shell.json')
WL = os.path.join(HOME, '.config', 'carinaeos-shell-wl.json')


def wayland():
    return os.environ.get('XDG_SESSION_TYPE') == 'wayland' or bool(os.environ.get('WAYLAND_DISPLAY'))


def _ler(p):
    try:
        with open(p, encoding='utf-8') as f:
            d = json.load(f)
        return d if isinstance(d, dict) else {}
    except (OSError, ValueError):
        return {}


def _gravar(p, d):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    tmp = p + '.tmp'
    with open(tmp, 'w', encoding='utf-8') as f:
        json.dump(d, f, ensure_ascii=False, indent=1)
    os.replace(tmp, p)


def ficheiros():
    """Os ficheiros a atualizar: o da sessão X11 sempre; o da Wayland se existir ou se estamos nela."""
    r = [X11]
    if os.path.exists(WL) or wayland():
        r.append(WL)
    return r


def atualizar(**valores):
    for p in ficheiros():
        d = _ler(p)
        d.update(valores)
        _gravar(p, d)


def ler():
    """As opções da sessão em que se está."""
    return _ler(WL if wayland() and os.path.exists(WL) else X11)
