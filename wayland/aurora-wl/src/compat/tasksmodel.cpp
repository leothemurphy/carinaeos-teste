// SPDX-License-Identifier: GPL-2.0-or-later
// VERSÃO WAYLAND (aurora-wl)
#include "tasksmodel.h"
#include "../catalogo.h"
#include "../wl/gestor.h"

#include <QDateTime>
#include <QIcon>
#include <QMetaEnum>
#include <QSet>
#include <QUrl>

#include <unistd.h>

TasksModel::TasksModel(QObject *parent) : QAbstractItemModel(parent) {
    m_agenda.setSingleShot(true);
    m_agenda.setInterval(25);
    connect(&m_agenda, &QTimer::timeout, this, &TasksModel::recalcular);
    m_limpaIniciando.setInterval(1000);
    connect(&m_limpaIniciando, &QTimer::timeout, this, [this] {
        const qint64 agora = QDateTime::currentMSecsSinceEpoch();
        bool mudou = false;
        for (auto it = m_iniciando.begin(); it != m_iniciando.end();) {
            if (agora - it.value() > 12000) { it = m_iniciando.erase(it); mudou = true; }
            else ++it;
        }
        if (m_iniciando.isEmpty()) m_limpaIniciando.stop();
        if (mudou) agendar();
    });
    connect(Catalogo::instancia(), &Catalogo::mudou, this, [this] {
        for (auto it = m_janelas.begin(); it != m_janelas.end(); ++it) it->appId.clear();
        for (quint32 w : std::as_const(m_ordem)) lerJanela(w);
        agendar();
    });
    Gestor *g = Gestor::instancia();
    connect(g, &Gestor::tarefasMudaram, this, &TasksModel::lerTudo);
    connect(g, &Gestor::tarefaMudou, this, [this](quint32 id) {
        if (!m_janelas.contains(id)) return;
        lerJanela(id);
        m_pilha = Gestor::instancia()->pilha();
        agendar();
    });
    connect(g, &Gestor::areasMudaram, this, [this] { lerArea(); agendar(); });
    connect(g, &Gestor::ativaMudou, this, [this] {
        lerAtiva();
        m_pilha = Gestor::instancia()->pilha();
        agendar();
    });
    lerTudo();
    recalcular();
}

TasksModel::~TasksModel() = default;

// --- as janelas (da Gravidade-wl) ----------------------------------------------------------
void TasksModel::lerTudo() {
    Gestor *g = Gestor::instancia();
    const QVector<quint32> lista = g->ordem();
    QSet<quint32> agora(lista.begin(), lista.end());
    for (auto it = m_janelas.begin(); it != m_janelas.end();) {
        if (!agora.contains(it.key())) it = m_janelas.erase(it);
        else ++it;
    }
    for (quint32 w : lista)
        if (!m_janelas.contains(w)) lerJanela(w);
    m_ordem = lista;
    m_pilha = g->pilha();
    lerAtiva();
    lerArea();
    agendar();
}

void TasksModel::lerArea() { m_area = Gestor::instancia()->area(); }

void TasksModel::lerAtiva() { m_ativa = Gestor::instancia()->ativa(); }

void TasksModel::lerJanela(quint32 w) {
    const Gestor::Tarefa *t = Gestor::instancia()->tarefa(w);
    if (!t) { m_janelas.remove(w); return; }
    Janela j = m_janelas.value(w);
    if (j.classe != t->appId) j.appId.clear();     // a app mudou o app_id: volta a procurar o .desktop
    j.id = w;
    j.titulo = t->titulo;
    // no Wayland a janela só diz o "app_id" (quase sempre o nome do .desktop): serve de instância e classe
    j.instancia = t->appId;
    j.classe = t->appId;
    j.pid = t->pid;
    j.minimizada = t->minimizada;
    j.maximizada = t->maximizada;
    j.cheia = t->cheia;
    j.atencao = t->atencao;
    j.area = t->area;
    // a Gravidade-wl só põe na lista as janelas que contam (sem as da Aurora e sem os diálogos filhos)
    j.mostrar = j.pid != quint32(::getpid());
    if (j.appId.isEmpty()) {
        j.appId = Catalogo::instancia()->idParaJanela(j.instancia, j.classe, t->appId);
        if (j.appId.isEmpty() && m_pidApp.contains(j.pid)) j.appId = m_pidApp.value(j.pid);
    }
    if (const App *a = Catalogo::instancia()->porId(j.appId)) {
        j.icone = a->icone;
        j.nomeApp = a->nome;
    } else {
        const QString c = j.classe.toLower();
        j.icone = QIcon::hasThemeIcon(c) ? c : QStringLiteral("application-x-executable");
        j.nomeApp = j.classe.isEmpty() ? j.titulo : j.classe;
    }
    if (!j.appId.isEmpty() && j.mostrar) m_iniciando.remove(j.appId);
    m_janelas.insert(w, j);
}

