/*
    Aurora para Wayland (aurora-wl) — a mesma Aurora (o mesmo QML), dentro da sessão Wayland do CarinaeOS.
    Fala com a Gravidade-wl pelo nosso protocolo carinae-shell-v1 (wl/gestor.h). Sem X11.
    Não mexe na Aurora X11: outro programa, outro canal de comandos, a sua cópia do QML
    (/usr/local/share/carinaeos-wl/shell) e a sua configuração da Dock (~/.config/carinaeos/dock-wl.json).

      aurora-wl                      arranca (uma vez por sessão)
      aurora-wl --enviar lancador    abre/fecha o Launchpad
      aurora-wl --enviar 'tarefa 3'  ativa o 3.º ícone da Dock
      aurora-wl --enviar recarregar  relê o QML

    O QML vive em /usr/local/share/carinaeos-wl/shell (ou $CARINAE_QML).
    SPDX-License-Identifier: GPL-2.0-or-later
*/
#include <QApplication>
#include <QDir>
#include <QElapsedTimer>
#include "notificacoes.h"
#include <QFile>
#include <QFileInfo>
#include <QIcon>
#include <QLocalServer>
#include <QLocalSocket>
#include <QProcess>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QSettings>
#include <QTextStream>
#include <QtQml/qqmlextensionplugin.h>

#include "base/plasmoid.h"
#include "base/sistema.h"
#include "base/areatransferencia.h"
#include "catalogo.h"
#include "wl/gestor.h"

#include <unistd.h>

Q_IMPORT_QML_PLUGIN(CarinaeOS_CompatPlugin)
Q_IMPORT_QML_PLUGIN(CarinaeOS_BasePlugin)

static QString nomeCanal() { return QStringLiteral("aurora-wl-%1").arg(::getuid()); }

static int enviar(const QString &msg) {
    QLocalSocket s;
    s.connectToServer(nomeCanal());
    if (!s.waitForConnected(1500)) {
        QTextStream(stderr) << "aurora-wl: não está a correr\n";
        return 1;
    }
    s.write(msg.toUtf8() + '\n');
    s.flush();
    s.waitForBytesWritten(1000);
    // a Aurora responde "ok" (ou "?" se não conhece o pedido; uma Aurora antiga não responde nada)
    QByteArray resposta;
    if (s.waitForReadyRead(2000)) resposta = s.readLine().trimmed();
    s.disconnectFromServer();
    if (resposta == "ok") return 0;
    // uma Aurora antiga não responde, mas "recarregar" e "sair" ela também conhece
    if (resposta.isEmpty() && (msg == QLatin1String("recarregar") || msg == QLatin1String("sair"))) return 0;
    QTextStream(stderr) << "aurora-wl: o pedido \"" << msg << "\" não foi aceite"
                        << (resposta.isEmpty() ? " (a Aurora a correr é antiga: aurora --enviar recarregar)" : "") << "\n";
    return 3;
}

static QString pastaQml() {
    const QString env = qEnvironmentVariable("CARINAE_QML");
    if (!env.isEmpty()) return env;
    const QString junto = QDir::cleanPath(QCoreApplication::applicationDirPath() + QStringLiteral("/../share/carinaeos-wl/shell"));
    if (QFileInfo::exists(junto + QStringLiteral("/shell/Main.qml"))) return junto;
#ifdef CARINAE_QML_FONTE
    return QStringLiteral(CARINAE_QML_FONTE);
#else
    return junto;
#endif
}

static void escolherTemaDeIcones() {
    QString tema = QIcon::themeName();
    if (tema.isEmpty() || tema == QLatin1String("hicolor")) {
        QSettings kde(QDir::homePath() + QStringLiteral("/.config/kdeglobals"), QSettings::IniFormat);
        tema = kde.value(QStringLiteral("Icons/Theme")).toString();
        if (tema.isEmpty()) tema = QStringLiteral("WhiteSur-dark");
        QIcon::setThemeName(tema);
    }
    QIcon::setFallbackThemeName(QStringLiteral("hicolor"));
}

