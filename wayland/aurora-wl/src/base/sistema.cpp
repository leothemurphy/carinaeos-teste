// SPDX-License-Identifier: GPL-2.0-or-later
// VERSÃO WAYLAND (aurora-wl): o que a Aurora X11 lia e pedia por EWMH vem agora do carinae-shell-v1 (Gestor)
#include "sistema.h"
#include "../catalogo.h"
#include "../wl/gestor.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSaveFile>
#include <QFileSystemWatcher>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QCursor>
#include <QDateTime>
#include <QProcess>
#include <QTimer>
#include <QUrl>

#include <unistd.h>
#include <pwd.h>

// a sessão Wayland (por agora de teste) guarda as configurações do ambiente à parte, para nunca mexer nas
// da sessão de hoje: carinaeos-shell.json → carinaeos-shell-wl.json, dock.json → dock-wl.json
// (o main.cpp copia-as da primeira vez). O QML continua a pedir os nomes de sempre.
static QString caminhoWl(const QString &c) {
    const QString cfg = QDir::homePath() + QStringLiteral("/.config/");
    const QString a = QFileInfo(c).absoluteFilePath();
    if (a == cfg + QStringLiteral("carinaeos-shell.json")) return cfg + QStringLiteral("carinaeos-shell-wl.json");
    if (a == cfg + QStringLiteral("carinaeos/dock.json")) return cfg + QStringLiteral("carinaeos/dock-wl.json");
    return c;
}

static QString arquivoShell() { return QDir::homePath() + QStringLiteral("/.config/carinaeos-shell-wl.json"); }

Sistema *Sistema::instancia() {
    static Sistema *s = new Sistema;
    return s;
}

Sistema *Sistema::create(QQmlEngine *, QJSEngine *) {
    Sistema *s = instancia();
    QJSEngine::setObjectOwnership(s, QJSEngine::CppOwnership);
    return s;
}

Sistema::Sistema(QObject *parent) : QObject(parent) {
    m_vigia = new QFileSystemWatcher(this);
    lerShell();
    connect(m_vigia, &QFileSystemWatcher::fileChanged, this, [this] { QTimer::singleShot(150, this, &Sistema::lerShell); });
    connect(m_vigia, &QFileSystemWatcher::directoryChanged, this, [this] { QTimer::singleShot(150, this, &Sistema::lerShell); });
    // rede de segurança: o vigia de ficheiros às vezes perde o ficheiro depois de ele ser trocado por outro
    // (gravação atómica); de 2 em 2 s vê só a data do ficheiro (não o lê) e relê se mudou
    auto *conferir = new QTimer(this);
    conferir->setInterval(2000);
    connect(conferir, &QTimer::timeout, this, [this] {
        const qint64 m = QFileInfo(arquivoShell()).lastModified().toMSecsSinceEpoch();
        if (m != m_dataShell) lerShell();
        // a tela principal escolhida nas Telas desta sessão (carinae-telas-wl)
        const qint64 p = QFileInfo(QDir::homePath() + QStringLiteral("/.config/carinaeos/ecra-principal-wl")).lastModified().toMSecsSinceEpoch();
        if (p != m_dataPrincipal) { m_dataPrincipal = p; Q_EMIT ecraPrincipalChanged(); }
    });
    conferir->start();
    connect(qGuiApp, &QGuiApplication::screenAdded, this, &Sistema::ecraPrincipalChanged);
    connect(qGuiApp, &QGuiApplication::screenRemoved, this, &Sistema::ecraPrincipalChanged);
    connect(qGuiApp, &QGuiApplication::primaryScreenChanged, this, &Sistema::ecraPrincipalChanged);
    // a janela ativa (o título na barra de cima) vem da lista de janelas da Gravidade-wl
    connect(Gestor::instancia(), &Gestor::ativaMudou, this, &Sistema::lerAtiva);
    connect(Gestor::instancia(), &Gestor::tarefaMudou, this, [this](quint32 id) { if (id == m_ativa) lerAtiva(); });
    connect(Gestor::instancia(), &Gestor::alternarMudou, this, &Sistema::lerAlternar);
    connect(Gestor::instancia(), &Gestor::areasMudaram, this, &Sistema::lerAreas);
    connect(Gestor::instancia(), &Gestor::zonasMudaram, this, &Sistema::lerZonas);
    lerAtiva();
    lerAreas();
    m_rato = new QTimer(this);
    connect(m_rato, &QTimer::timeout, this, &Sistema::ratoTique);
    connect(this, &Sistema::shellChanged, this, &Sistema::vigiarRato);
    vigiarRato();
}

