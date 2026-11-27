// CarinaeOS — Gestor: a ligação da Aurora (aurora-wl) à Gravidade-wl, pelo nosso protocolo carinae-shell-v1.
//
// Substitui o x11.h/x11.cpp da Aurora X11. Faz duas coisas:
//   1) as janelas da própria Aurora (papel de parede, barra, Dock, avisos, Launchpad…) ficam peças do
//      ambiente: sem moldura, onde o QML as põe, na camada certa, com o teclado só quando devem;
//   2) a lista das janelas abertas (para a Dock, a Visão geral e o título da barra), e os pedidos
//      sobre elas (ativar, minimizar, maximizar, fechar).
// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once

#include <climits>

#include <functional>

#include <QHash>
#include <QImage>
#include <QObject>
#include <QPointer>
#include <QString>
#include <QVector>
#include <QWindow>

struct wl_display;
struct wl_registry;
struct wl_surface;
struct wl_array;
struct wl_shm;
struct wl_shm_pool;
struct wl_buffer;
struct carinae_capture_v1;
struct carinae_shell_v1;
struct carinae_shell_surface_v1;
struct carinae_task_manager_v1;
struct carinae_task_v1;

class Gestor : public QObject {
    Q_OBJECT
public:
    // os papéis (os mesmos números do protocolo)
    enum Papel { Sobreposicao = 0, Fundo = 1, Painel = 2, Aviso = 3 };
    enum Borda { Nenhuma = 0, Cima = 1, Baixo = 2 };

    struct Tarefa {
        quint32 id = 0;
        QString titulo, appId;
        quint32 pid = 0;
        bool ativa = false, minimizada = false, maximizada = false, cheia = false, atencao = false;
        quint32 area = 0;               // a área de trabalho onde está
        qint64 ativadaEm = 0;           // para a ordem "da mais recente para a mais antiga"
    };

    static Gestor *instancia();
    // liga-se à Gravidade-wl; false se a sessão não for a nossa (não há carinae_shell_v1)
    bool ligar();
    bool ligado() const { return m_shell != nullptr; }

    // --- as janelas da Aurora ---
    void definirPapel(QWindow *janela, Papel papel);
    void reservar(QWindow *janela, Borda borda, int tamanho);
    void focar(QWindow *janela);

    // --- as janelas dos aplicativos ---
    QVector<quint32> ordem() const;                 // pela ordem em que abriram
    QVector<quint32> pilha() const;                 // da ativada há mais tempo para a mais recente
    const Tarefa *tarefa(quint32 id) const;
    quint32 ativa() const { return m_ativa; }
    void ativar(quint32 id);
    void minimizar(quint32 id, bool sim);
    void maximizar(quint32 id, bool sim);
    void fechar(quint32 id);
    void alternarMesa();
    void levarParaArea(quint32 id, quint32 area);

    // --- áreas de trabalho ---
    quint32 area() const { return m_area; }
    quint32 numAreas() const { return m_numAreas; }
    void irParaArea(quint32 n);
    void definirNumAreas(quint32 n);
    void apagarArea(quint32 n);

    // --- miniaturas: uma fotografia da janela; "depois" recebe a imagem (vazia se falhou) ---
    void capturar(quint32 id, QObject *contexto, std::function<void(const QImage &)> depois);

    // --- zonas (arrastar com Shift): [zona acesa (-1 nenhuma), x, y, largura, altura] ou vazio ---
    QVector<int> zonas() const { return m_zonas; }

    // --- o rato em todo o ecrã (canto ativo, agitar o cursor) ---
    void seguirRato(bool sim);
    QPoint rato() const { return m_rato; }

    // --- luz noturna e brilho (gama de cada cor e brilho, 1.0 = normal) ---
    void definirGama(double vermelho, double verde, double azul, double brilho);

    // --- Alt+Tab (a Gravidade-wl escolhe, a Aurora desenha) ---
    QVector<quint32> alternar() const { return m_alternar; }
    int alternarIndice() const { return m_alternarIndice; }

Q_SIGNALS:
    void tarefasMudaram();              // abriu ou fechou uma janela
    void tarefaMudou(quint32 id);       // título, aplicativo ou estado
    void ativaMudou();
    void areasMudaram();
    void alternarMudou();
    void zonasMudaram();

protected:
    bool eventFilter(QObject *obj, QEvent *ev) override;

private:
    explicit Gestor(QObject *parent = nullptr);

