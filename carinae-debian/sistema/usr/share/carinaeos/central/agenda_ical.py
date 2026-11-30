# CarinaeOS — calendários pelo endereço iCal (Google, iCloud, Outlook, feriados…) na agenda da barra.
# Na sessão CarinaeOS a agenda do relógio é a da Aurora (~/.config/carinaeos/agenda.json), não o Akonadi.
# Cada calendário fica em ~/.config/carinaeos/calendarios.json; os eventos dele entram na agenda com
# "fonte" = o id do calendário, e a cada sincronização são substituídos (os eventos que o utilizador
# criou à mão nunca são tocados). Só leitura: o calendário original nunca é alterado.
#   python3 central.py --sincronizar     (o temporizador carinaeos-agenda-ical.timer corre isto)
import datetime as dt
import json
import os
import re
import time
import urllib.request

HOME = os.path.expanduser('~')
PASTA = os.path.join(HOME, '.config', 'carinaeos')
AGENDA = os.path.join(PASTA, 'agenda.json')
LISTA = os.path.join(PASTA, 'calendarios.json')
SYSTEMD = os.path.join(HOME, '.config', 'systemd', 'user')
PREFIXO = 'ical-'
SHELL_JSON = os.path.join(HOME, '.config', 'carinaeos-shell.json')
# cores dos calendários (o ponto no calendário da barra e a risca de cada evento); a dos eventos feitos à mão é o âmbar
CORES = ['#4fc3f7', '#81c784', '#ff6f91', '#ba68c8', '#ffd54f', '#ff8a65', '#4db6ac', '#9575cd']
REPETIR = {'DAILY': 'diario', 'WEEKLY': 'semanal', 'MONTHLY': 'mensal', 'YEARLY': 'anual'}


# ---- guardar --------------------------------------------------------------------------------
def _ler_json(f, padrao):
    try:
        with open(f, encoding='utf-8') as x:
            return json.load(x)
    except (OSError, ValueError):
        return padrao


def _gravar_json(f, d):
    os.makedirs(os.path.dirname(f), exist_ok=True)
    tmp = f + '.tmp'
    with open(tmp, 'w', encoding='utf-8') as x:
        json.dump(d, x, ensure_ascii=False, indent=1)
    os.replace(tmp, f)


def lista():
    return _ler_json(LISTA, [])


# ---- ler o .ics -------------------------------------------------------------------------------
def _texto(v):
    return v.replace('\\n', '\n').replace('\\N', '\n').replace('\\,', ',').replace('\\;', ';').replace('\\\\', '\\').strip()


def _linhas(ics):
    """As linhas do iCalendar já desdobradas (uma linha longa pode vir partida, a continuação começa por espaço)."""
    out = []
    for l in ics.replace('\r\n', '\n').replace('\r', '\n').split('\n'):
        if l[:1] in (' ', '\t') and out:
            out[-1] += l[1:]
        elif l:
            out.append(l)
    return out


def _prop(linha):
    """'DTSTART;TZID=Europe/Lisbon:20261201T090000' -> ('DTSTART', {'TZID': 'Europe/Lisbon'}, '20261201T090000')"""
    m = re.match(r'([^:;]+)((?:;[^:]*)?):(.*)', linha)
    if not m:
        return '', {}, ''
    params = {}
    for p in m.group(2).split(';')[1:]:
        if '=' in p:
            k, v = p.split('=', 1)
            params[k.upper()] = v.strip('"')
    return m.group(1).upper(), params, m.group(3)


def _quando(valor, params):
    """-> (data local 'AAAA-MM-DD', hora local 'HH:MM' ou '' para o dia todo), ou None."""
    valor = valor.strip()
    try:
        if params.get('VALUE') == 'DATE' or re.fullmatch(r'\d{8}', valor):
            d = dt.datetime.strptime(valor[:8], '%Y%m%d')
            return d.strftime('%Y-%m-%d'), ''
        d = dt.datetime.strptime(valor[:15], '%Y%m%dT%H%M%S')
    except ValueError:
        return None
    if valor.endswith('Z'):
        d = d.replace(tzinfo=dt.timezone.utc).astimezone()
    elif params.get('TZID'):
        try:
            from zoneinfo import ZoneInfo
            d = d.replace(tzinfo=ZoneInfo(params['TZID'])).astimezone()
        except Exception:
            pass        # fuso desconhecido (ex.: nomes do Outlook): fica a hora como vem
    return d.strftime('%Y-%m-%d'), d.strftime('%H:%M')


