// CarinaeOS — carinae-energia-wl: a gestão de energia da sessão Wayland (o par do carinae-energia do X11).
//  • apaga o ecrã depois de X minutos sem mexer (e bloqueia, se assim estiver escolhido);
//  • suspende o computador depois de Y minutos sem mexer (se escolhido);
//  • o botão de ligar/desligar faz o que estiver escolhido (por omissão: pergunta);
//  • é o serviço org.freedesktop.ScreenSaver e org.freedesktop.PowerManagement.Inhibit (vídeos no
//    Firefox, Chrome, VLC…); as apps Wayland que usam o idle-inhibit padrão a Gravidade-wl conta sozinha.
// O tempo parado e o apagar/acender do ecrã vêm da Gravidade-wl pelo nosso protocolo carinae-power-v1
// (nada de X11). As escolhas são as mesmas de ~/.config/carinaeos/energia.json — aqui só se LEEM.
//   carinae-energia-wl            o serviço (arrancado pela sessão Wayland)
//   carinae-energia-wl --botao    o que fazer quando se carrega no botão de ligar (chamado pela Gravidade-wl)
//   carinae-energia-wl --estado   mostra o estado
// SPDX-License-Identifier: GPL-2.0-or-later
#include <QCoreApplication>
#include <QDBusAbstractAdaptor>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusInterface>
#include <QDBusMessage>
#include <QDBusReply>
#include <QDBusServiceWatcher>
#include <QDBusUnixFileDescriptor>
#include <QDir>
#include <QFile>
#include <QFileSystemWatcher>
#include <QHash>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QSocketNotifier>
#include <QTextStream>
#include <QTimer>
#include <cstring>
#include <wayland-client.h>
#include "carinae-power-v1-client-protocol.h"

static QTextStream err(stderr);
static QString pastaCfg() { return QDir::homePath() + QStringLiteral("/.config/carinaeos"); }
static QString ficheiroCfg() { return pastaCfg() + QStringLiteral("/energia.json"); }

struct Escolhas {
    int desligarEcra = 10;         // minutos (0 = nunca)
    bool bloquear = true;          // bloquear quando o ecrã se apaga
    bool bloquearAoSuspender = true;
    int suspender = 0;             // minutos (0 = nunca)
    QString botao = QStringLiteral("perguntar");   // perguntar | desligar | suspender | nada
};

// só lê: quem grava é a Central (e o carinae-energia do X11, a primeira vez)
static Escolhas ler() {
    Escolhas e;
    QFile f(ficheiroCfg());
    if (!f.open(QIODevice::ReadOnly)) return e;
    const QJsonObject o = QJsonDocument::fromJson(f.readAll()).object();
    e.desligarEcra = o.value(QStringLiteral("desligarEcra")).toInt(10);
    e.bloquear = o.value(QStringLiteral("bloquear")).toBool(true);
    e.bloquearAoSuspender = o.value(QStringLiteral("bloquearAoSuspender")).toBool(true);
    e.suspender = o.value(QStringLiteral("suspender")).toInt(0);
    e.botao = o.value(QStringLiteral("botao")).toString(QStringLiteral("perguntar"));
    return e;
}

static void correr(const QString &cmd) {
    QProcess::startDetached(QStringLiteral("sh"), {QStringLiteral("-c"), QStringLiteral("(") + cmd + QStringLiteral(") >/dev/null 2>&1")});
}

// ---- a ligação à Gravidade-wl (carinae-power-v1) -----------------------------------------------------
class Gravidade : public QObject {
    Q_OBJECT
public:
    wl_display *d = nullptr;
    carinae_power_v1 *energia = nullptr;
    uint parado = 0;          // segundos sem teclado/rato (a última resposta)
    bool inibido = false;     // uma app Wayland pede o ecrã ligado (idle-inhibit)