void TasksModel::agendar() {
    if (!m_agenda.isActive()) m_agenda.start();
}

// --- as linhas da Dock --------------------------------------------------------------------
QString TasksModel::idDe(const QVariant &url) const {
    const QString s = url.metaType() == QMetaType::fromType<QUrl>() ? url.toUrl().toString() : url.toString();
    return Catalogo::instancia()->idDeUrl(s);
}

void TasksModel::recalcular() {
    QVector<Linha> novas;
    QHash<QString, int> porChave;
    QSet<quint32> usadas;
    for (const QString &url : std::as_const(m_lancadores)) {
        Linha l;
        l.lancador = url;
        l.appId = idDe(url);
        l.chave = l.appId.toLower();
        if (l.chave.isEmpty() || porChave.contains(l.chave)) continue;
        for (quint32 w : std::as_const(m_ordem)) {
            const Janela &j = m_janelas[w];
            if (j.mostrar && naArea(j) && j.appId.toLower() == l.chave) { l.janelas.append(w); usadas.insert(w); }
        }
        l.iniciando = l.janelas.isEmpty() && m_iniciando.contains(l.appId);
        porChave.insert(l.chave, novas.size());
        novas.append(l);
    }
    for (quint32 w : std::as_const(m_ordem)) {
        if (usadas.contains(w)) continue;
        const Janela &j = m_janelas[w];
        if (!j.mostrar || !naArea(j)) continue;
        const QString chave = !j.appId.isEmpty() ? j.appId.toLower()
                              : QStringLiteral("classe:") + (j.classe.isEmpty() ? QString::number(w) : j.classe.toLower());
        auto it = porChave.constFind(chave);
        if (it == porChave.constEnd()) {
            Linha l;
            l.chave = chave;
            l.appId = j.appId;
            porChave.insert(chave, novas.size());
            novas.append(l);
            it = porChave.constFind(chave);
        }
        novas[*it].janelas.append(w);
    }

    const int antes = m_linhas.size();
    QSet<QString> chavesNovas;
    for (const Linha &l : std::as_const(novas)) chavesNovas.insert(l.chave);
    for (int i = m_linhas.size() - 1; i >= 0; --i) {
        if (chavesNovas.contains(m_linhas[i].chave)) continue;
        beginRemoveRows(QModelIndex(), i, i);
        m_linhas.removeAt(i);
        endRemoveRows();
    }
    for (int i = 0; i < novas.size(); ++i) {
        if (i < m_linhas.size() && m_linhas[i].chave == novas[i].chave) {
            atualizarLinha(i, novas[i]);
            continue;
        }
        int j = -1;
        for (int k = i + 1; k < m_linhas.size(); ++k)
            if (m_linhas[k].chave == novas[i].chave) { j = k; break; }
        if (j != -1) {
            beginMoveRows(QModelIndex(), j, j, QModelIndex(), i);
            m_linhas.move(j, i);
            endMoveRows();
            atualizarLinha(i, novas[i]);
        } else {
            beginInsertRows(QModelIndex(), i, i);
            Linha l = novas[i];
            l.uid = m_proximoUid++;
            m_linhas.insert(i, l);
            endInsertRows();
        }
    }
    if (m_linhas.size() != antes) Q_EMIT countChanged();
}