    struct EstadoJanela {
        Papel papel = Sobreposicao;
        bool papelDado = false;         // a Aurora disse qual é (senão: sobreposição)
        Borda borda = Nenhuma;
        int reserva = 0;
        QPoint posicao{INT_MIN, INT_MIN};
        wl_surface *superficie = nullptr;
        carinae_shell_surface_v1 *objeto = nullptr;
        bool ligada = false;            // sinais do QWindow já ligados
        bool focarQuandoPuder = false;
    };
    EstadoJanela &estado(QWindow *janela);
    void garantir(QWindow *janela);     // cria (ou refaz) o carinae_shell_surface_v1 desta janela
    void largar(QWindow *janela);
    void enviarPosicao(QWindow *janela);
    void flush();

    // chamadas do protocolo (C)
    static void registoGlobal(void *dados, wl_registry *r, uint32_t nome, const char *interface, uint32_t versao);
    static void registoSaiu(void *dados, wl_registry *r, uint32_t nome);
    static void tarefaNova(void *dados, carinae_task_manager_v1 *g, carinae_task_v1 *t);
    static void tarefaId(void *dados, carinae_task_v1 *t, uint32_t id);
    static void tarefaTitulo(void *dados, carinae_task_v1 *t, const char *titulo);
    static void tarefaApp(void *dados, carinae_task_v1 *t, const char *app);
    static void tarefaPid(void *dados, carinae_task_v1 *t, uint32_t pid);
    static void tarefaEstado(void *dados, carinae_task_v1 *t, uint32_t estado);
    static void tarefaArea(void *dados, carinae_task_v1 *t, uint32_t area);
    static void shellAlternar(void *dados, carinae_shell_v1 *s, struct wl_array *ids, uint32_t indice);
    static void shellAreas(void *dados, carinae_shell_v1 *s, uint32_t atual, uint32_t num);
    static void shellZonas(void *dados, carinae_shell_v1 *s, int32_t acesa, int32_t x, int32_t y, int32_t w, int32_t h);
    static void shellRato(void *dados, carinae_shell_v1 *s, int32_t x, int32_t y);
    static void capturaTamanho(void *dados, carinae_capture_v1 *c, uint32_t w, uint32_t h);
    static void capturaPronta(void *dados, carinae_capture_v1 *c);
    static void capturaFalhou(void *dados, carinae_capture_v1 *c);

    struct Captura {
        QPointer<QObject> contexto;
        std::function<void(const QImage &)> depois;
        int fd = -1;
        void *memoria = nullptr;
        size_t tamanho = 0;
        int largura = 0, altura = 0, passo = 0;
        wl_shm_pool *pool = nullptr;
        wl_buffer *buffer = nullptr;
    };
    void acabarCaptura(carinae_capture_v1 *c, const QImage &img);
    QHash<carinae_capture_v1 *, Captura *> m_capturas;
    wl_shm *m_shm = nullptr;
    static void tarefaFeita(void *dados, carinae_task_v1 *t);
    static void tarefaFechada(void *dados, carinae_task_v1 *t);

    struct Pendente { Tarefa t; bool nova = true; };

    wl_display *m_display = nullptr;
    wl_registry *m_registo = nullptr;
    carinae_shell_v1 *m_shell = nullptr;
    uint32_t m_nomeShell = 0;
    carinae_task_manager_v1 *m_tarefas = nullptr;
    QHash<QWindow *, EstadoJanela> m_janelas;
    QHash<carinae_task_v1 *, Pendente> m_objetos;   // o que já chegou de cada janela
    QHash<quint32, carinae_task_v1 *> m_porId;
    QHash<quint32, Tarefa> m_lista;                 // as janelas completas (depois do primeiro done)
    quint32 m_ativa = 0;
    qint64 m_relogio = 0;
    quint32 m_area = 0, m_numAreas = 1;
    QVector<quint32> m_alternar;
    int m_alternarIndice = 0;
    QVector<int> m_zonas;
    QPoint m_rato;
    bool m_seguirRato = false;
};
