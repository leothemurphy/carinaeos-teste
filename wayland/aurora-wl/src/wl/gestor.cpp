// SPDX-License-Identifier: GPL-2.0-or-later
#include "gestor.h"

#include <QDateTime>
#include <QEvent>
#include <QGuiApplication>
#include <QPlatformSurfaceEvent>
#include <QTextStream>
#include <qpa/qplatformnativeinterface.h>

#include <algorithm>
#include <cstring>

#include <sys/mman.h>
#include <unistd.h>

#include <wayland-client.h>
#include "carinae-shell-v1-client-protocol.h"

Gestor *Gestor::instancia() {
    static Gestor *g = new Gestor;
    return g;
}

Gestor::Gestor(QObject *parent) : QObject(parent) {}

void Gestor::flush() {
    if (m_display) wl_display_flush(m_display);
}

// --- ligar ----------------------------------------------------------------------------------------
void Gestor::registoGlobal(void *dados, wl_registry *r, uint32_t nome, const char *interface, uint32_t versao) {
    auto *g = static_cast<Gestor *>(dados);
    if (std::strcmp(interface, carinae_shell_v1_interface.name) == 0 && !g->m_shell) {
        g->m_shell = static_cast<carinae_shell_v1 *>(wl_registry_bind(r, nome, &carinae_shell_v1_interface, std::min<uint32_t>(versao, 1)));
        g->m_nomeShell = nome;
        static const carinae_shell_v1_listener ouvirShell = {&Gestor::shellAlternar, &Gestor::shellAreas,
                                                             &Gestor::shellZonas, &Gestor::shellRato};
        carinae_shell_v1_add_listener(g->m_shell, &ouvirShell, g);
    } else if (std::strcmp(interface, wl_shm_interface.name) == 0 && !g->m_shm) {
        // memória partilhada para receber as fotografias das janelas
        g->m_shm = static_cast<wl_shm *>(wl_registry_bind(r, nome, &wl_shm_interface, 1));
    }
}

void Gestor::registoSaiu(void *dados, wl_registry *, uint32_t nome) {
    auto *g = static_cast<Gestor *>(dados);
    if (nome == g->m_nomeShell)
        QTextStream(stderr) << "aurora-wl: a Gravidade-wl tirou o carinae_shell_v1\n";
}

bool Gestor::ligar() {
    if (m_shell) return true;
    if (!QGuiApplication::platformName().startsWith(QLatin1String("wayland"))) return false;
    QPlatformNativeInterface *ni = QGuiApplication::platformNativeInterface();
    if (!ni) return false;
    m_display = static_cast<wl_display *>(ni->nativeResourceForIntegration("wl_display"));
    if (!m_display) return false;

    static const wl_registry_listener ouvirRegisto = {&Gestor::registoGlobal, &Gestor::registoSaiu};
    m_registo = wl_display_get_registry(m_display);
    wl_registry_add_listener(m_registo, &ouvirRegisto, this);
    wl_display_roundtrip(m_display);
    if (!m_shell) return false;

    static const carinae_task_manager_v1_listener ouvirGestor = {&Gestor::tarefaNova};
    m_tarefas = carinae_shell_v1_get_task_manager(m_shell);
    carinae_task_manager_v1_add_listener(m_tarefas, &ouvirGestor, this);
    wl_display_roundtrip(m_display);       // as janelas que já estavam abertas

    // todas as janelas da Aurora passam por aqui quando aparecem ou desaparecem
    qApp->installEventFilter(this);
    const auto janelas = QGuiApplication::allWindows();
    for (QWindow *w : janelas)
        if (w->isVisible()) garantir(w);
    return true;
}

// --- as janelas da Aurora -------------------------------------------------------------------------
Gestor::EstadoJanela &Gestor::estado(QWindow *janela) {
    auto it = m_janelas.find(janela);
    if (it == m_janelas.end()) it = m_janelas.insert(janela, EstadoJanela{});
    return *it;
}