void TasksModel::atualizarLinha(int i, const Linha &nova) {
    Linha &l = m_linhas[i];
    const QModelIndex topo = index(i, 0);
    if (l.janelas != nova.janelas) {
        const int filhosAntes = l.janelas.size() > 1 ? l.janelas.size() : 0;
        const int filhosDepois = nova.janelas.size() > 1 ? nova.janelas.size() : 0;
        if (filhosAntes > 0) {
            beginRemoveRows(topo, 0, filhosAntes - 1);
            l.janelas.clear();
            endRemoveRows();
        }
        if (filhosDepois > 0) {
            beginInsertRows(topo, 0, filhosDepois - 1);
            l.janelas = nova.janelas;
            endInsertRows();
        } else {
            l.janelas = nova.janelas;
        }
    }
    l.lancador = nova.lancador;
    l.appId = nova.appId;
    l.iniciando = nova.iniciando;
    Q_EMIT dataChanged(topo, topo);
    if (l.janelas.size() > 1) Q_EMIT dataChanged(index(0, 0, topo), index(l.janelas.size() - 1, 0, topo));
}

// --- modelo -------------------------------------------------------------------------------
int TasksModel::linhaPorUid(quint32 uid) const {
    for (int i = 0; i < m_linhas.size(); ++i)
        if (m_linhas[i].uid == uid) return i;
    return -1;
}

QModelIndex TasksModel::index(int row, int column, const QModelIndex &parent) const {
    if (column != 0 || row < 0) return QModelIndex();
    if (!parent.isValid()) return row < m_linhas.size() ? createIndex(row, 0, quintptr(0)) : QModelIndex();
    if (parent.internalId() != 0 || parent.row() >= m_linhas.size()) return QModelIndex();
    const Linha &l = m_linhas[parent.row()];
    if (l.janelas.size() > 1 && row < l.janelas.size()) return createIndex(row, 0, quintptr(l.uid));
    return QModelIndex();
}

QModelIndex TasksModel::parent(const QModelIndex &child) const {
    if (!child.isValid() || child.internalId() == 0) return QModelIndex();
    const int r = linhaPorUid(quint32(child.internalId()));
    return r < 0 ? QModelIndex() : createIndex(r, 0, quintptr(0));
}

int TasksModel::rowCount(const QModelIndex &parent) const {
    if (!parent.isValid()) return m_linhas.size();
    if (parent.internalId() != 0 || parent.row() >= m_linhas.size()) return 0;
    const int n = m_linhas[parent.row()].janelas.size();
    return n > 1 ? n : 0;
}

const TasksModel::Linha *TasksModel::linhaDe(const QModelIndex &idx) const {
    if (!idx.isValid()) return nullptr;
    const int r = idx.internalId() == 0 ? idx.row() : linhaPorUid(quint32(idx.internalId()));
    return (r >= 0 && r < m_linhas.size()) ? &m_linhas[r] : nullptr;
}

QVector<quint32> TasksModel::janelasDe(const QModelIndex &idx) const {
    const Linha *l = linhaDe(idx);
    if (!l) return {};
    if (idx.internalId() != 0) {
        if (idx.row() < l->janelas.size()) return {l->janelas[idx.row()]};
        return {};
    }
    return l->janelas;
}

QHash<int, QByteArray> TasksModel::roleNames() const {
    QHash<int, QByteArray> r = QAbstractItemModel::roleNames();
    const QMetaEnum e = QMetaEnum::fromType<Papeis>();
    for (int i = 0; i < e.keyCount(); ++i) r.insert(e.value(i), e.key(i));
    return r;
}