def _antecedencia(trigger):
    """TRIGGER:-PT15M -> 15 (minutos antes); -P1D -> 1440. None se não se perceber."""
    m = re.fullmatch(r'-?P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?', trigger.strip())
    if not m or not any(m.groups()):
        return None
    w, d, h, mi, _ = (int(x or 0) for x in m.groups())
    return ((w * 7 + d) * 24 + h) * 60 + mi


def eventos_do_ics(ics, fonte):
    hoje = dt.date.today()
    desde, ate = hoje - dt.timedelta(days=14), hoje + dt.timedelta(days=400)
    r, ev, alarme, dentro_alarme = [], None, None, False
    for linha in _linhas(ics):
        nome, params, valor = _prop(linha)
        if nome == 'BEGIN' and valor.upper() == 'VEVENT':
            ev, alarme = {}, None
        elif nome == 'BEGIN' and valor.upper() == 'VALARM':
            dentro_alarme = True
        elif nome == 'END' and valor.upper() == 'VALARM':
            dentro_alarme = False
        elif ev is not None and dentro_alarme and nome == 'TRIGGER' and alarme is None:
            alarme = _antecedencia(valor)
        elif nome == 'END' and valor.upper() == 'VEVENT' and ev is not None:
            ev['_alarme'] = alarme
            x = _converter(ev, fonte, desde, ate)
            if x:
                r.append(x)
            ev = None
        elif ev is not None and not dentro_alarme:
            ev.setdefault(nome, (params, valor))
        if len(r) >= 3000:
            break
    return r


def _converter(ev, fonte, desde, ate):
    # RECURRENCE-ID = exceção de uma série (a série já entra); cancelados não entram
    if 'RECURRENCE-ID' in ev or 'DTSTART' not in ev or ev.get('STATUS', ({}, ''))[1].upper() == 'CANCELLED':
        return None
    q = _quando(ev['DTSTART'][1], ev['DTSTART'][0])
    if not q:
        return None
    data, hora = q
    repetir = ''
    if 'RRULE' in ev:
        regra = dict(p.split('=', 1) for p in ev['RRULE'][1].upper().split(';') if '=' in p)
        repetir = REPETIR.get(regra.get('FREQ', ''), '')
        fim = regra.get('UNTIL')
        if fim and fim[:8].isdigit() and dt.datetime.strptime(fim[:8], '%Y%m%d').date() < desde:
            repetir = ''            # a série já acabou: conta só como o primeiro dia (e cai fora do intervalo)
    d = dt.datetime.strptime(data, '%Y-%m-%d').date()
    if not repetir and not (desde <= d <= ate):
        return None
    if repetir and d > ate:
        return None
    uid = ev.get('UID', ({}, ''))[1] or ('%s-%s' % (data, ev.get('SUMMARY', ({}, ''))[1]))
    alarme = ev.get('_alarme')
    return dict(id='%s%s-%s' % (PREFIXO, fonte, re.sub(r'[^A-Za-z0-9]', '', uid)[-40:] + data.replace('-', '')),
                titulo=_texto(ev.get('SUMMARY', ({}, 'Sem título'))[1]) or 'Sem título',
                data=data, hora=hora, repetir=repetir,
                nota=_texto(ev.get('LOCATION', ({}, ''))[1] or ev.get('DESCRIPTION', ({}, ''))[1])[:400],
                aviso=alarme or 0,
                # só lembra o que no calendário original tinha lembrete (um calendário de feriados não toca)
                lembrete=alarme is not None,
                fonte=fonte)


# ---- baixar e juntar à agenda ------------------------------------------------------------------
def baixar(url):
    url = url.strip()
    if url.lower().startswith('webcal://'):
        url = 'https://' + url[9:]
    if not re.match(r'https?://', url, re.I):
        raise ValueError('o endereço tem de começar por https:// ou webcal://')
    pedido = urllib.request.Request(url, headers={'User-Agent': 'CarinaeOS-Agenda/1.0'})
    with urllib.request.urlopen(pedido, timeout=40) as r:
        dados = r.read(30 * 1024 * 1024)
    texto = dados.decode('utf-8', errors='replace')
    if 'BEGIN:VCALENDAR' not in texto.upper():
        raise ValueError('esse endereço não é de um calendário (iCal)')
    return texto