bool Gestor::eventFilter(QObject *obj, QEvent *ev) {
    if (!obj->isWindowType()) return false;
    auto *w = static_cast<QWindow *>(obj);
    switch (ev->type()) {
    case QEvent::Show:
    case QEvent::Expose:
        // o Qt cria a superfície (e o papel xdg) ao mostrar; o primeiro desenho vem depois do Expose,
        // por isso o papel chega à Gravidade-wl antes de a janela aparecer
        garantir(w);
        break;
    case QEvent::Hide:
        largar(w);
        break;
    case QEvent::PlatformSurface:
        if (static_cast<QPlatformSurfaceEvent *>(ev)->surfaceEventType() == QPlatformSurfaceEvent::SurfaceAboutToBeDestroyed)
            largar(w);
        break;
    default:
        break;
    }
    return false;
}

void Gestor::garantir(QWindow *w) {
    if (!m_shell || !w || !w->isTopLevel()) return;
    QPlatformNativeInterface *ni = QGuiApplication::platformNativeInterface();
    auto *sup = static_cast<wl_surface *>(ni ? ni->nativeResourceForWindow("surface", w) : nullptr);
    if (!sup) return;
    EstadoJanela &e = estado(w);
    if (!e.ligada) {
        e.ligada = true;
        connect(w, &QWindow::xChanged, this, [this, w] { enviarPosicao(w); });
        connect(w, &QWindow::yChanged, this, [this, w] { enviarPosicao(w); });
        connect(w, &QObject::destroyed, this, [this, w] {
            auto it = m_janelas.find(w);
            if (it == m_janelas.end()) return;
            if (it->objeto) carinae_shell_surface_v1_destroy(it->objeto);
            m_janelas.erase(it);
            flush();
        });
    }
    if (e.objeto && e.superficie == sup) return;
    if (e.objeto) carinae_shell_surface_v1_destroy(e.objeto);
    e.superficie = sup;
    e.objeto = carinae_shell_v1_get_shell_surface(m_shell, sup);
    carinae_shell_surface_v1_set_role(e.objeto, uint32_t(e.papel));
    carinae_shell_surface_v1_set_keyboard(e.objeto, (w->flags() & Qt::WindowDoesNotAcceptFocus)
                                                        ? CARINAE_SHELL_SURFACE_V1_KEYBOARD_NONE
                                                        : CARINAE_SHELL_SURFACE_V1_KEYBOARD_ON_DEMAND);
    if (e.reserva > 0) carinae_shell_surface_v1_set_exclusive_zone(e.objeto, uint32_t(e.borda), e.reserva);
    e.posicao = QPoint(INT_MIN, INT_MIN);
    enviarPosicao(w);
    if (e.focarQuandoPuder) {
        e.focarQuandoPuder = false;
        carinae_shell_surface_v1_focus(e.objeto);
    }
    flush();
}

void Gestor::largar(QWindow *w) {
    auto it = m_janelas.find(w);
    if (it == m_janelas.end() || !it->objeto) return;
    carinae_shell_surface_v1_destroy(it->objeto);
    it->objeto = nullptr;
    it->superficie = nullptr;
    flush();
}

void Gestor::enviarPosicao(QWindow *w) {
    auto it = m_janelas.find(w);
    if (it == m_janelas.end() || !it->objeto) return;
    // as mesmas coordenadas que o QML usa (as do QScreen, que o Qt tira do xdg-output da Gravidade-wl)
    const QPoint p = w->geometry().topLeft();
    if (p == it->posicao) return;
    it->posicao = p;
    carinae_shell_surface_v1_set_position(it->objeto, p.x(), p.y());
    flush();
}

void Gestor::definirPapel(QWindow *janela, Papel papel) {
    if (!janela) return;
    EstadoJanela &e = estado(janela);
    e.papelDado = true;
    if (e.papel == papel && e.objeto) return;
    e.papel = papel;
    if (e.objeto) {
        carinae_shell_surface_v1_set_role(e.objeto, uint32_t(papel));
        flush();
    } else if (janela->isVisible()) {
        garantir(janela);
    }
}

void Gestor::reservar(QWindow *janela, Borda borda, int tamanho) {
    if (!janela) return;
    EstadoJanela &e = estado(janela);
    if (tamanho < 0) tamanho = 0;
    if (e.borda == borda && e.reserva == tamanho) return;
    e.borda = borda;
    e.reserva = tamanho;
    if (e.objeto) {
        carinae_shell_surface_v1_set_exclusive_zone(e.objeto, uint32_t(borda), tamanho);
        flush();
    }
}