QVariant TasksModel::data(const QModelIndex &idx, int role) const {
    const Linha *l = linhaDe(idx);
    if (!l) return QVariant();
    const App *app = Catalogo::instancia()->porId(l->appId);
    const bool filho = idx.internalId() != 0;
    const QVector<quint32> wins = janelasDe(idx);
    const Janela *j = wins.size() == 1 ? &m_janelas.find(wins.first()).value() : nullptr;
    if (j && !m_janelas.contains(wins.first())) j = nullptr;
    const Janela *primeira = !l->janelas.isEmpty() && m_janelas.contains(l->janelas.first()) ? &m_janelas.find(l->janelas.first()).value() : nullptr;

    switch (role) {
    case Qt::DisplayRole:
        if (j) return j->titulo;
        if (app) return app->nome;
        if (primeira) return primeira->nomeApp;
        return l->appId;
    case Qt::DecorationRole:
        if (app && !app->icone.isEmpty()) return app->icone;
        if (j) return j->icone;
        if (primeira) return primeira->icone;
        return QStringLiteral("application-x-executable");
    case AppId: return l->appId;
    case AppName: return app ? app->nome : (primeira ? primeira->nomeApp : l->appId);
    case GenericName: return app ? app->nomeGenerico : QString();
    case LauncherUrl:
    case LauncherUrlWithoutIcon:
        if (!l->lancador.isEmpty()) return l->lancador;
        if (app) return QString(QStringLiteral("applications:") + app->id);
        return QString();
    case WinIdList: {
        QVariantList v;
        for (quint32 w : wins) v.append(quint32(w));
        return v;
    }
    case IsLauncher: return !filho && l->janelas.isEmpty() && !l->iniciando;
    case IsStartup: return !filho && l->janelas.isEmpty() && l->iniciando;
    case IsWindow: return !wins.isEmpty();
    case IsActive:
        for (quint32 w : wins) if (w == m_ativa) return true;
        return false;
    case IsMinimized: {
        if (wins.isEmpty()) return false;
        for (quint32 w : wins) if (!m_janelas.value(w).minimizada) return false;
        return true;
    }
    case IsMaximized: return j && j->maximizada;
    case IsFullScreen: return j && j->cheia;
    case IsGroupParent: return !filho && l->janelas.size() > 1;
    case ChildCount: return (!filho && l->janelas.size() > 1) ? l->janelas.size() : 0;
    case IsGroupable: return true;
    case IsDemandingAttention:
        for (quint32 w : wins) if (m_janelas.value(w).atencao) return true;
        return false;
    case AppPid: return wins.isEmpty() ? 0 : int(m_janelas.value(wins.first()).pid);
    case HasLauncher: return !l->lancador.isEmpty();
    case IsClosable: return !wins.isEmpty();
    case CanLaunchNewInstance: return app != nullptr;
    case SkipTaskbar: return false;
    case IsOnAllVirtualDesktops: return false;
    case StackingOrder: return wins.isEmpty() ? -1 : int(m_pilha.indexOf(wins.first()));
    }
    return QVariant();
}

QModelIndex TasksModel::makeModelIndex(int row, int childRow) const {
    if (row < 0 || row >= m_linhas.size()) return QModelIndex();
    const QModelIndex p = index(row, 0);
    return childRow < 0 ? p : index(childRow, 0, p);
}

// --- lançadores ---------------------------------------------------------------------------
void TasksModel::setLauncherList(const QStringList &lista) {
    QStringList limpa;
    QSet<QString> vistos;
    for (const QString &u : lista) {
        const QString id = idDe(u).toLower();
        if (u.isEmpty() || vistos.contains(id)) continue;
        vistos.insert(id);
        limpa << u;
    }
    if (limpa == m_lancadores) return;
    m_lancadores = limpa;
    Q_EMIT launcherListChanged();
    recalcular();
}

int TasksModel::launcherPosition(const QVariant &url) const {
    const QString id = idDe(url).toLower();
    if (id.isEmpty()) return -1;
    for (int i = 0; i < m_lancadores.size(); ++i)
        if (idDe(m_lancadores[i]).toLower() == id) return i;
    return -1;
}

bool TasksModel::requestAddLauncher(const QVariant &url) {
    QString u = url.metaType() == QMetaType::fromType<QUrl>() ? url.toUrl().toString() : url.toString();
    if (u.isEmpty()) return false;
    if (u.startsWith(QLatin1String("file://"))) {
        if (const App *a = Catalogo::instancia()->porCaminho(QUrl(u).toLocalFile())) u = QStringLiteral("applications:") + a->id;
    } else if (!u.contains(QLatin1Char(':')) && u.endsWith(QLatin1String(".desktop"))) {
        u = QStringLiteral("applications:") + u;
    }
    if (launcherPosition(u) != -1) return false;
    m_lancadores.append(u);
    Q_EMIT launcherListChanged();
    recalcular();
    return true;
}

bool TasksModel::requestRemoveLauncher(const QVariant &url) {
    const int p = launcherPosition(url);
    if (p < 0) return false;
    m_lancadores.removeAt(p);
    Q_EMIT launcherListChanged();
    recalcular();
    return true;
}