// o rato só é seguido quando a Supernova ligou o canto ativo ou o "agitar para achar o cursor"
void Sistema::vigiarRato() {
    if (!m_rato) return;
    const QString canto = m_shell.value(QStringLiteral("canto")).toString();
    const bool agitar = m_shell.value(QStringLiteral("agitarCursor")).toBool();
    const bool cantoLigado = !canto.isEmpty() && canto != QLatin1String("nada");
    // no Wayland a Aurora só sabe onde está o rato se a Gravidade-wl lho disser
    Gestor::instancia()->seguirRato(cantoLigado || agitar || m_seguirAte > 0);
    if (!cantoLigado && !agitar && m_seguirAte <= 0) { m_rato->stop(); return; }
    const int intervalo = (agitar || m_seguirAte > 0) ? 30 : 120;
    if (!m_rato->isActive() || m_rato->interval() != intervalo) m_rato->start(intervalo);
}

void Sistema::ratoTique() {
    const QPoint p = Gestor::instancia()->rato();
    const qint64 agora = QDateTime::currentMSecsSinceEpoch();
    if (m_seguirAte > 0) {
        Q_EMIT cursorMoveu(p.x(), p.y());
        if (--m_seguirAte == 0) vigiarRato();
    }
    // canto superior esquerdo do ecrã todo: parar lá ~150 ms ativa
    const QString canto = m_shell.value(QStringLiteral("canto")).toString();
    if (!canto.isEmpty() && canto != QLatin1String("nada")) {
        QRect todo;
        for (QScreen *s : QGuiApplication::screens()) todo = todo.united(s->geometry());
        const bool ali = p.x() <= todo.left() + 1 && p.y() <= todo.top() + 1;
        if (ali && !m_noCanto) { m_noCanto = true; m_cantoDesde = agora; }
        else if (ali && m_cantoDesde && agora - m_cantoDesde >= 150) { m_cantoDesde = 0; Q_EMIT cantoAtivado(); }
        else if (!ali) m_noCanto = false;
    }
    // agitar: várias mudanças de direção largas em pouco tempo
    if (m_shell.value(QStringLiteral("agitarCursor")).toBool()) {
        if (m_rastro.isEmpty() || m_rastro.last().second != p.x()) m_rastro.append({agora, p.x()});
        while (!m_rastro.isEmpty() && agora - m_rastro.first().first > 700) m_rastro.removeFirst();
        int viragens = 0, percurso = 0, dir = 0;
        for (int i = 1; i < m_rastro.size(); ++i) {
            const int d = m_rastro[i].second - m_rastro[i - 1].second;
            percurso += qAbs(d);
            const int s = d > 0 ? 1 : d < 0 ? -1 : 0;
            if (s && dir && s != dir && qAbs(d) > 8) ++viragens;
            if (s) dir = s;
        }
        if (viragens >= 4 && percurso > 900 && agora - m_ultimoAgito > 1500) {
            m_ultimoAgito = agora;
            m_rastro.clear();
            Q_EMIT cursorAgitado(p.x(), p.y());
        }
    }
}

// Alt+Tab: a Gravidade-wl manda as janelas pela ordem e a escolhida; o Alternar.qml desenha
void Sistema::lerAlternar() {
    const QVector<quint32> ids = Gestor::instancia()->alternar();
    QVariantList lista;
    for (quint32 id : ids) lista.append(infoJanela(id));
    const int indice = Gestor::instancia()->alternarIndice();
    if (lista != m_alternar || indice != m_alternarIndice) {
        m_alternar = lista;
        m_alternarIndice = indice;
        Q_EMIT alternarChanged();
    }
}

