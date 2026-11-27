# CarinaeOS — Carinae Tube: trazer a sessão do Google/YouTube de um navegador onde já se entrou.
# O Google às vezes recusa entrar dentro de aplicações ("Este navegador ou esta aplicação podem não ser
# seguros"). Então entra-se no Chrome/Firefox, como sempre, e copiamos de lá só os cookies do Google e do
# YouTube (é o mesmo que o yt-dlp faz com --cookies-from-browser). Nada sai deste computador.
import glob
import hashlib
import os
import shutil
import sqlite3
import subprocess
import tempfile

CASA = os.path.expanduser('~')
DOMINIOS = ('google.com', 'youtube.com', 'google.pt', 'youtube-nocookie.com', 'youtu.be')

# (nome que se mostra, pasta do perfil, nome no porta-chaves)
CHROMIUMS = [
    ('Google Chrome', '~/.config/google-chrome', 'Chrome'),
    ('Google Chrome (beta)', '~/.config/google-chrome-beta', 'Chrome'),
    ('Chromium', '~/.config/chromium', 'Chromium'),
    ('Chromium (snap)', '~/snap/chromium/common/chromium', 'Chromium'),
    ('Brave', '~/.config/BraveSoftware/Brave-Browser', 'Brave'),
    ('Microsoft Edge', '~/.config/microsoft-edge', 'Microsoft Edge'),
    ('Vivaldi', '~/.config/vivaldi', 'Chrome'),
    ('Opera', '~/.config/opera', 'Chromium'),
]
FIREFOXES = [
    ('Firefox', '~/.mozilla/firefox'),
    ('Firefox (snap)', '~/snap/firefox/common/.mozilla/firefox'),
    ('Firefox (flatpak)', '~/.var/app/org.mozilla.firefox/.mozilla/firefox'),
    ('LibreWolf', '~/.librewolf'),
]


def _do_google(host):
    h = host.lstrip('.').lower()
    return any(h == d or h.endswith('.' + d) for d in DOMINIOS) or (h.startswith('google.') or '.google.' in h)


def encontrar():
    """Os navegadores (e perfis) deste computador que têm cookies."""
    r = []
    for nome, pasta, chave in CHROMIUMS:
        base = os.path.expanduser(pasta)
        for c in sorted(glob.glob(os.path.join(base, '*', 'Cookies')) + glob.glob(os.path.join(base, '*', 'Network', 'Cookies'))):
            perfil = os.path.basename(os.path.dirname(c if '/Network/' not in c else os.path.dirname(c)))
            if perfil in ('System Profile', 'Guest Profile'):
                continue
            r.append(dict(tipo='chromium', nome=nome + ('' if perfil == 'Default' else ' — ' + perfil),
                          caminho=c, chave=chave, mtime=os.path.getmtime(c)))
    for nome, pasta in FIREFOXES:
        base = os.path.expanduser(pasta)
        for c in sorted(glob.glob(os.path.join(base, '*', 'cookies.sqlite'))):
            perfil = os.path.basename(os.path.dirname(c)).split('.', 1)[-1]
            r.append(dict(tipo='firefox', nome='%s — %s' % (nome, perfil), caminho=c, mtime=os.path.getmtime(c)))
    # o mais usado recentemente primeiro; sem repetir o mesmo ficheiro (Cookies e Network/Cookies)
    vistos, unicos = set(), []
    for x in sorted(r, key=lambda x: -x['mtime']):
        k = os.path.realpath(x['caminho'])
        if k not in vistos:
            vistos.add(k)
            unicos.append(x)
    return unicos


def _copia(caminho):
    """Copia a base de dados (o navegador pode estar aberto e com ela trancada)."""
    pasta = tempfile.mkdtemp(prefix='carinae-tube-')
    destino = os.path.join(pasta, os.path.basename(caminho))
    shutil.copy2(caminho, destino)
    for extra in ('-wal', '-shm', '-journal'):
        if os.path.exists(caminho + extra):
            shutil.copy2(caminho + extra, destino + extra)
    return pasta, destino


# ---- Firefox (os cookies estão em claro) -------------------------------------------------------------
def _firefox(caminho):
    pasta, copia = _copia(caminho)
    try:
        con = sqlite3.connect('file:%s?mode=ro' % copia, uri=True)
        linhas = con.execute('SELECT host, name, value, path, expiry, isSecure, isHttpOnly, sameSite FROM moz_cookies').fetchall()
        con.close()
    finally:
        shutil.rmtree(pasta, ignore_errors=True)
    r = []
    for host, nome, valor, cam, exp, seg, http, ss in linhas:
        if not _do_google(host):
            continue
        exp = int(exp or 0)
        if exp > 10 ** 11:   # algumas versões guardam em milissegundos
            exp //= 1000
        r.append(dict(dominio=host, nome=nome, valor=valor, caminho=cam or '/', expira=exp, seguro=bool(seg),
                      http=bool(http), samesite={0: 'none', 1: 'lax', 2: 'strict'}.get(ss, 'lax')))
    return r