bool TasksModel::move(int de, int para, const QModelIndex &parent) {
    if (parent.isValid() || de == para || de < 0 || para < 0 || de >= m_linhas.size() || para >= m_linhas.size()) return false;
    const int pd = m_lancadores.indexOf(m_linhas[de].lancador);
    const int pp = m_lancadores.indexOf(m_linhas[para].lancador);
    if (pd < 0 || pp < 0) return false;
    beginMoveRows(QModelIndex(), de, de, QModelIndex(), para > de ? para + 1 : para);
    m_linhas.move(de, para);
    endMoveRows();
    m_lancadores.move(pd, pp);
    Q_EMIT launcherListChanged();
    return true;
}

void TasksModel::syncLaunchers() { Q_EMIT launcherListChanged(); }

// --- ações --------------------------------------------------------------------------------
void TasksModel::ativarJanela(quint32 w) { Gestor::instancia()->ativar(w); }

void TasksModel::lancarLinha(const Linha &l) {
    qint64 pid = 0;
    if (Catalogo::instancia()->porId(l.appId)) pid = Catalogo::instancia()->lancar(l.appId);
    else if (l.lancador.startsWith(QLatin1String("file://"))) pid = Catalogo::instancia()->lancarArquivo(QUrl(l.lancador).toLocalFile());
    if (!pid) return;
    m_pidApp.insert(quint32(pid), l.appId);
    m_iniciando.insert(l.appId, QDateTime::currentMSecsSinceEpoch());
    m_limpaIniciando.start();
    agendar();
}

void TasksModel::requestActivate(const QModelIndex &idx) {
    const Linha *l = linhaDe(idx);
    if (!l) return;
    const QVector<quint32> wins = janelasDe(idx);
    if (wins.isEmpty()) {
        if (idx.internalId() == 0) lancarLinha(*l);
        return;
    }
    if (wins.size() == 1) { ativarJanela(wins.first()); return; }
    // grupo: se uma já está ativa, passa à seguinte; senão a que está mais à frente
    const int ativa = wins.indexOf(m_ativa);
    if (ativa >= 0) { ativarJanela(wins[(ativa + 1) % wins.size()]); return; }
    quint32 melhor = wins.first();
    int pos = -1;
    for (quint32 w : wins) {
        const int p = m_pilha.indexOf(w);
        if (p > pos) { pos = p; melhor = w; }
    }
    ativarJanela(melhor);
}

void TasksModel::requestNewInstance(const QModelIndex &idx) {
    if (const Linha *l = linhaDe(idx)) lancarLinha(*l);
}

void TasksModel::requestOpenUrls(const QModelIndex &idx, const QVariantList &urls) {
    const Linha *l = linhaDe(idx);
    if (!l) return;
    QStringList u;
    for (const QVariant &v : urls) u << (v.metaType() == QMetaType::fromType<QUrl>() ? v.toUrl().toString() : v.toString());
    Catalogo::instancia()->lancar(l->appId, QString(), u);
}

void TasksModel::requestClose(const QModelIndex &idx) {
    for (quint32 w : janelasDe(idx)) Gestor::instancia()->fechar(w);
}

void TasksModel::requestToggleMinimized(const QModelIndex &idx) {
    const QVector<quint32> wins = janelasDe(idx);
    if (wins.isEmpty()) return;
    bool todas = true;
    for (quint32 w : wins) todas &= m_janelas.value(w).minimizada;
    for (quint32 w : wins) {
        if (todas) ativarJanela(w);
        else Gestor::instancia()->minimizar(w, true);
    }
}

void TasksModel::requestToggleMaximized(const QModelIndex &idx) {
    for (quint32 w : janelasDe(idx)) {
        const Gestor::Tarefa *t = Gestor::instancia()->tarefa(w);
        if (t) Gestor::instancia()->maximizar(w, !t->maximizada);
    }
}

// para onde a janela "voa" ao minimizar: a animação de minimizar ainda não existe na Gravidade-wl
void TasksModel::requestPublishDelegateGeometry(const QModelIndex &, const QRect &, QObject *) {}

void TasksModel::requestActivateByPosition(int posicao) {
    if (posicao >= 1 && posicao <= m_linhas.size()) requestActivate(makeModelIndex(posicao - 1));
}