// {id, titulo, nomeApp, icone} de uma janela
QVariantMap Sistema::infoJanela(qulonglong id) const {
    QVariantMap m;
    m[QStringLiteral("id")] = id;
    const Gestor::Tarefa *t = Gestor::instancia()->tarefa(quint32(id));
    if (!t) return m;
    // no Wayland o "app_id" da janela é, quase sempre, o nome do .desktop
    const QString appId = Catalogo::instancia()->idParaJanela(t->appId, t->appId, t->appId);
    QString nome, icone;
    if (const App *a = Catalogo::instancia()->porId(appId)) { nome = a->nome; icone = a->icone; }
    if (nome.isEmpty()) nome = t->appId.isEmpty() ? t->titulo : t->appId;
    if (icone.isEmpty()) icone = t->appId.toLower();
    m[QStringLiteral("titulo")] = t->titulo.isEmpty() ? nome : t->titulo;
    m[QStringLiteral("nomeApp")] = nome;
    m[QStringLiteral("icone")] = icone;
    return m;
}

// as janelas dos aplicativos, da mais recente para a mais antiga (sem as minimizadas)
QVariantList Sistema::janelasAbertas() const {
    QVariantList r;
    const QVector<quint32> pilha = Gestor::instancia()->pilha();
    for (int i = pilha.size() - 1; i >= 0; --i) {
        const Gestor::Tarefa *t = Gestor::instancia()->tarefa(pilha[i]);
        if (!t || t->minimizada) continue;
        r.append(infoJanela(pilha[i]));
    }
    return r;
}

void Sistema::ativarJanela(qulonglong id) {
    if (id) Gestor::instancia()->ativar(quint32(id));
}

QString Sistema::casa() const { return QDir::homePath(); }

QString Sistema::nomeUtilizador() const {
    if (const passwd *p = getpwuid(getuid())) {
        const QString gecos = QString::fromLocal8Bit(p->pw_gecos).section(QLatin1Char(','), 0, 0).trimmed();
        if (!gecos.isEmpty()) return gecos;
        const QString login = QString::fromLocal8Bit(p->pw_name);
        if (!login.isEmpty()) return login.left(1).toUpper() + login.mid(1);
    }
    return qEnvironmentVariable("USER");
}

QString Sistema::fotoUtilizador() const {
    const QString login = qEnvironmentVariable("USER");
    const QStringList c = {QDir::homePath() + QStringLiteral("/.face.icon"), QDir::homePath() + QStringLiteral("/.face"),
                           QStringLiteral("/var/lib/AccountsService/icons/") + login,
                           QStringLiteral("/usr/share/carinaeos/marca/avatar-redondo.png")};
    for (const QString &f : c)
        if (QFileInfo(f).isFile() && QFileInfo(f).isReadable()) return QUrl::fromLocalFile(f).toString();
    return QString();
}

QScreen *Sistema::ecraPrincipal() const {
    // sessão Wayland: o ficheiro das Telas desta sessão (o ecra-principal é da sessão X11 de hoje)
    QFile f(QDir::homePath() + QStringLiteral("/.config/carinaeos/ecra-principal-wl"));
    if (f.open(QIODevice::ReadOnly)) {
        const QString nome = QString::fromUtf8(f.readAll()).trimmed();
        for (QScreen *s : QGuiApplication::screens())
            if (s->name() == nome) return s;
    }
    // sem escolha nas Telas (ou o monitor escolhido não está ligado): o maior monitor. No Wayland não há
    // "principal" e o primeiro que a placa anuncia pode ser um monitor pequeno (o DVI com o nouveau)
    QScreen *maior = QGuiApplication::primaryScreen();
    for (QScreen *s : QGuiApplication::screens()) {
        const QSize a = s->size(), b = maior ? maior->size() : QSize();
        if (!maior || qint64(a.width()) * a.height() > qint64(b.width()) * b.height()) maior = s;
    }
    return maior;
}

int Sistema::indicePrincipal() const {
    const int i = QGuiApplication::screens().indexOf(ecraPrincipal());
    return i < 0 ? 0 : i;
}

