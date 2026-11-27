// carinae-bloqueio-wl — o ecrã de bloqueio do CarinaeOS para a sessão Wayland.
//
// O mesmo ecrã de hoje (Ecra.qml: relógio, foto, senha) e a mesma senha pelo PAM. O que muda é quem
// guarda o ecrã: em vez de agarrar o teclado e o rato no X11, pede à Gravidade-wl um bloqueio pelo nosso
// protocolo carinae-lock-v1. A Gravidade-wl tapa logo tudo e só dá o teclado e o rato a estas janelas;
// só desbloqueia quando este programa lho pedir, depois de o PAM aceitar a senha.
// Se este programa cair, o ecrã CONTINUA bloqueado e a Gravidade-wl lança-o outra vez.
// Sai com 0 só depois de desbloquear. SPDX-License-Identifier: GPL-2.0-or-later
#include <QDir>
#include <QEvent>
#include <QFile>
#include <QGuiApplication>
#include <QHash>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPlatformSurfaceEvent>
#include <QPointer>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickWindow>
#include <QScreen>
#include <QStandardPaths>
#include <QTextStream>
#include <QUrl>
#include <qpa/qplatformnativeinterface.h>

#include <security/pam_appl.h>
#include <pwd.h>
#include <unistd.h>

#include <cstdlib>
#include <cstring>
#include <thread>

#include <wayland-client.h>
#include "carinae-lock-v1-client-protocol.h"

// ---- a senha (PAM), como no carinae-bloqueio de hoje --------------------------------------------
struct DadosPam { QByteArray senha; };

static int conversa(int n, const struct pam_message **msg, struct pam_response **resp, void *dados) {
    auto *d = static_cast<DadosPam *>(dados);
    auto *r = static_cast<pam_response *>(calloc(n, sizeof(pam_response)));
    if (!r) return PAM_BUF_ERR;
    for (int i = 0; i < n; ++i) {
        if (msg[i]->msg_style == PAM_PROMPT_ECHO_OFF || msg[i]->msg_style == PAM_PROMPT_ECHO_ON)
            r[i].resp = strdup(d->senha.constData());
    }
    *resp = r;
    return PAM_SUCCESS;
}

// ---- a ligação à Gravidade-wl (carinae-lock-v1) --------------------------------------------------
class Guarda : public QObject {
    Q_OBJECT
public:
    bool ligar() {
        QPlatformNativeInterface *ni = QGuiApplication::platformNativeInterface();
        m_display = ni ? static_cast<wl_display *>(ni->nativeResourceForIntegration("wl_display")) : nullptr;
        if (!m_display) return false;
        static const wl_registry_listener ouvirRegisto = {&Guarda::global, &Guarda::globalSaiu};
        wl_registry *reg = wl_display_get_registry(m_display);
        wl_registry_add_listener(reg, &ouvirRegisto, this);
        wl_display_roundtrip(m_display);
        if (!m_gestor) return false;
        static const carinae_lock_v1_listener ouvirBloqueio = {&Guarda::bloqueado, &Guarda::recusado};
        m_bloqueio = carinae_lock_manager_v1_lock(m_gestor);
        carinae_lock_v1_add_listener(m_bloqueio, &ouvirBloqueio, this);
        wl_display_roundtrip(m_display);       // chega "locked" (ou "finished")
        return true;
    }
    bool recusadoJa() const { return m_recusado; }
    bool bloqueadoJa() const { return m_bloqueado; }

    // cada janela do ecrã de bloqueio fica uma superfície de bloqueio antes de aparecer
    bool eventFilter(QObject *obj, QEvent *ev) override {
        if (!obj->isWindowType()) return false;
        auto *w = static_cast<QWindow *>(obj);
        if (ev->type() == QEvent::Show || ev->type() == QEvent::Expose) garantir(w);
        else if (ev->type() == QEvent::Hide) largar(w);
        else if (ev->type() == QEvent::PlatformSurface
                 && static_cast<QPlatformSurfaceEvent *>(ev)->surfaceEventType() == QPlatformSurfaceEvent::SurfaceAboutToBeDestroyed)
            largar(w);
        return false;
    }

    void desbloquear() {
        if (!m_bloqueio) return;
        for (auto it = m_sup.begin(); it != m_sup.end(); ++it)
            if (it->objeto) carinae_lock_surface_v1_destroy(it->objeto);
        m_sup.clear();
        carinae_lock_v1_unlock_and_destroy(m_bloqueio);
        m_bloqueio = nullptr;
        wl_display_roundtrip(m_display);
    }

Q_SIGNALS:
    void pronto();       // o ecrã está tapado: o teclado é nosso

private:
    struct Sup { wl_surface *superficie = nullptr; carinae_lock_surface_v1 *objeto = nullptr; QPoint pos{-1, -1}; };