    explicit Gravidade(QObject *p) : QObject(p) {
        d = wl_display_connect(nullptr);
        if (!d) { err << "carinae-energia-wl: sem sessão Wayland (WAYLAND_DISPLAY)\n"; err.flush(); return; }
        wl_registry *reg = wl_display_get_registry(d);
        static const wl_registry_listener ouvinte = {
            [](void *dados, wl_registry *r, uint32_t nome, const char *interface, uint32_t) {
                auto *g = static_cast<Gravidade *>(dados);
                if (std::strcmp(interface, carinae_power_v1_interface.name) == 0)
                    g->energia = static_cast<carinae_power_v1 *>(wl_registry_bind(r, nome, &carinae_power_v1_interface, 1));
            },
            [](void *, wl_registry *, uint32_t) {},
        };
        wl_registry_add_listener(reg, &ouvinte, this);
        wl_display_roundtrip(d);
        wl_registry_destroy(reg);
        if (!energia) {
            err << "carinae-energia-wl: a Gravidade-wl não me deu o carinae_power_v1 (é outro compositor?)\n";
            err.flush();
            return;
        }
        static const carinae_power_v1_listener ev = {
            [](void *dados, carinae_power_v1 *, uint32_t seg, uint32_t inib) {
                auto *g = static_cast<Gravidade *>(dados);
                g->parado = seg;
                g->inibido = inib != 0;
            },
        };
        carinae_power_v1_add_listener(energia, &ev, this);
        // a Gravidade-wl fechou: a sessão acabou, sai também
        auto *n = new QSocketNotifier(wl_display_get_fd(d), QSocketNotifier::Read, this);
        // (lê sem bloquear: o perguntar() pode já ter lido o que havia)
        connect(n, &QSocketNotifier::activated, this, [this] {
            while (wl_display_prepare_read(d) != 0) wl_display_dispatch_pending(d);
            wl_display_flush(d);
            if (wl_display_read_events(d) == -1 || wl_display_dispatch_pending(d) == -1 || wl_display_get_error(d)) {
                err << "carinae-energia-wl: a Gravidade-wl fechou\n"; err.flush(); QCoreApplication::exit(0);
            }
        });
    }
    bool ok() const { return energia; }
    uint perguntar() {        // pergunta e espera a resposta (é rápido: tudo no mesmo computador)
        if (!energia) return 0;
        carinae_power_v1_query_idle(energia);
        if (wl_display_roundtrip(d) == -1) QCoreApplication::exit(0);
        return parado;
    }
    void ecra(bool ligar) { if (energia) { carinae_power_v1_set_screen(energia, ligar ? 1 : 0); wl_display_flush(d); } }
    void mexer() { if (energia) { carinae_power_v1_reset_idle(energia); wl_display_flush(d); } }
};

// ---- quem está a pedir (por D-Bus) para o ecrã não se apagar -----------------------------------------
class Inibidores : public QObject {
    Q_OBJECT
public:
    struct Pedido { QString app, motivo, dono; };
    QHash<uint, Pedido> pedidos;
    uint proximo = 1;
    QDBusServiceWatcher *olho;
    explicit Inibidores(QObject *p) : QObject(p) {
        olho = new QDBusServiceWatcher(this);
        olho->setConnection(QDBusConnection::sessionBus());
        olho->setWatchMode(QDBusServiceWatcher::WatchForUnregistration);
        connect(olho, &QDBusServiceWatcher::serviceUnregistered, this, [this](const QString &dono) {
            for (auto it = pedidos.begin(); it != pedidos.end();)
                it = it.value().dono == dono ? pedidos.erase(it) : std::next(it);
            olho->removeWatchedService(dono);
        });
    }
    uint inibir(const QString &app, const QString &motivo, const QString &dono) {
        const uint c = proximo++;
        pedidos.insert(c, {app, motivo, dono});
        if (!dono.isEmpty()) olho->addWatchedService(dono);
        err << "carinae-energia-wl: " << app << " pede o ecrã ligado (" << motivo << ")\n";
        err.flush();
        return c;
    }
    void largar(uint c) { pedidos.remove(c); }
    bool ativo() const { return !pedidos.isEmpty(); }
};

class Energia;

class AdaptadorEcra : public QDBusAbstractAdaptor {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.ScreenSaver")
public:
    AdaptadorEcra(QObject *o, Inibidores *i, Energia *e) : QDBusAbstractAdaptor(o), m_i(i), m_e(e) {}
public Q_SLOTS:
    uint Inhibit(const QString &app, const QString &motivo, const QDBusMessage &msg) { return m_i->inibir(app, motivo, msg.service()); }
    void UnInhibit(uint cookie) { m_i->largar(cookie); }
    void SimulateUserActivity();
    bool GetActive();
    uint GetActiveTime() { return 0; }
    uint GetSessionIdleTime();
    bool SetActive(bool e);
    void Lock() { correr(QStringLiteral("carinaeos-wl-sessao bloquear")); }
Q_SIGNALS:
    void ActiveChanged(bool);
private:
    Inibidores *m_i;
    Energia *m_e;
};