void Sistema::lerShell() {
    QFile f(arquivoShell());
    m_dataShell = QFileInfo(arquivoShell()).lastModified().toMSecsSinceEpoch();
    QVariantMap m;
    if (f.open(QIODevice::ReadOnly)) m = QJsonDocument::fromJson(f.readAll()).object().toVariantMap();
    if (!m_vigia->files().contains(arquivoShell()) && QFile::exists(arquivoShell())) m_vigia->addPath(arquivoShell());
    const QString pasta = QDir::homePath() + QStringLiteral("/.config");
    if (!m_vigia->directories().contains(pasta)) m_vigia->addPath(pasta);
    if (m != m_shell) {
        m_shell = m;
        Q_EMIT shellChanged();
    }
}

void Sistema::lerAtiva() {
    const quint32 id = Gestor::instancia()->ativa();
    m_ativa = id;
    QString titulo, nome, icone;
    if (const Gestor::Tarefa *t = Gestor::instancia()->tarefa(id)) {
        titulo = t->titulo;
        const QString appId = Catalogo::instancia()->idParaJanela(t->appId, t->appId, t->appId);
        if (const App *app = Catalogo::instancia()->porId(appId)) { nome = app->nome; icone = app->icone; }
        else nome = t->appId.isEmpty() ? titulo : t->appId;
    }
    if (titulo != m_titulo || nome != m_nomeApp || icone != m_iconeApp) {
        m_titulo = titulo;
        m_nomeApp = nome;
        m_iconeApp = icone;
        Q_EMIT ativaChanged();
    }
}

// --- painéis -------------------------------------------------------------------------------
// 1 = em cima, 2 = em baixo (como Types.TopEdge/BottomEdge: 3 e 4 também servem)
static Gestor::Borda bordaDe(int borda) { return (borda == 1 || borda == 3) ? Gestor::Cima : Gestor::Baixo; }

void Sistema::tornarPainel(QWindow *janela, int borda, int reserva) {
    if (!janela) return;
    Gestor::instancia()->definirPapel(janela, Gestor::Painel);
    reservar(janela, borda, reserva);
}

void Sistema::reservar(QWindow *janela, int borda, int reserva) {
    if (!janela) return;
    Gestor::instancia()->reservar(janela, reserva > 0 ? bordaDe(borda) : Gestor::Nenhuma, qMax(0, reserva));
}

void Sistema::tornarFundo(QWindow *janela) {
    if (janela) Gestor::instancia()->definirPapel(janela, Gestor::Fundo);
}

void Sistema::executar(const QString &comando) {
    if (!comando.trimmed().isEmpty())
        QProcess::startDetached(QStringLiteral("/bin/sh"), {QStringLiteral("-c"), comando}, QDir::homePath());
}

void Sistema::correr(const QString &comando, const QJSValue &depois) {
    auto *p = new QProcess(this);
    p->setProcessChannelMode(QProcess::MergedChannels);
    QJSValue cb = depois;
    connect(p, &QProcess::finished, this, [p, cb](int codigo, QProcess::ExitStatus) mutable {
        const QString saida = QString::fromUtf8(p->readAll());
        p->deleteLater();
        if (cb.isCallable()) cb.call({QJSValue(saida), QJSValue(codigo)});
    });
    connect(p, &QProcess::errorOccurred, this, [p, cb](QProcess::ProcessError e) mutable {
        if (e != QProcess::FailedToStart) return;
        p->deleteLater();
        if (cb.isCallable()) cb.call({QJSValue(QString()), QJSValue(127)});
    });
    QTimer::singleShot(8000, p, [p] { if (p->state() != QProcess::NotRunning) p->kill(); });
    p->start(QStringLiteral("/bin/sh"), {QStringLiteral("-c"), comando});
}