    void garantir(QWindow *w) {
        if (!m_bloqueio || !w->isTopLevel()) return;
        QPlatformNativeInterface *ni = QGuiApplication::platformNativeInterface();
        auto *s = static_cast<wl_surface *>(ni ? ni->nativeResourceForWindow("surface", w) : nullptr);
        if (!s) return;
        Sup &x = m_sup[w];
        if (x.objeto && x.superficie != s) { carinae_lock_surface_v1_destroy(x.objeto); x.objeto = nullptr; }
        if (!x.objeto) {
            x.superficie = s;
            x.objeto = carinae_lock_v1_get_lock_surface(m_bloqueio, s);
            x.pos = QPoint(-1, -1);
            connect(w, &QWindow::xChanged, this, [this, w] { posicao(w); }, Qt::UniqueConnection);
            connect(w, &QWindow::yChanged, this, [this, w] { posicao(w); }, Qt::UniqueConnection);
        }
        posicao(w);
    }
    void posicao(QWindow *w) {
        auto it = m_sup.find(w);
        if (it == m_sup.end() || !it->objeto) return;
        const QPoint p = w->geometry().topLeft();
        if (p == it->pos) return;
        it->pos = p;
        carinae_lock_surface_v1_set_position(it->objeto, p.x(), p.y());
        wl_display_flush(m_display);
    }
    void largar(QWindow *w) {
        auto it = m_sup.find(w);
        if (it == m_sup.end()) return;
        if (it->objeto) carinae_lock_surface_v1_destroy(it->objeto);
        m_sup.erase(it);
        wl_display_flush(m_display);
    }

    static void global(void *dados, wl_registry *r, uint32_t nome, const char *interface, uint32_t) {
        auto *g = static_cast<Guarda *>(dados);
        if (std::strcmp(interface, carinae_lock_manager_v1_interface.name) == 0 && !g->m_gestor)
            g->m_gestor = static_cast<carinae_lock_manager_v1 *>(wl_registry_bind(r, nome, &carinae_lock_manager_v1_interface, 1));
    }
    static void globalSaiu(void *, wl_registry *, uint32_t) {}
    static void bloqueado(void *dados, carinae_lock_v1 *) {
        auto *g = static_cast<Guarda *>(dados);
        g->m_bloqueado = true;
        Q_EMIT g->pronto();
    }
    static void recusado(void *dados, carinae_lock_v1 *) { static_cast<Guarda *>(dados)->m_recusado = true; }

    wl_display *m_display = nullptr;
    carinae_lock_manager_v1 *m_gestor = nullptr;
    carinae_lock_v1 *m_bloqueio = nullptr;
    bool m_bloqueado = false, m_recusado = false;
    QHash<QWindow *, Sup> m_sup;
};

// ---- o que o Ecra.qml usa (igual ao carinae-bloqueio de hoje) -----------------------------------
class Bloqueio : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString nome MEMBER m_nome CONSTANT)
    Q_PROPERTY(QString login MEMBER m_login CONSTANT)
    Q_PROPERTY(QUrl avatar MEMBER m_avatar CONSTANT)
    Q_PROPERTY(QUrl papel MEMBER m_papel CONSTANT)
    Q_PROPERTY(bool ocupado READ ocupado NOTIFY ocupadoMudou)
    Q_PROPERTY(bool teclado READ teclado NOTIFY tecladoMudou)
public:
    explicit Bloqueio(Guarda *guarda) : m_guarda(guarda) {
        const passwd *pw = getpwuid(getuid());
        m_login = pw ? QString::fromLocal8Bit(pw->pw_name) : qEnvironmentVariable("USER");
        if (pw && pw->pw_gecos) m_nome = QString::fromLocal8Bit(pw->pw_gecos).section(QLatin1Char(','), 0, 0).trimmed();
        if (m_nome.isEmpty()) m_nome = m_login;
        const QString casa = QDir::homePath();
        for (const QString &f : {casa + "/.face.icon", casa + "/.face", "/var/lib/AccountsService/icons/" + m_login})
            if (QFile::exists(f)) { m_avatar = QUrl::fromLocalFile(f); break; }
        // o papel de parede da sessão Wayland (a configuração dela é à parte; senão, a de hoje)
        const QString cfgPasta = QStandardPaths::writableLocation(QStandardPaths::ConfigLocation);
        for (const QString &nomeCfg : {QStringLiteral("/carinaeos-shell-wl.json"), QStringLiteral("/carinaeos-shell.json")}) {
            QFile cfg(cfgPasta + nomeCfg);
            if (!cfg.open(QIODevice::ReadOnly)) continue;
            const QString p = QJsonDocument::fromJson(cfg.readAll()).object().value("papel").toString();
            if (!p.isEmpty() && QFile::exists(p)) { m_papel = QUrl::fromLocalFile(p); break; }
        }
    }
    bool ocupado() const { return m_ocupado; }
    bool teclado() const { return m_teclado; }
    void setTeclado(bool t) { if (t != m_teclado) { m_teclado = t; Q_EMIT tecladoMudou(); } }

    Q_INVOKABLE void desbloquear(const QString &senha) {
        if (m_ocupado) return;
        m_ocupado = true;
        Q_EMIT ocupadoMudou();
        QPointer<Bloqueio> eu(this);
        const QByteArray login = m_login.toLocal8Bit();
        QByteArray s = senha.toUtf8();
        std::thread([eu, login, s]() mutable {
            DadosPam d{s};
            pam_conv conv{conversa, &d};
            pam_handle_t *h = nullptr;
            int r = pam_start("carinae-bloqueio", login.constData(), &conv, &h);
            if (r == PAM_SUCCESS) r = pam_authenticate(h, 0);
            if (r == PAM_SUCCESS) r = pam_acct_mgmt(h, 0);
            if (r == PAM_SUCCESS) pam_setcred(h, PAM_REFRESH_CRED);
            if (h) pam_end(h, r);
            d.senha.fill('\0');
            s.fill('\0');
            const bool ok = (r == PAM_SUCCESS);
            QMetaObject::invokeMethod(qApp, [eu, ok]() {
                if (!eu) return;
                if (ok) {
                    // só agora a Gravidade-wl desbloqueia
                    eu->m_guarda->desbloquear();
                    QCoreApplication::exit(0);
                    return;
                }
                eu->m_ocupado = false;
                Q_EMIT eu->ocupadoMudou();
                Q_EMIT eu->errou();
            }, Qt::QueuedConnection);
        }).detach();
    }