def avisar_aurora(chave):
    """A Aurora vigia o carinaeos-shell.json: uma marca nova faz a barra reagir na hora
    (agendaMudou: relê a agenda; abrirAgenda: abre o calendário do relógio)."""
    # também a sessão Wayland (aurora-wl), que vigia o carinaeos-shell-wl.json
    for p in (SHELL_JSON, SHELL_JSON[:-len('.json')] + '-wl.json'):
        if p != SHELL_JSON and not os.path.exists(p):
            continue
        d = _ler_json(p, {})
        if not isinstance(d, dict):
            continue
        d[chave] = int(time.time() * 1000)
        tmp = p + '.tmp'
        with open(tmp, 'w', encoding='utf-8') as x:
            json.dump(d, x, ensure_ascii=False)
        os.replace(tmp, p)


def _juntar(fonte, novos):
    ag = _ler_json(AGENDA, {})
    eventos = [e for e in ag.get('eventos', []) if e.get('fonte') != fonte]
    ag['eventos'] = eventos + novos
    ag.setdefault('lidos', {})
    ag.setdefault('adiados', {})
    _gravar_json(AGENDA, ag)
    try:
        avisar_aurora('agendaMudou')
    except OSError:
        pass          # sem Aurora/sem ficheiro: a barra relê na mesma em 20 s


def definir_cor(ident, cor):
    cals = lista()
    for c in cals:
        if c['id'] == ident:
            c['cor'] = cor
    _gravar_json(LISTA, cals)
    ag = _ler_json(AGENDA, {})
    for e in ag.get('eventos', []):
        if e.get('fonte') == ident:
            e['cor'] = cor
    _gravar_json(AGENDA, ag)
    avisar_aurora('agendaMudou')


def sincronizar(cal):
    novos = eventos_do_ics(baixar(cal['url']), cal['id'])
    if not cal.get('cor'):          # calendários de antes das cores ganham uma
        cal['cor'] = CORES[sum(map(ord, cal['id'])) % len(CORES)]
    for e in novos:
        if cal.get('cor'):
            e['cor'] = cal['cor']
    _juntar(cal['id'], novos)
    cal['ultima'] = int(time.time())
    cal['eventos'] = len(novos)
    return len(novos)


def adicionar(url, nome):
    cals = lista()
    ident = re.sub(r'[^a-z0-9]', '', (nome or 'calendario').lower())[:20] or 'calendario'
    base, n = ident, 2
    while any(c['id'] == ident for c in cals):
        ident, n = '%s%d' % (base, n), n + 1
    usadas = [c.get('cor') for c in cals]
    cor = next((x for x in CORES if x not in usadas), CORES[len(cals) % len(CORES)])
    cal = dict(id=ident, nome=nome or 'Calendário', url=url.strip(), cor=cor)
    total = sincronizar(cal)          # só fica na lista se o endereço funcionar
    cals.append(cal)
    _gravar_json(LISTA, cals)
    ligar_temporizador()
    return total


def remover(ident):
    cals = [c for c in lista() if c['id'] != ident]
    _gravar_json(LISTA, cals)
    _juntar(ident, [])
    if not cals:
        os.system('systemctl --user disable --now carinaeos-agenda-ical.timer >/dev/null 2>&1')


def sincronizar_todos():
    cals, erros = lista(), []
    for c in cals:
        try:
            sincronizar(c)
        except Exception as e:      # sem internet: fica o que já lá estava
            erros.append('%s: %s' % (c.get('nome'), e))
    _gravar_json(LISTA, cals)
    return erros


def ligar_temporizador():
    """De 30 em 30 minutos (e 2 min depois de entrar) os calendários são relidos."""
    os.makedirs(SYSTEMD, exist_ok=True)
    central = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'central.py')
    with open(os.path.join(SYSTEMD, 'carinaeos-agenda-ical.service'), 'w', encoding='utf-8') as f:
        f.write('[Unit]\nDescription=CarinaeOS: calendários iCal na agenda da barra\n\n'
                '[Service]\nType=oneshot\nExecStart=/usr/bin/python3 %s --sincronizar\n' % central)
    with open(os.path.join(SYSTEMD, 'carinaeos-agenda-ical.timer'), 'w', encoding='utf-8') as f:
        f.write('[Unit]\nDescription=CarinaeOS: reler os calendários iCal\n\n'
                '[Timer]\nOnStartupSec=2min\nOnUnitActiveSec=30min\nPersistent=true\n\n'
                '[Install]\nWantedBy=timers.target\n')
    os.system('systemctl --user daemon-reload >/dev/null 2>&1; '
              'systemctl --user enable --now carinaeos-agenda-ical.timer >/dev/null 2>&1')