class AdaptadorPM : public QDBusAbstractAdaptor {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.PowerManagement.Inhibit")
public:
    AdaptadorPM(QObject *o, Inibidores *i) : QDBusAbstractAdaptor(o), m_i(i) {}
public Q_SLOTS:
    uint Inhibit(const QString &app, const QString &motivo, const QDBusMessage &msg) { return m_i->inibir(app, motivo, msg.service()); }
    void UnInhibit(uint cookie) { m_i->largar(cookie); }
    bool HasInhibit() { return m_i->ativo(); }
Q_SIGNALS:
    void HasInhibitChanged(bool);
private:
    Inibidores *m_i;
};

// ---- o serviço --------------------------------------------------------------------------------------
class Energia : public QObject {
    Q_OBJECT
public:
    Gravidade *g;
    Inibidores *inib;
    Escolhas e;
    bool ecraApagado = false, bloqueou = false, suspendeu = false;
    QDBusUnixFileDescriptor travaBotao;

    Energia() {
        g = new Gravidade(this);
        inib = new Inibidores(this);
        e = ler();

        auto *olho = new QFileSystemWatcher(this);
        QDir().mkpath(pastaCfg());
        olho->addPath(pastaCfg());
        if (QFile::exists(ficheiroCfg())) olho->addPath(ficheiroCfg());
        auto reler = [this, olho] {
            if (!olho->files().contains(ficheiroCfg()) && QFile::exists(ficheiroCfg())) olho->addPath(ficheiroCfg());
            e = ler();
            err << "carinae-energia-wl: ecrã " << e.desligarEcra << " min, bloquear " << e.bloquear
                << ", suspender " << e.suspender << " min, botão " << e.botao << "\n";
            err.flush();
        };
        connect(olho, &QFileSystemWatcher::fileChanged, this, reler);
        connect(olho, &QFileSystemWatcher::directoryChanged, this, reler);

        auto *t = new QTimer(this);
        t->setInterval(5000);
        connect(t, &QTimer::timeout, this, &Energia::verificar);
        t->start();
        segurarBotao();
    }

    uint parado() { return g->perguntar(); }

    bool logindImpede(const QString &o) const {
        QDBusInterface m(QStringLiteral("org.freedesktop.login1"), QStringLiteral("/org/freedesktop/login1"),
                         QStringLiteral("org.freedesktop.login1.Manager"), QDBusConnection::systemBus());
        QDBusMessage r = m.call(QStringLiteral("ListInhibitors"));
        if (r.type() != QDBusMessage::ReplyMessage || r.arguments().isEmpty()) return false;
        const QDBusArgument a = r.arguments().first().value<QDBusArgument>();
        bool impede = false;
        a.beginArray();
        while (!a.atEnd()) {
            QString what, who, why, mode;
            uint uid = 0, pid = 0;
            a.beginStructure();
            a >> what >> who >> why >> mode >> uid >> pid;
            a.endStructure();
            if (mode == QLatin1String("block") && what.split(QLatin1Char(':')).contains(o) && pid != uint(QCoreApplication::applicationPid()))
                impede = true;
        }
        a.endArray();
        return impede;
    }

    void verificar() {
        const uint s = parado();
        if (s < 5) {                                   // voltou a mexer (a Gravidade-wl já acendeu o ecrã)
            ecraApagado = bloqueou = suspendeu = false;
            return;
        }
        if (inib->ativo() || g->inibido) return;       // um vídeo a tocar, por exemplo
        if (e.desligarEcra > 0 && s >= uint(e.desligarEcra) * 60 && !ecraApagado && !logindImpede(QStringLiteral("idle"))) {
            ecraApagado = true;
            err << "carinae-energia-wl: a apagar o ecrã (" << s / 60 << " min parado)\n";
            err.flush();
            if (e.bloquear && !bloqueou) {
                bloqueou = true;
                correr(QStringLiteral("carinaeos-wl-sessao bloquear"));
                QTimer::singleShot(1500, this, [this] { g->ecra(false); });
            } else {
                g->ecra(false);
            }
        }
        if (e.suspender > 0 && s >= uint(e.suspender) * 60 && !suspendeu
            && !logindImpede(QStringLiteral("sleep")) && !logindImpede(QStringLiteral("idle"))) {
            suspendeu = true;
            err << "carinae-energia-wl: a suspender (" << s / 60 << " min parado)\n";
            err.flush();
            if (e.bloquearAoSuspender && !bloqueou) {
                bloqueou = true;
                correr(QStringLiteral("carinaeos-wl-sessao bloquear; sleep 1; systemctl suspend"));
            } else {
                correr(QStringLiteral("systemctl suspend"));
            }
        }
    }