void Gestor::focar(QWindow *janela) {
    if (!janela) return;
    EstadoJanela &e = estado(janela);
    if (e.objeto) {
        carinae_shell_surface_v1_focus(e.objeto);
        flush();
    } else {
        e.focarQuandoPuder = true;
    }
}

// --- as janelas dos aplicativos -------------------------------------------------------------------
void Gestor::tarefaNova(void *dados, carinae_task_manager_v1 *, carinae_task_v1 *t) {
    auto *g = static_cast<Gestor *>(dados);
    static const carinae_task_v1_listener ouvir = {
        &Gestor::tarefaId, &Gestor::tarefaTitulo, &Gestor::tarefaApp, &Gestor::tarefaPid,
        &Gestor::tarefaEstado, &Gestor::tarefaArea, &Gestor::tarefaFeita, &Gestor::tarefaFechada,
    };
    carinae_task_v1_add_listener(t, &ouvir, g);
    g->m_objetos.insert(t, Pendente{});
}

void Gestor::tarefaId(void *dados, carinae_task_v1 *t, uint32_t id) {
    static_cast<Gestor *>(dados)->m_objetos[t].t.id = id;
}

void Gestor::tarefaTitulo(void *dados, carinae_task_v1 *t, const char *titulo) {
    static_cast<Gestor *>(dados)->m_objetos[t].t.titulo = QString::fromUtf8(titulo);
}

void Gestor::tarefaApp(void *dados, carinae_task_v1 *t, const char *app) {
    static_cast<Gestor *>(dados)->m_objetos[t].t.appId = QString::fromUtf8(app);
}

void Gestor::tarefaPid(void *dados, carinae_task_v1 *t, uint32_t pid) {
    static_cast<Gestor *>(dados)->m_objetos[t].t.pid = pid;
}

void Gestor::tarefaEstado(void *dados, carinae_task_v1 *t, uint32_t e) {
    Tarefa &x = static_cast<Gestor *>(dados)->m_objetos[t].t;
    x.ativa = e & CARINAE_TASK_V1_STATE_ACTIVE;
    x.minimizada = e & CARINAE_TASK_V1_STATE_MINIMIZED;
    x.maximizada = e & CARINAE_TASK_V1_STATE_MAXIMIZED;
    x.cheia = e & CARINAE_TASK_V1_STATE_FULLSCREEN;
    x.atencao = e & CARINAE_TASK_V1_STATE_ATTENTION;
}

void Gestor::tarefaArea(void *dados, carinae_task_v1 *t, uint32_t area) {
    static_cast<Gestor *>(dados)->m_objetos[t].t.area = area;
}

void Gestor::shellAreas(void *dados, carinae_shell_v1 *, uint32_t atual, uint32_t num) {
    auto *g = static_cast<Gestor *>(dados);
    if (g->m_area == atual && g->m_numAreas == num) return;
    g->m_area = atual;
    g->m_numAreas = qMax<quint32>(1, num);
    Q_EMIT g->areasMudaram();
}

void Gestor::shellAlternar(void *dados, carinae_shell_v1 *, struct wl_array *ids, uint32_t indice) {
    auto *g = static_cast<Gestor *>(dados);
    QVector<quint32> v;
    const auto *p = static_cast<const uint32_t *>(ids->data);
    for (size_t i = 0; i < ids->size / sizeof(uint32_t); ++i) v.append(p[i]);
    g->m_alternar = v;
    g->m_alternarIndice = int(indice);
    Q_EMIT g->alternarMudou();
}