void Sistema::papelSeguinte() {
    const QString casa = QDir::homePath();
    QStringList lista;
    QFile pj(casa + QStringLiteral("/.config/carinaeos/papeis.json"));
    if (pj.open(QIODevice::ReadOnly))
        for (const QJsonValue &v : QJsonDocument::fromJson(pj.readAll()).array()) lista << v.toString();
    if (lista.isEmpty())
        lista = {casa + QStringLiteral("/.local/share/carinaeos/papeis/tigre.jpg"),
                 casa + QStringLiteral("/.local/share/carinaeos/papeis/abstrato.jpg"),
                 QStringLiteral("/usr/share/wallpapers/CarinaeOS-Fusao/contents/images/3840x2160.jpg"),
                 QStringLiteral("/usr/share/backgrounds/carinaeos/eta-carinae.jpg"),
                 QStringLiteral("/usr/local/share/carinaeos/papeis/nebulosa.jpg"),
                 QStringLiteral("/usr/local/share/carinaeos/papeis/aurora.jpg"),
                 QStringLiteral("/usr/local/share/carinaeos/papeis/orbita.jpg")};
    QStringList existem;
    for (const QString &f : std::as_const(lista)) if (QFileInfo::exists(f)) existem << f;
    if (existem.isEmpty()) return;
    const QString atual = m_shell.value(QStringLiteral("papel")).toString();
    const QString proximo = existem.value((existem.indexOf(atual) + 1) % existem.size());
    QVariantMap c = m_shell;
    c.insert(QStringLiteral("papel"), proximo);
    c.insert(QStringLiteral("papel2"), proximo);
    gravarTexto(arquivoShell(),
                QString::fromUtf8(QJsonDocument(QJsonObject::fromVariantMap(c)).toJson(QJsonDocument::Compact)));
}

// --- zonas (arrastar com Shift): a Gravidade-wl diz em que monitor e qual está acesa ---------
void Sistema::lerZonas() {
    QVariantList n;
    for (int v : Gestor::instancia()->zonas()) n.append(v);
    if (n == m_zonas) return;
    m_zonas = n;
    Q_EMIT zonasChanged();
}

void Sistema::definirTela(double vermelho, double verde, double azul, double brilho) {
    Gestor::instancia()->definirGama(vermelho, verde, azul, brilho);
}

// --- áreas de trabalho (as da Gravidade-wl, pelo carinae-shell-v1) ---------------------------
void Sistema::lerAreas() {
    const int area = int(Gestor::instancia()->area());
    const int num = qMax(1, int(Gestor::instancia()->numAreas()));
    if (area == m_area && num == m_numAreas) return;
    m_area = area;
    m_numAreas = num;
    Q_EMIT areasChanged();
}

void Sistema::irParaArea(int n) {
    if (n >= 0) Gestor::instancia()->irParaArea(quint32(n));
}

void Sistema::definirNumAreas(int n) {
    if (n >= 1) Gestor::instancia()->definirNumAreas(quint32(n));
}

void Sistema::apagarArea(int k) {
    if (m_numAreas > 1 && k >= 0 && k < m_numAreas) Gestor::instancia()->apagarArea(quint32(k));
}

void Sistema::levarAtivaParaArea(int n) {
    const quint32 id = Gestor::instancia()->ativa();
    if (id && n >= 0) Gestor::instancia()->levarParaArea(id, quint32(n));
}

void Sistema::alternarMesa() { Gestor::instancia()->alternarMesa(); }

void Sistema::focarTeclado(QWindow *janela) {
    if (janela && janela->isVisible()) Gestor::instancia()->focar(janela);
}

bool Sistema::gravarTexto(const QString &caminho, const QString &texto) {
    QString c = caminho;
    if (c.startsWith(QLatin1String("~/"))) c = QDir::homePath() + c.mid(1);
    c = caminhoWl(c);
    QDir().mkpath(QFileInfo(c).absolutePath());
    QSaveFile f(c);
    if (!f.open(QIODevice::WriteOnly)) return false;
    f.write(texto.toUtf8());
    if (!f.commit()) return false;
    // o próprio shell gravou a sua configuração: relê já (sem esperar pelo vigia de ficheiros)
    if (QFileInfo(c).absoluteFilePath() == QFileInfo(arquivoShell()).absoluteFilePath()) lerShell();
    return true;
}

QString Sistema::lerTexto(const QString &caminho) const {
    QString c = caminho;
    if (c.startsWith(QLatin1String("~/"))) c = QDir::homePath() + c.mid(1);
    c = caminhoWl(c);
    QFile f(c);
    return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()) : QString();
}

void Sistema::abrirAplicativo(const QString &id) { Catalogo::instancia()->lancar(id); }