    void acordar() { g->mexer(); ecraApagado = false; }

    void segurarBotao() {
        QDBusInterface m(QStringLiteral("org.freedesktop.login1"), QStringLiteral("/org/freedesktop/login1"),
                         QStringLiteral("org.freedesktop.login1.Manager"), QDBusConnection::systemBus());
        QDBusReply<QDBusUnixFileDescriptor> r = m.call(QStringLiteral("Inhibit"), QStringLiteral("handle-power-key:handle-suspend-key"),
                                                       QStringLiteral("CarinaeOS"), QStringLiteral("O CarinaeOS trata do botão de ligar"),
                                                       QStringLiteral("block"));
        if (r.isValid()) travaBotao = r.value();
        else err << "carinae-energia-wl: não consegui segurar o botão de ligar (" << r.error().message() << ")\n";
    }
};

void AdaptadorEcra::SimulateUserActivity() { m_e->acordar(); }
bool AdaptadorEcra::GetActive() { return m_e->ecraApagado; }
uint AdaptadorEcra::GetSessionIdleTime() { return m_e->parado(); }
bool AdaptadorEcra::SetActive(bool ativo) {
    if (ativo) { m_e->g->ecra(false); m_e->ecraApagado = true; }
    else m_e->acordar();
    return true;
}

static int botao() {
    const Escolhas e = ler();
    if (e.botao == QLatin1String("desligar")) correr(QStringLiteral("carinaeos-wl-sessao desligar --sem-perguntar"));
    else if (e.botao == QLatin1String("suspender")) correr(QStringLiteral("carinaeos-wl-sessao suspender"));
    else if (e.botao == QLatin1String("perguntar")) correr(QStringLiteral("aurora-wl --enviar desligar || carinaeos-wl-sessao desligar"));
    return 0;
}

int main(int argc, char **argv) {
    QCoreApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("carinae-energia-wl"));
    const QStringList args = app.arguments();
    if (args.contains(QStringLiteral("--botao"))) return botao();
    if (args.contains(QStringLiteral("--estado"))) {
        const Escolhas e = ler();
        QTextStream(stdout) << "ecrã: " << e.desligarEcra << " min · bloquear: " << (e.bloquear ? "sim" : "não")
                            << " · suspender: " << e.suspender << " min · botão: " << e.botao << "\n" << ficheiroCfg() << "\n";
        return 0;
    }

    Energia energia;
    if (!energia.g->ok()) return 1;

    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        err << "carinae-energia-wl: sem D-Bus (os vídeos por D-Bus não vão impedir o ecrã de apagar)\n";
    } else {
        auto *objEcra = new QObject(&app);
        new AdaptadorEcra(objEcra, energia.inib, &energia);
        auto *objPM = new QObject(&app);
        new AdaptadorPM(objPM, energia.inib);
        bus.registerObject(QStringLiteral("/org/freedesktop/ScreenSaver"), objEcra);
        bus.registerObject(QStringLiteral("/ScreenSaver"), objEcra);
        bus.registerObject(QStringLiteral("/org/freedesktop/PowerManagement/Inhibit"), objPM);
        // na janela de teste o carinae-energia do X11 já tem estes nomes: avisa e segue
        if (!bus.registerService(QStringLiteral("org.freedesktop.ScreenSaver")))
            err << "carinae-energia-wl: o nome org.freedesktop.ScreenSaver já é de outro ("
                << bus.interface()->serviceOwner(QStringLiteral("org.freedesktop.ScreenSaver")).value() << "); sigo sem ele\n";
        bus.registerService(QStringLiteral("org.freedesktop.PowerManagement"));
        bus.registerService(QStringLiteral("org.freedesktop.PowerManagement.Inhibit"));
    }
    err << "carinae-energia-wl: pronto (ecrã " << energia.e.desligarEcra << " min, bloquear " << energia.e.bloquear
        << ", suspender " << energia.e.suspender << " min)\n";
    err.flush();
    return app.exec();
}

#include "main.moc"