void Gestor::tarefaFeita(void *dados, carinae_task_v1 *t) {
    auto *g = static_cast<Gestor *>(dados);
    auto it = g->m_objetos.find(t);
    if (it == g->m_objetos.end() || !it->t.id) return;
    const bool nova = it->nova;
    it->nova = false;
    Tarefa &n = it->t;
    const Tarefa antes = g->m_lista.value(n.id);
    if (nova || (n.ativa && !antes.ativa)) n.ativadaEm = ++g->m_relogio;
    else n.ativadaEm = antes.ativadaEm;
    g->m_lista.insert(n.id, n);
    g->m_porId.insert(n.id, t);

    quint32 ativa = g->m_ativa;
    if (n.ativa) ativa = n.id;
    else if (g->m_ativa == n.id) ativa = 0;

    if (nova) Q_EMIT g->tarefasMudaram();
    else Q_EMIT g->tarefaMudou(n.id);
    if (ativa != g->m_ativa) {
        g->m_ativa = ativa;
        Q_EMIT g->ativaMudou();
    }
}

void Gestor::tarefaFechada(void *dados, carinae_task_v1 *t) {
    auto *g = static_cast<Gestor *>(dados);
    const quint32 id = g->m_objetos.value(t).t.id;
    g->m_objetos.remove(t);
    carinae_task_v1_destroy(t);
    if (!id) return;
    g->m_lista.remove(id);
    g->m_porId.remove(id);
    Q_EMIT g->tarefasMudaram();
    if (g->m_ativa == id) {
        g->m_ativa = 0;
        Q_EMIT g->ativaMudou();
    }
}

QVector<quint32> Gestor::ordem() const {
    QVector<quint32> v(m_lista.keyBegin(), m_lista.keyEnd());
    std::sort(v.begin(), v.end());
    return v;
}

QVector<quint32> Gestor::pilha() const {
    QVector<quint32> v = ordem();
    std::stable_sort(v.begin(), v.end(), [this](quint32 a, quint32 b) {
        return m_lista.value(a).ativadaEm < m_lista.value(b).ativadaEm;
    });
    return v;
}

const Gestor::Tarefa *Gestor::tarefa(quint32 id) const {
    auto it = m_lista.constFind(id);
    return it == m_lista.constEnd() ? nullptr : &it.value();
}

void Gestor::ativar(quint32 id) {
    if (carinae_task_v1 *t = m_porId.value(id)) { carinae_task_v1_activate(t); flush(); }
}

void Gestor::minimizar(quint32 id, bool sim) {
    if (carinae_task_v1 *t = m_porId.value(id)) { carinae_task_v1_set_minimized(t, sim ? 1 : 0); flush(); }
}

void Gestor::maximizar(quint32 id, bool sim) {
    if (carinae_task_v1 *t = m_porId.value(id)) { carinae_task_v1_set_maximized(t, sim ? 1 : 0); flush(); }
}

void Gestor::fechar(quint32 id) {
    if (carinae_task_v1 *t = m_porId.value(id)) { carinae_task_v1_close(t); flush(); }
}

void Gestor::alternarMesa() {
    if (m_shell) { carinae_shell_v1_toggle_desktop(m_shell); flush(); }
}

void Gestor::levarParaArea(quint32 id, quint32 area) {
    if (carinae_task_v1 *t = m_porId.value(id)) { carinae_task_v1_set_workspace(t, area); flush(); }
}

void Gestor::irParaArea(quint32 n) {
    if (m_shell) { carinae_shell_v1_set_workspace(m_shell, n); flush(); }
}

void Gestor::definirNumAreas(quint32 n) {
    if (m_shell) { carinae_shell_v1_set_workspace_count(m_shell, n); flush(); }
}

void Gestor::apagarArea(quint32 n) {
    if (m_shell) { carinae_shell_v1_remove_workspace(m_shell, n); flush(); }
}

// --- miniaturas --------------------------------------------------------------------------------
void Gestor::capturar(quint32 id, QObject *contexto, std::function<void(const QImage &)> depois) {
    carinae_task_v1 *t = m_porId.value(id);
    if (!t || !m_shm) { if (depois) depois(QImage()); return; }
    static const carinae_capture_v1_listener ouvir = {&Gestor::capturaTamanho, &Gestor::capturaPronta, &Gestor::capturaFalhou};
    carinae_capture_v1 *c = carinae_task_v1_capture(t);
    auto *cap = new Captura;
    cap->contexto = contexto;
    cap->depois = std::move(depois);
    m_capturas.insert(c, cap);
    carinae_capture_v1_add_listener(c, &ouvir, this);
    flush();
}