int main(int argc, char **argv) {
    QElapsedTimer relogio;
    relogio.start();
    for (int i = 1; i < argc; ++i) {
        const QString a = QString::fromLocal8Bit(argv[i]);
        if ((a == QLatin1String("--enviar") || a == QLatin1String("--send")) && i + 1 < argc)
            return enviar(QString::fromLocal8Bit(argv[i + 1]));
        if (a == QLatin1String("--ajuda") || a == QLatin1String("--help")) {
            QTextStream(stdout) << "aurora-wl [--enviar lancador|'tarefa N'|mesa|papel-seguinte|area-acima|area-abaixo|levar-acima|levar-abaixo|'area N'|desligar|recarregar|sair]\n";
            return 0;
        }
    }

    // a sessão Wayland do CarinaeOS (a Gravidade-wl): sem X11 nenhum
    qputenv("QT_QPA_PLATFORM", "wayland");
    qunsetenv("DISPLAY");
    // o Qt no Wayland põe todas as janelas normais no canto do ecrã e ignora o x/y do QML;
    // a Aurora precisa das posições (a Dock em baixo, a barra em cima…), e a Gravidade-wl usa-as
    qputenv("QT_WAYLAND_DISABLE_FIXED_POSITIONS", "1");
    QQuickWindow::setDefaultAlphaBuffer(true);
    QApplication app(argc, argv);
    QTextStream(stderr) << "aurora-wl: [QApplication] " << relogio.elapsed() << " ms\n";
    app.setApplicationName(QStringLiteral("carinae-shell"));
    app.setOrganizationName(QStringLiteral("CarinaeOS"));
    app.setDesktopFileName(QStringLiteral("aurora-wl"));
    app.setQuitOnLastWindowClosed(false);
    escolherTemaDeIcones();
    QTextStream(stderr) << "aurora-wl: [tema de ícones] " << relogio.elapsed() << " ms\n";
    // os controlos (menus, campos, botões) usam o Fusion do Qt, com as cores da sessão (qt6ct) — sem o
    // estilo org.kde.desktop, que puxava o Kirigami e as bibliotecas do KDE
    if (qEnvironmentVariableIsEmpty("QT_QUICK_CONTROLS_STYLE")) QQuickStyle::setStyle(QStringLiteral("Fusion"));
    QTextStream(stderr) << "aurora-wl: [estilo] " << relogio.elapsed() << " ms\n";

    // só uma Aurora por sessão
    {
        QLocalSocket teste;
        teste.connectToServer(nomeCanal());
        if (teste.waitForConnected(300)) {
            QTextStream(stderr) << "aurora-wl: já está a correr\n";
            return 0;
        }
    }
    QLocalServer::removeServer(nomeCanal());
    QLocalServer servidor;
    servidor.setSocketOptions(QLocalServer::UserAccessOption);
    if (!servidor.listen(nomeCanal())) QTextStream(stderr) << "aurora-wl: sem canal de comandos\n";

    if (!Gestor::instancia()->ligar()) {
        QTextStream(stderr) << "aurora-wl: esta sessão não é a Gravidade-wl (falta o carinae_shell_v1); "
                               "a aurora-wl só corre dentro da sessão Wayland do CarinaeOS\n";
        return 1;
    }
    QTextStream(stderr) << "aurora-wl: [ligada à Gravidade-wl] " << relogio.elapsed() << " ms\n";
    // esta sessão tem as suas configurações (Dock e ambiente); da primeira vez começam iguais às de hoje
    {
        const QString cfg = QDir::homePath() + QStringLiteral("/.config/");
        const QStringList pares = {QStringLiteral("carinaeos/dock.json"), QStringLiteral("carinaeos/dock-wl.json"),
                                   QStringLiteral("carinaeos-shell.json"), QStringLiteral("carinaeos-shell-wl.json")};
        for (int i = 0; i + 1 < pares.size(); i += 2)
            if (!QFileInfo::exists(cfg + pares[i + 1]) && QFileInfo::exists(cfg + pares[i]))
                QFile::copy(cfg + pares[i], cfg + pares[i + 1]);
    }
    Catalogo::instancia();
    QTextStream(stderr) << "aurora-wl: [catálogo de apps] " << relogio.elapsed() << " ms\n";
    const QString qml = pastaQml();
    Sistema::instancia()->setPastaQml(qml);

    QQmlApplicationEngine motor;
    motor.addImportPath(QStringLiteral("qrc:/qt/qml"));
    motor.addImportPath(qml + QStringLiteral("/modulos"));

    AreaTransferencia areaTransferencia;
    Notificacoes::instancia();
    QTextStream(stderr) << "aurora-wl: [área de transferência] " << relogio.elapsed() << " ms\n";

    QObject::connect(&servidor, &QLocalServer::newConnection, &app, [&] {
        while (QLocalSocket *s = servidor.nextPendingConnection()) {
            QObject::connect(s, &QLocalSocket::readyRead, s, [s, &app, &servidor] {
                while (s->canReadLine()) {
                    const QString m = QString::fromUtf8(s->readLine()).trimmed();
                    bool conhecido = true;
                    if (m == QLatin1String("lancador")) Plasmoid::instancia()->ativar();
                    else if (m.startsWith(QLatin1String("tarefa "))) Sistema::instancia()->pedirTarefa(m.mid(7).toInt());
                    else if (m == QLatin1String("mesa")) Sistema::instancia()->alternarMesa();
                    else if (m == QLatin1String("papel-seguinte")) Sistema::instancia()->papelSeguinte();
                    // Windows+↑/↓ (atalhos.conf): a Aurora anima a troca de área de trabalho
                    else if (m.startsWith(QLatin1String("area")) || m.startsWith(QLatin1String("levar-")))
                        Sistema::instancia()->pedirArea(m);
                    else if (m.startsWith(QLatin1String("desligar"))) Sistema::instancia()->pedirDesligar(m.mid(8).trimmed());
                    else if (m == QLatin1String("recarregar")) {
                        // reinicia o shell (o QML é relido do disco)
                        static_cast<Configuracao *>(Plasmoid::instancia()->configuration())->gravarJa();
                        servidor.close();
                        // na sessão do CarinaeOS o startcarinae volta a arrancar-nos (código 42);
                        // fora dela (ex.: carinae-experimentar) arrancamos nós a nova cópia
                        if (qEnvironmentVariableIsSet("CARINAE_VIGIADO")) app.exit(42);
                        else { QProcess::startDetached(QCoreApplication::applicationFilePath(), {}); app.quit(); }
                    } else if (m == QLatin1String("sair")) app.quit();
                    else conhecido = false;
                    s->write(conhecido ? "ok\n" : "?\n");
                    s->flush();
                }
            });
            QObject::connect(s, &QLocalSocket::disconnected, s, &QObject::deleteLater);
        }
    });

    QObject::connect(&motor, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QTextStream(stderr) << "aurora-wl: o QML não carregou (vê os erros acima)\n";
        QCoreApplication::exit(2);
    }, Qt::QueuedConnection);
    QTextStream(stderr) << "aurora-wl: pronta a carregar o QML em " << relogio.elapsed() << " ms\n";
    motor.load(QUrl::fromLocalFile(qml + QStringLiteral("/shell/Main.qml")));
    QTextStream(stderr) << "aurora-wl: QML carregado em " << relogio.elapsed() << " ms\n";
    const int r = app.exec();
    static_cast<Configuracao *>(Plasmoid::instancia()->configuration())->gravarJa();
    return r;
}