Q_SIGNALS:
    void ocupadoMudou();
    void tecladoMudou();
    void errou();
private:
    Guarda *m_guarda;
    QString m_nome, m_login;
    QUrl m_avatar, m_papel;
    bool m_ocupado = false, m_teclado = false;
};

int main(int argc, char **argv) {
    qputenv("QT_QPA_PLATFORM", "wayland");
    qputenv("QT_WAYLAND_DISABLE_FIXED_POSITIONS", "1");    // cada janela no seu monitor
    qunsetenv("DISPLAY");
    QGuiApplication app(argc, argv);
    app.setApplicationName("carinae-bloqueio-wl");
    app.setDesktopFileName("carinae-bloqueio-wl");
    app.setQuitOnLastWindowClosed(false);

    Guarda guarda;
    if (!guarda.ligar()) {
        QTextStream(stderr) << "carinae-bloqueio-wl: esta sessão não é a Gravidade-wl (falta o carinae_lock_manager_v1)\n";
        return 4;
    }
    if (guarda.recusadoJa()) {
        QTextStream(stderr) << "carinae-bloqueio-wl: já há um ecrã de bloqueio a correr\n";
        return 3;
    }
    app.installEventFilter(&guarda);

    Bloqueio b(&guarda);
    if (guarda.bloqueadoJa()) b.setTeclado(true);
    QObject::connect(&guarda, &Guarda::pronto, &app, [&b] { b.setTeclado(true); });

    QQmlEngine motor;
    motor.rootContext()->setContextProperty("bloqueio", &b);
    QQmlComponent comp(&motor, QUrl("qrc:/bloqueio/Ecra.qml"));
    if (comp.isError()) { qWarning() << comp.errors(); return 2; }

    QList<QQuickWindow *> janelas;
    QQuickWindow *principal = nullptr;
    // o monitor com o campo da senha: o escolhido nas Telas (ecra-principal-wl) ou, sem escolha, o maior.
    // No Wayland o "primeiro" monitor pode ser um pequeno (ou um fantasma da placa): era aí que o campo ia.
    QScreen *escolhido = nullptr;
    {
        QFile f(QDir::homePath() + QStringLiteral("/.config/carinaeos/ecra-principal-wl"));
        if (f.open(QIODevice::ReadOnly)) {
            const QString nome = QString::fromUtf8(f.readAll()).trimmed();
            for (QScreen *s : QGuiApplication::screens()) if (s->name() == nome) escolhido = s;
        }
        if (!escolhido)
            for (QScreen *s : QGuiApplication::screens())
                if (!escolhido || qint64(s->size().width()) * s->size().height()
                                      > qint64(escolhido->size().width()) * escolhido->size().height())
                    escolhido = s;
    }
    auto criar = [&](QScreen *s) {
        const bool pri = (s == escolhido) || (!escolhido && !principal);
        QObject *o = comp.createWithInitialProperties({{"ecra", QVariant::fromValue(s)}, {"principal", pri}});
        auto *w = qobject_cast<QQuickWindow *>(o);
        if (!w) { qWarning() << comp.errors(); delete o; return; }
        w->setScreen(s);
        w->setGeometry(s->geometry());
        w->show();
        janelas << w;
        if (pri && !principal) principal = w;
    };
    // o principal primeiro: é a ele que a Gravidade-wl dá o teclado
    if (escolhido) criar(escolhido);
    for (QScreen *s : QGuiApplication::screens()) if (s != escolhido) criar(s);
    if (!principal) return 2;
    QObject::connect(&app, &QGuiApplication::screenAdded, &app, [&](QScreen *s) { criar(s); });
    QObject::connect(&app, &QGuiApplication::screenRemoved, &app, [&](QScreen *s) {
        for (QQuickWindow *w : std::as_const(janelas)) if (w->screen() == s) w->hide();
    });
    return app.exec();
}
#include "main.moc"