void Gestor::capturaTamanho(void *dados, carinae_capture_v1 *c, uint32_t w, uint32_t h) {
    auto *g = static_cast<Gestor *>(dados);
    Captura *cap = g->m_capturas.value(c);
    if (!cap) return;
    if (w == 0 || h == 0 || w > 16384 || h > 16384) { g->acabarCaptura(c, QImage()); return; }
    cap->largura = int(w);
    cap->altura = int(h);
    cap->passo = int(w) * 4;
    cap->tamanho = size_t(cap->passo) * h;
    cap->fd = memfd_create("carinae-miniatura", MFD_CLOEXEC);
    if (cap->fd < 0 || ftruncate(cap->fd, off_t(cap->tamanho)) != 0) { g->acabarCaptura(c, QImage()); return; }
    cap->memoria = mmap(nullptr, cap->tamanho, PROT_READ | PROT_WRITE, MAP_SHARED, cap->fd, 0);
    if (cap->memoria == MAP_FAILED) { cap->memoria = nullptr; g->acabarCaptura(c, QImage()); return; }
    cap->pool = wl_shm_create_pool(g->m_shm, cap->fd, int32_t(cap->tamanho));
    cap->buffer = wl_shm_pool_create_buffer(cap->pool, 0, cap->largura, cap->altura, cap->passo, WL_SHM_FORMAT_ARGB8888);
    carinae_capture_v1_copy(c, cap->buffer);
    g->flush();
}

void Gestor::capturaPronta(void *dados, carinae_capture_v1 *c) {
    auto *g = static_cast<Gestor *>(dados);
    Captura *cap = g->m_capturas.value(c);
    if (!cap || !cap->memoria) { g->acabarCaptura(c, QImage()); return; }
    // ARGB8888 do Wayland = QImage::Format_ARGB32_Premultiplied (copiada: a memória vai ser libertada)
    const QImage img = QImage(static_cast<const uchar *>(cap->memoria), cap->largura, cap->altura, cap->passo,
                              QImage::Format_ARGB32_Premultiplied).copy();
    g->acabarCaptura(c, img);
}

void Gestor::capturaFalhou(void *dados, carinae_capture_v1 *c) {
    static_cast<Gestor *>(dados)->acabarCaptura(c, QImage());
}

void Gestor::acabarCaptura(carinae_capture_v1 *c, const QImage &img) {
    Captura *cap = m_capturas.take(c);
    carinae_capture_v1_destroy(c);
    if (!cap) return;
    if (cap->buffer) wl_buffer_destroy(cap->buffer);
    if (cap->pool) wl_shm_pool_destroy(cap->pool);
    if (cap->memoria) munmap(cap->memoria, cap->tamanho);
    if (cap->fd >= 0) close(cap->fd);
    flush();
    if (cap->contexto && cap->depois) cap->depois(img);
    delete cap;
}

// --- zonas, rato e luz noturna -------------------------------------------------------------------
void Gestor::shellZonas(void *dados, carinae_shell_v1 *, int32_t acesa, int32_t x, int32_t y, int32_t w, int32_t h) {
    auto *g = static_cast<Gestor *>(dados);
    QVector<int> z;
    if (w > 0 && h > 0) z = {acesa, x, y, w, h};
    if (z == g->m_zonas) return;
    g->m_zonas = z;
    Q_EMIT g->zonasMudaram();
}

void Gestor::shellRato(void *dados, carinae_shell_v1 *, int32_t x, int32_t y) {
    static_cast<Gestor *>(dados)->m_rato = QPoint(x, y);
}

void Gestor::seguirRato(bool sim) {
    if (!m_shell || sim == m_seguirRato) return;
    m_seguirRato = sim;
    carinae_shell_v1_set_pointer_tracking(m_shell, sim ? 1 : 0);
    flush();
}

void Gestor::definirGama(double vermelho, double verde, double azul, double brilho) {
    if (!m_shell) return;
    auto mil = [](double v) { return uint32_t(qBound(0.1, v, 1.0) * 1000.0 + 0.5); };
    carinae_shell_v1_set_gamma(m_shell, mil(vermelho), mil(verde), mil(azul), mil(brilho));
    flush();
}