# ---- Chrome / Chromium / Brave… (os cookies estão cifrados) -------------------------------------------
def _senhas_portachaves(app):
    """As senhas possíveis da cifra dos cookies (porta-chaves do GNOME, KWallet, ou a 'peanuts' sem porta-chaves)."""
    senhas = []
    # libsecret (GNOME Keyring / KeePassXC / o que estiver a servir o porta-chaves)
    for args in (['secret-tool', 'lookup', 'application', app.lower()],
                 ['secret-tool', 'lookup', 'xdg:schema', 'chrome_libsecret_os_crypt_password_v2', 'application', app.lower()],
                 ['secret-tool', 'lookup', 'xdg:schema', 'chrome_libsecret_os_crypt_password_v1', 'application', app.lower()]):
        try:
            s = subprocess.run(args, capture_output=True, text=True, timeout=10).stdout.strip()
            if s and s not in senhas:
                senhas.append(s)
        except Exception:
            pass
    if not senhas:
        try:
            import gi
            gi.require_version('Secret', '1')
            from gi.repository import Secret
            for esquema in ('chrome_libsecret_os_crypt_password_v2', 'chrome_libsecret_os_crypt_password_v1'):
                sch = Secret.Schema.new(esquema, Secret.SchemaFlags.DONT_MATCH_NAME,
                                        {'application': Secret.SchemaAttributeType.STRING})
                s = Secret.password_lookup_sync(sch, {'application': app.lower()}, None)
                if s and s not in senhas:
                    senhas.append(s)
        except Exception:
            pass
    # KWallet (se o navegador foi usado no Plasma)
    for kw in ('kwallet-query', 'kwallet6-query', 'kwallet5-query'):
        if shutil.which(kw):
            for pasta_kw in ('%s Keys' % app, 'Chrome Keys', 'Chromium Keys'):
                try:
                    s = subprocess.run([kw, '-r', '%s Safe Storage' % app, '-f', pasta_kw, 'kdewallet'],
                                       capture_output=True, text=True, timeout=10).stdout.strip()
                    if s and 'failed' not in s.lower() and s not in senhas:
                        senhas.append(s)
                except Exception:
                    pass
            break
    return senhas


def _chave(senha):
    return hashlib.pbkdf2_hmac('sha1', senha.encode(), b'saltysalt', 1, 16)


def _aes_cbc(chave, dados):
    iv = b' ' * 16
    try:
        from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes
        d = Cipher(algorithms.AES(chave), modes.CBC(iv)).decryptor()
        return d.update(dados) + d.finalize()
    except ImportError:
        r = subprocess.run(['openssl', 'enc', '-d', '-aes-128-cbc', '-nopad', '-K', chave.hex(), '-iv', iv.hex()],
                           input=dados, capture_output=True, timeout=10)
        if r.returncode != 0:
            raise ValueError('openssl falhou')
        return r.stdout


def _decifrar(valor_cifrado, chaves, com_hash):
    """Devolve o texto do cookie, ou None se nenhuma chave servir."""
    if not valor_cifrado:
        return ''
    prefixo, corpo = valor_cifrado[:3], valor_cifrado[3:]
    if prefixo not in (b'v10', b'v11') or not corpo or len(corpo) % 16:
        return None
    for ch in (chaves['v10'] if prefixo == b'v10' else chaves['v11']) + chaves['v10']:
        try:
            p = _aes_cbc(ch, corpo)
        except Exception:
            continue
        n = p[-1] if p else 0
        if not 1 <= n <= 16 or p[-n:] != bytes([n]) * n:
            continue
        p = p[:-n]
        if com_hash:
            p = p[32:]   # a partir do Chrome 130: 32 bytes com o hash do domínio antes do valor
        try:
            return p.decode('utf-8')
        except UnicodeDecodeError:
            continue
    return None


def _chromium(caminho, app):
    pasta, copia = _copia(caminho)
    try:
        con = sqlite3.connect('file:%s?mode=ro' % copia, uri=True)
        try:
            versao = int(con.execute("SELECT value FROM meta WHERE key='version'").fetchone()[0])
        except Exception:
            versao = 0
        linhas = con.execute('SELECT host_key, name, value, encrypted_value, path, expires_utc, is_secure, '
                             'is_httponly, samesite FROM cookies').fetchall()
        con.close()
    finally:
        shutil.rmtree(pasta, ignore_errors=True)
    linhas = [l for l in linhas if _do_google(l[0])]
    if not linhas:
        return [], ''
    senhas = _senhas_portachaves(app)
    chaves = {'v10': [_chave('peanuts'), _chave('')], 'v11': [_chave(s) for s in senhas] + [_chave('')]}
    r, falhas = [], 0
    for host, nome, valor, cifrado, cam, exp, seg, http, ss in linhas:
        if not valor:
            valor = _decifrar(bytes(cifrado or b''), chaves, versao >= 24)
            if valor is None:
                falhas += 1
                continue
        # o Chrome conta o tempo em microssegundos desde 1601
        exp = int(exp or 0)
        exp = (exp // 1_000_000 - 11_644_473_600) if exp else 0
        r.append(dict(dominio=host, nome=nome, valor=valor, caminho=cam or '/', expira=max(0, exp), seguro=bool(seg),
                      http=bool(http), samesite={-1: 'lax', 0: 'none', 1: 'lax', 2: 'strict'}.get(ss, 'lax')))
    aviso = ''
    if falhas and not r:
        aviso = ('Não consegui abrir os cookies do %s (estão fechados com o porta-chaves). Abra o %s uma vez nesta '
                 'sessão e tente de novo, ou use o Firefox.' % (app, app))
    elif falhas:
        aviso = '%d cookies não abriram' % falhas
    return r, aviso


def ler(fonte):
    """(cookies, aviso). Cada cookie: dominio, nome, valor, caminho, expira (unix), seguro, http, samesite."""
    if fonte['tipo'] == 'firefox':
        c = _firefox(fonte['caminho'])
        return c, ''
    return _chromium(fonte['caminho'], fonte.get('chave', 'Chrome'))


def tem_sessao(cookies):
    """Há sessão do Google? (os cookies que só existem depois de entrar)"""
    nomes = {c['nome'] for c in cookies}
    return bool(nomes & {'SAPISID', '__Secure-3PSID', 'SID', '__Secure-1PSID', 'LOGIN_INFO'})
