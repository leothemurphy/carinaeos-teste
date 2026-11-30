/*
 * CarinaeOS — Gravidade-wl: o gestor de janelas do CarinaeOS para Wayland.
 *
 * Feito por nós sobre o wlroots (a biblioteca que fala com a placa gráfica, o teclado, o rato e os
 * monitores — o mesmo papel que o xcb tem na Gravidade de hoje). Nada do KDE nem do GNOME.
 *
 * Fase 1: janelas, foco, mover, redimensionar, maximizar, ecrã inteiro, alternar, fechar.
 * Fase 2: as molduras do CarinaeOS (barra de título com os botões em caixinha, iguais aos da Gravidade X11),
 *         redimensionar pelas bordas, duplo clique no título, metades do ecrã, minimizar.
 * Fase 3: a Aurora (aurora-wl) dentro da sessão nova, pelo nosso protocolo carinae-shell-v1 (protocolos/):
 *         papel de parede, barra, Dock, avisos e Launchpad nas camadas certas, espaço reservado pelos
 *         painéis, a lista das janelas para a Dock e "mostrar a área de trabalho".
 * Fase 3c: áreas de trabalho e o Alt+Tab (a Gravidade-wl escolhe, a Aurora desenha), como no X11;
 *          miniaturas das janelas; zonas (arrastar com Shift) e encaixar ao largar nas bordas do ecrã;
 *          a posição do rato para o canto ativo; luz noturna e brilho (gama dos monitores).
 * Fase 4:  o bloqueio do ecrã (protocolo nosso carinae-lock-v1 com o carinae-bloqueio-wl): a Gravidade-wl
 *          tapa tudo e só dá o teclado e o rato ao ecrã de bloqueio; se ele cair, continua bloqueada.
 *          A captura e a gravação do ecrã (carinae-screenshot-v1, só para o carinae-captura-wl); Print.
 *          A energia (carinae-power-v1, só para o carinae-energia-wl): há quanto tempo ninguém mexe, apagar e
 *          acender os monitores; o idle-inhibit padrão (vídeos no Firefox/Chrome/mpv não deixam apagar).
 *          Os monitores (carinae-output-v1, só para o carinae-monitores-wl, que a ferramenta Telas usa):
 *          resolução, frequência, posição, rotação, ligar/desligar — no lugar do xrandr.
 *          O teclado e o rato como escolhidos nas Configurações (~/.config/carinaeos/teclado.json e
 *          rato.json, só lidos): disposições, Num Lock, repetição; velocidade, rolagem natural, canhoto,
 *          tocar para clicar — no lugar do setxkbmap, xset e xinput. Mudam na hora (inotify).
 *          Os comandos dos nossos programas (no lugar do xdotool e do xrandr):
 *              gravidade-wl --enviar colar | encaixar-esq | encaixar-dir | maximizar | gama V A Z BRILHO
 *          (só do mesmo utilizador; um socket em $XDG_RUNTIME_DIR, por cada sessão).
 * Regra do projeto: SEM Xwayland por omissão — os programas são nativos Wayland (os nossos são refeitos;
 * nada de X11 "por baixo"). O suporte existe só para quem o ligar à mão (--com-x11), não é usado pelo CarinaeOS.
 *
 * Teclas (dentro da janela de teste usa-se Ctrl+Alt; na sessão própria será a tecla Windows):
 *     Enter terminal · Q fechar · Tab alternar · ↑ maximizar/repor · ↓ repor ou minimizar
 *     ← → metade esquerda/direita · F ecrã inteiro · H minimizar · Esc sair
 *     L bloquear o ecrã · P captura · G gravar o ecrã · Espaço Launchpad (Aurora) · D mostrar a área de trabalho · PgUp/PgDn área de cima/baixo (+Shift leva a janela)
 *     Alt+Tab (Ctrl+Alt+Tab na janela de teste): alternar, com o painel da Aurora
 *     + botão esquerdo: mover   ·   + botão direito: redimensionar
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#define _GNU_SOURCE          /* accept4, SO_PEERCRED (os comandos) */
#include <assert.h>
#include <cairo.h>
#include <drm_fourcc.h>
#include <getopt.h>
#include <limits.h>
#include <math.h>
#include <signal.h>
#include <sys/wait.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <wayland-server-core.h>
#include <wlr/backend.h>
#include <wlr/backend/session.h>
#include <wlr/config.h>
#if WLR_HAS_LIBINPUT_BACKEND
#include <libinput.h>
#include <wlr/backend/libinput.h>
#endif
#include <strings.h>
#include <sys/inotify.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <sys/time.h>
#include <sys/stat.h>
#include <unistd.h>
#include <wlr/interfaces/wlr_buffer.h>
#include <wlr/interfaces/wlr_keyboard.h>   /* wlr_keyboard_notify_modifiers (o Num Lock ao entrar) */
#include <wlr/render/allocator.h>
#include <wlr/render/wlr_renderer.h>
#include <wlr/render/wlr_texture.h>
#include <wlr/types/wlr_buffer.h>
#include <wlr/types/wlr_cursor.h>
#include <wlr/types/wlr_compositor.h>
#include <wlr/types/wlr_data_device.h>
#include <wlr/types/wlr_input_device.h>
#include <wlr/types/wlr_keyboard.h>
#include <wlr/types/wlr_output.h>
#include <wlr/types/wlr_output_layout.h>
#include <wlr/types/wlr_pointer.h>
#include <wlr/types/wlr_damage_ring.h>
#include <wlr/types/wlr_idle_inhibit_v1.h>
#include <wlr/types/wlr_scene.h>
#include <wlr/types/wlr_screencopy_v1.h>        /* acesso remoto (wayvnc): ver o ecrã */
#include <wlr/types/wlr_virtual_keyboard_v1.h>  /* acesso remoto (wayvnc): teclado à distância */
#include <wlr/types/wlr_virtual_pointer_v1.h>   /* acesso remoto (wayvnc): rato à distância */
#include <wlr/types/wlr_seat.h>
#include <wlr/types/wlr_subcompositor.h>
#include <wlr/types/wlr_xcursor_manager.h>
#include <wlr/types/wlr_xdg_decoration_v1.h>
#include <wlr/types/wlr_xdg_output_v1.h>
#include <wlr/types/wlr_xdg_shell.h>
#include <wlr/util/box.h>
#include <wlr/util/edges.h>
#include <wlr/util/log.h>
#include <wlr/version.h>
#include <wlr/xwayland.h>
#include <xkbcommon/xkbcommon.h>

#include "carinae-shell-v1-protocol.h"   /* o nosso protocolo (gerado pelo wayland-scanner a partir do XML) */
#include "carinae-lock-v1-protocol.h"    /* o bloqueio do ecrã */
#include "carinae-screenshot-v1-protocol.h" /* a captura e a gravação do ecrã */
#include "carinae-power-v1-protocol.h"   /* a energia */
#include "carinae-output-v1-protocol.h"  /* os monitores */

#ifndef M_PI
#define M_PI 3.14159265358979323846   /* o -std=c11 esconde o M_PI do math.h */
#endif

#define NOME "gravidade-wl"

/* ---- aparência: os mesmos valores da Gravidade X11 ------------------------------------------- */
#define TITULO 32           /* altura da barra de título */
#define BORDA 5             /* borda (onde se agarra para redimensionar) */
#define CANTO 18            /* cantos para redimensionar na diagonal */
#define BOTAO_W 28
#define BOTAO_H 20
#define BOTAO_PASSO 32
struct cor { double r, g, b; };
/* as cores da moldura: claras (o visual Lótus) ou escuras (~/.config/carinaeos/molduras: "escuro") */
static struct cor COR_TITULO_ATIVO   = { 0.953, 0.949, 0.980 };
static struct cor COR_TITULO_INATIVO = { 0.910, 0.906, 0.941 };
static struct cor COR_TEXTO_ATIVO    = { 0.165, 0.153, 0.251 };
static struct cor COR_TEXTO_INATIVO  = { 0.545, 0.533, 0.612 };
static bool tema_claro = true;
enum { BOTAO_NENHUM = -1, BOTAO_FECHAR = 0, BOTAO_MINIMIZAR = 1, BOTAO_MAXIMIZAR = 2 };

enum modo_cursor { CURSOR_NORMAL, CURSOR_MOVER, CURSOR_REDIMENSIONAR };

static char g_display_x[32];    /* o DISPLAY do Xwayland (para os programas que lançamos) */

/* as zonas (o "FancyZones" do CarinaeOS): frações da área útil do monitor, de ~/.config/carinaeos/zonas.conf */
struct zona_f { double x, y, w, h; };

struct servidor {
    struct wl_display *display;
    struct wlr_backend *backend;
    struct wlr_renderer *renderer;
    struct wlr_allocator *allocator;
    struct wlr_compositor *compositor;
    struct wlr_scene *cena;
    struct wlr_scene_output_layout *cena_layout;
    struct wlr_scene_tree *camada_fundo;
    struct wlr_scene_tree *camada_janelas;
    struct wlr_scene_tree *camada_paineis; /* barra de cima e Dock da Aurora */
    struct wlr_scene_tree *camada_cheio;   /* a janela em ecrã inteiro que tem o foco */
    struct wlr_scene_tree *camada_sobre;   /* Launchpad, menus da barra, prévias da Dock */
    struct wlr_scene_tree *camada_avisos;  /* os avisos da Aurora */
    struct wlr_scene_tree *camada_menus;  /* menus e dicas dos programas X11 (por cima de tudo) */
    struct wlr_scene_tree *camada_bloqueio; /* o ecrã de bloqueio: por cima de TUDO */
    struct wlr_scene_rect *preto_bloqueio;  /* tapa tudo logo ao bloquear (antes de o ecrã de bloqueio aparecer) */
    struct wlr_scene_rect *fundo;

    struct wlr_xdg_shell *xdg_shell;
    struct wl_listener nova_janela;
    struct wl_listener novo_popup;
    struct wl_list janelas;            /* mapeadas: da mais recente (cima) para a mais antiga */
    struct wl_list todas;              /* todas as janelas (também as que ainda não apareceram) */

    struct wlr_xdg_decoration_manager_v1 *decoracoes;
    struct wl_listener nova_decoracao;

    struct wlr_xwayland *xwayland;
    struct wl_listener xwayland_pronto;
    struct wl_listener nova_janela_x;

    struct wlr_cursor *cursor;
    struct wlr_xcursor_manager *cursores;
    struct wl_listener cursor_motion;
    struct wl_listener cursor_motion_absolute;
    struct wl_listener cursor_button;
    struct wl_listener cursor_axis;
    struct wl_listener cursor_frame;

    struct wlr_seat *seat;
    struct wl_listener nova_entrada;
    /* acesso remoto: só o programa wayvnc vê estes três (filtro_globais) */
    struct wl_global *copia_global, *vteclado_global, *vrato_global;
    struct wl_listener novo_vteclado, novo_vrato;
    struct wl_listener backend_destruido;
    bool backend_morto;                /* o backend acabou sozinho (ex.: fechou-se a janela de teste) */
    struct wl_listener pedido_cursor;
    struct wl_listener pedido_selecao;
    struct wl_list teclados;
    struct wl_list ratos;              /* struct rato: os ponteiros (para lhes aplicar as escolhas) */
    enum modo_cursor modo;
    struct janela *agarrada;
    double agarra_x, agarra_y;
    struct wlr_box agarra_caixa;
    uint32_t agarra_bordas;
    struct janela *sob_rato;           /* a janela cuja moldura tem o rato (para os botões acesos) */
    struct janela *ultimo_clique_janela;
    uint32_t ultimo_clique_tempo;

    struct wlr_output_layout *layout;
    struct wl_list monitores;
    struct wl_listener novo_monitor;

    /* carinae-lock-v1 (o bloqueio do ecrã) */
    struct wl_global *bloqueio_global;
    bool bloqueado;                    /* o ecrã está bloqueado: nada de fora se vê nem recebe teclas */
    struct wl_resource *bloqueio;      /* o carinae_lock_v1 do programa de bloqueio que está a correr */
    struct wl_event_source *relancar;  /* volta a lançar o carinae-bloqueio-wl se ele cair */
    struct wl_event_source *batida;    /* dá "frames" às janelas escondidas, para não ficarem presas */
    struct wl_global *fotografia_global; /* carinae-screenshot-v1 */
    /* energia (carinae-power-v1) */
    struct wl_global *energia_global;
    uint64_t ultima_atividade_ms;      /* a última tecla, movimento ou clique */
    bool ecra_apagado;
    struct wlr_scene_tree *camada_apagado; /* na janela de teste "apagar" é tapar de preto */
    struct wlr_idle_inhibit_manager_v1 *inibicoes;
    struct wl_listener nova_inibicao;
    int n_inibicoes;                   /* apps que pedem o ecrã ligado (vídeos) */
    struct wl_global *monitores_global; /* carinae-output-v1 */
    bool a_correr;                     /* o arranque acabou (para os monitores ligados depois) */
    char socket_comandos[108];         /* gravidade-wl --enviar … */
    struct wlr_session *sessao;        /* na sessão própria: o acesso à placa, ao teclado e ao rato (logind) */

    /* carinae-shell-v1 (a Aurora) */
    struct wl_global *carinae_global;
    struct wl_list superficies_shell;  /* struct sup_shell */
    struct wl_list gestores_tarefas;   /* recursos carinae_task_manager_v1 */
    uint32_t proximo_id;               /* número de cada janela na lista de tarefas */
    bool mesa;                         /* "mostrar a área de trabalho" ligado */
    struct janela *foco_papel;         /* a peça da Aurora que tem o teclado (Launchpad…) */
    struct wl_list shells;             /* recursos carinae_shell_v1 (para os eventos) */
    uint32_t area, num_areas;          /* a área de trabalho à vista (do 0) e quantas há */
    bool alternando;                   /* Alt+Tab a decorrer */
    bool com_shift;                    /* o Shift estava carregado no atalho que está a ser tratado */
    bool com_ctrl;                     /* o Ctrl também (só na sessão própria; na janela de teste o Ctrl faz parte do atalho) */
    bool so_super;                     /* carregou-se na tecla Windows e mais nada (ao largar: Launchpad) */
    uint32_t alt_ids[64];              /* as janelas do Alt+Tab (ids das tarefas), pela ordem */
    int alt_n, alt_indice;
    struct zona_f zonas[16];           /* as zonas (lidas ao arrancar e ao começar cada arrasto com Shift) */
    int n_zonas;
    bool ver_zonas;                    /* arrastar com Shift: as zonas estão à vista */
    int zona;                          /* a zona debaixo do rato (-1 nenhuma) */
    bool seguir_rato;                  /* a Aurora quer a posição do rato (canto ativo, agitar) */
    uint32_t ultimo_rato_ms;
    uint32_t gama[4];                  /* luz noturna: gama vermelho, verde, azul e brilho, em milésimos */

    uint32_t mod;                      /* modificador das teclas: Windows (sessão) ou Ctrl+Alt (janela) */
    bool aninhado;
    const char *terminal;
};

struct monitor {
    struct wl_list link;
    struct servidor *s;
    struct wlr_output *wlr_output;
    bool desligado;                    /* desligado nas Telas (a energia não o volta a acender) */
    bool gama_pendente;                /* a gama nova vai no próximo desenho (sem "Device or resource busy") */
    struct wl_listener frame;
    struct wl_listener pedido_estado;
    struct wl_listener destruir;
};

enum encaixe { ENCAIXE_NENHUM, ENCAIXE_ESQ, ENCAIXE_DIR, ENCAIXE_ZONA };


/* uma janela: de um programa Wayland (xdg) ou de um programa antigo X11 (xs, pelo Xwayland) */
struct janela {
    struct wl_list link;               /* em s->janelas (só mapeadas e não-menu) */
    struct wl_list link_todas;         /* em s->todas (só xdg, para as decorações) */
    struct servidor *s;
    struct wlr_xdg_toplevel *xdg;      /* um destes dois */
    struct wlr_xwayland_surface *xs;
    bool menu;                         /* X11 "override redirect": menus, dicas — sem moldura nem foco */
    struct wlr_scene_tree *arvore;     /* a janela inteira (moldura + conteúdo); node.data = janela */
    struct wlr_scene_buffer *moldura;  /* barra de título e bordas (desenhadas por nós) */
    struct wlr_scene_tree *conteudo;   /* o que a app desenha */
    struct wlr_xdg_toplevel_decoration_v1 *decoracao;
    bool decorada;                     /* a janela tem a nossa moldura */
    bool mapeada, maximizada, ecra_inteiro, minimizada, posicionada;
    enum encaixe encaixe;
    int zona;                          /* com ENCAIXE_ZONA: qual */
    int x, y;                          /* canto do CONTEÚDO, em coordenadas do ecrã */
    int moldura_w, moldura_h;          /* tamanho com que a moldura foi desenhada */
    int hover, premido;                /* botão aceso / carregado (-1 = nenhum) */
    struct wlr_box antes;              /* conteúdo antes de maximizar/encaixar */
    struct wl_listener map;
    struct wl_listener unmap;
    struct wl_listener commit;
    struct wl_listener destruir;
    struct wl_listener pedido_mover;
    struct wl_listener pedido_redimensionar;
    struct wl_listener pedido_maximizar;
    struct wl_listener pedido_ecra_inteiro;
    struct wl_listener pedido_minimizar;
    struct wl_listener titulo;
    struct wl_listener deco_modo;
    struct wl_listener deco_destruir;
    /* só X11 */
    struct wl_listener x_associar;
    struct wl_listener x_dissociar;
    struct wl_listener x_configurar;
    struct wl_listener x_ativar;
    struct wl_listener x_geometria;
    bool x_ligada;                     /* map/unmap/commit ligados à superfície (entre associar e dissociar) */
    /* carinae-shell-v1 */
    struct sup_shell *shell;           /* não-NULL: é uma peça da Aurora (papel de parede, painel, …) */
    bool na_lista;                     /* está em s->janelas */
    bool na_tarefas;                   /* aparece na lista de tarefas (Dock) */
    uint32_t id;
    uint32_t area;                     /* a área de trabalho da janela */
    bool area_definida;
    uint32_t estado_enviado;
    struct wl_list tarefas;            /* recursos carinae_task_v1 desta janela */
    struct wl_listener app_id;
    /* fechar uma app que não responde: pedimos para fechar e "batemos à porta" (ping); sem resposta, terminamos */
    struct wl_listener sem_resposta;
    bool fecho_pedido;
    int fecho_tentativas;
};

/* uma wl_surface que a Aurora marcou como peça do ambiente (pode chegar antes ou depois da janela xdg) */
struct sup_shell {
    struct wl_list link;               /* s->superficies_shell */
    struct servidor *s;
    struct wl_resource *recurso;
    struct wlr_surface *superficie;
    struct janela *janela;
    struct wl_listener sup_destruir;
    uint32_t papel, teclado, borda;
    int x, y, reserva;
    bool tem_posicao, focar_ao_mapear;
};

struct popup {
    struct wlr_xdg_popup *xdg_popup;
    struct wl_listener commit;
    struct wl_listener destruir;
};

struct rato {
    struct wl_list link;
    struct servidor *s;
    struct wlr_input_device *dev;
    struct wl_listener destruir;
};

struct teclado {
    struct wl_list link;
    struct servidor *s;
    struct wlr_keyboard *wlr_keyboard;
    bool virtual;                     /* teclado do wayvnc: fica com a disposição que ele mandou */
    struct wl_listener modificadores;
    struct wl_listener tecla;
    struct wl_listener destruir;
};

/* papel interno das superfícies do ecrã de bloqueio (não é um papel do carinae-shell-v1) */
#define PAPEL_BLOQUEIO 100

static void desenhar_moldura(struct janela *j);
static void focar(struct janela *j);
static void tarefas_estados(struct servidor *s);
static void tarefas_abrir(struct janela *j);
static void tarefas_fechar(struct janela *j);
static void tarefas_texto(struct janela *j);
static void ligar_shell(struct janela *j, struct sup_shell *ss);
static void caixa_util(struct servidor *s, struct wlr_box *m);
static void reaplicar_reservas(struct servidor *s);
static void mudar_area(struct servidor *s, uint32_t n, bool focar_primeira);
static void tarefas_area(struct janela *j);

/* ---- o que muda entre janelas Wayland e X11 --------------------------------------------------- */
static bool j_pronta(struct janela *j) {
    return j->xs ? j->xs->surface != NULL : j->xdg->base->initialized;
}

static struct wlr_surface *j_superficie(struct janela *j) {
    return j->xs ? j->xs->surface : j->xdg->base->surface;
}

static const char *j_titulo(struct janela *j) {
    const char *t = j->xs ? j->xs->title : j->xdg->title;
    return t ? t : "";
}

/* geometria do conteúdo (o wlroots 0.19 passou a dar a das apps Wayland num campo) */
static struct wlr_box geometria(struct janela *j) {
    if (j->xs) {
        int w = j->xs->width, h = j->xs->height;
        if (j->xs->surface && j->xs->surface->current.width > 0) {
            w = j->xs->surface->current.width;
            h = j->xs->surface->current.height;
        }
        return (struct wlr_box){ 0, 0, w, h };
    }
#if WLR_VERSION_MAJOR == 0 && WLR_VERSION_MINOR < 19
    struct wlr_box g;
    wlr_xdg_surface_get_geometry(j->xdg->base, &g);
    return g;
#else
    return j->xdg->base->geometry;
#endif
}

static void j_tamanho(struct janela *j, int w, int h) {
    if (w < 1) w = 1;
    if (h < 1) h = 1;
    if (j->xs) wlr_xwayland_surface_configure(j->xs, j->x, j->y, w, h);
    else wlr_xdg_toplevel_set_size(j->xdg, w, h);
}

static void j_ativar(struct janela *j, bool sim) {
    if (j->xs) {
        wlr_xwayland_surface_activate(j->xs, sim);
        if (sim) wlr_xwayland_surface_restack(j->xs, NULL, XCB_STACK_MODE_ABOVE);
    } else {
        wlr_xdg_toplevel_set_activated(j->xdg, sim);
    }
}

static void j_fechar(struct janela *j) {
    if (j->xs) { wlr_xwayland_surface_close(j->xs); return; }
    wlr_xdg_toplevel_send_close(j->xdg);
    /* se a app estiver presa, o ping fica sem resposta e janela_sem_resposta termina-a */
    j->fecho_pedido = true;
    wlr_xdg_surface_ping(j->xdg->base);
}

/* a app não respondeu ao ping depois de lhe pedirmos para fechar: está presa. 1.ª vez SIGTERM, depois SIGKILL */
static void janela_sem_resposta(struct wl_listener *l, void *data) {
    (void)data;
    struct janela *j = wl_container_of(l, j, sem_resposta);
    if (!j->fecho_pedido || j->shell || !j->xdg || !j->xdg->base->resource) return;
    pid_t pid = 0; uid_t uid; gid_t gid;
    wl_client_get_credentials(wl_resource_get_client(j->xdg->base->resource), &pid, &uid, &gid);
    if (pid <= 1 || pid == getpid() || uid != getuid()) return;
    const int sinal = j->fecho_tentativas++ == 0 ? SIGTERM : SIGKILL;
    wlr_log(WLR_INFO, NOME ": a janela \"%s\" (pid %d) não responde: a terminar (%s)",
            j->xdg->title ? j->xdg->title : "?", (int)pid, sinal == SIGTERM ? "SIGTERM" : "SIGKILL");
    kill(pid, sinal);
    if (sinal == SIGTERM) wlr_xdg_surface_ping(j->xdg->base);   /* se nem assim sair, a próxima falta mata-a */
}

/* avisa a app do estado (as apps X11 só sabem do ecrã inteiro e de minimizada) */
static void j_estado(struct janela *j, bool max, bool cheio, uint32_t encaixe) {
    if (j->xs) {
        wlr_xwayland_surface_set_fullscreen(j->xs, cheio);
        return;
    }
    wlr_xdg_toplevel_set_maximized(j->xdg, max);
    wlr_xdg_toplevel_set_fullscreen(j->xdg, cheio);
    wlr_xdg_toplevel_set_tiled(j->xdg, encaixe);
}

/* margens da moldura: sem moldura em ecrã inteiro; sem bordas laterais quando maximizada/encaixada */
static int margem_topo(struct janela *j) {
    return (j->decorada && !j->ecra_inteiro) ? TITULO : 0;
}
static int margem_lado(struct janela *j) {
    return (j->decorada && !j->ecra_inteiro && !j->maximizada && j->encaixe == ENCAIXE_NENHUM) ? BORDA : 0;
}

/* põe o conteúdo em (x, y) e arruma a moldura à volta */
static void colocar(struct janela *j, int x, int y) {
    j->x = x;
    j->y = y;
    struct wlr_box g = geometria(j);
    int lado = margem_lado(j), topo = margem_topo(j);
    wlr_scene_node_set_position(&j->arvore->node, x - lado, y - topo);
    if (j->conteudo) wlr_scene_node_set_position(&j->conteudo->node, lado - g.x, topo - g.y);
    if (j->moldura) wlr_scene_node_set_enabled(&j->moldura->node, j->decorada && !j->ecra_inteiro);
    /* as apps X11 precisam de saber onde estão (para os menus aparecerem no sítio certo) */
    if (j->xs && !j->menu && (j->xs->x != x || j->xs->y != y))
        wlr_xwayland_surface_configure(j->xs, x, y, g.width, g.height);
}

static void correr(const char *comando) {
    if (!comando || !*comando) return;
    /* lançar com "dois forks": o programa fica filho do init (nada de zombies) SEM ignorar o SIGCHLD.
       (Ignorar o SIGCHLD passava para os programas lançados e para o Xwayland: o Xwayland não conseguia
       esperar pelo xkbcomp -> "Failed to compile keymap" -> morria, e os programas X11 não abriam.) */
    const pid_t raiz = getpid();
    pid_t p = fork();
    if (p > 0) { waitpid(p, NULL, 0); return; }
    if (p == 0) {
        signal(SIGCHLD, SIG_DFL);
        if (fork() != 0) _exit(0);
        setsid();
        /* os programas lá dentro falam Wayland; os antigos (X11) usam o nosso Xwayland */
        if (g_display_x[0]) setenv("DISPLAY", g_display_x, 1);
        else unsetenv("DISPLAY");
        setenv("QT_QPA_PLATFORM", g_display_x[0] ? "wayland;xcb" : "wayland", 1);
        setenv("GDK_BACKEND", g_display_x[0] ? "wayland,x11" : "wayland", 1);
        setenv("SDL_VIDEODRIVER", g_display_x[0] ? "wayland,x11" : "wayland", 1);
        setenv("MOZ_ENABLE_WAYLAND", "1", 1);
        setenv("ELECTRON_OZONE_PLATFORM_HINT", "wayland", 1);
        setenv("XDG_SESSION_TYPE", "wayland", 1);
        setenv("XDG_CURRENT_DESKTOP", "CarinaeOS", 1);
        /* para o carinaeos-wl-sessao saber que Gravidade-wl terminar ("Terminar sessão") */
        char pid[16];
        snprintf(pid, sizeof(pid), "%d", (int)raiz);
        setenv("CARINAE_WL_PID", pid, 1);
        if (!getenv("GRAVIDADE_WL_DEBUG")) {
            FILE *nada = freopen("/dev/null", "w", stdout);
            nada = freopen("/dev/null", "w", stderr);
            (void)nada;
        }
        execl("/bin/sh", "/bin/sh", "-c", comando, (void *)NULL);
        _exit(127);
    }
}

/* o monitor onde está o ponto (para centrar, maximizar e encaixar) */
static bool caixa_monitor(struct servidor *s, double x, double y, struct wlr_box *caixa) {
    struct wlr_output *o = wlr_output_layout_output_at(s->layout, x, y);
    if (!o) {
        struct monitor *m;
        wl_list_for_each(m, &s->monitores, link) { o = m->wlr_output; break; }
    }
    if (!o) return false;
    wlr_output_layout_get_box(s->layout, o, caixa);
    return !wlr_box_empty(caixa);
}

/* ---- a moldura desenhada com o cairo (um "buffer" nosso entregue ao wlroots) ------------------- */
struct buffer_cairo {
    struct wlr_buffer base;
    cairo_surface_t *sup;
};

static void bc_destruir(struct wlr_buffer *b) {
    struct buffer_cairo *c = wl_container_of(b, c, base);
    cairo_surface_destroy(c->sup);
    free(c);
}

static bool bc_comecar(struct wlr_buffer *b, uint32_t flags, void **dados, uint32_t *formato, size_t *passo) {
    struct buffer_cairo *c = wl_container_of(b, c, base);
    if (flags & WLR_BUFFER_DATA_PTR_ACCESS_WRITE) return false;
    *dados = cairo_image_surface_get_data(c->sup);
    *formato = DRM_FORMAT_ARGB8888;
    *passo = cairo_image_surface_get_stride(c->sup);
    return true;
}

static void bc_acabar(struct wlr_buffer *b) { (void)b; }

static const struct wlr_buffer_impl bc_impl = {
    .destroy = bc_destruir,
    .begin_data_ptr_access = bc_comecar,
    .end_data_ptr_access = bc_acabar,
};

static void cor_cairo(cairo_t *cr, struct cor c) { cairo_set_source_rgba(cr, c.r, c.g, c.b, 1.0); }

/* relê ~/.config/carinaeos/molduras só quando muda (visto a cada moldura desenhada: custa um stat) */
static void atualizar_tema(void) {
    static long visto = -2;
    const char *h = getenv("HOME");
    char p[1024];
    snprintf(p, sizeof(p), "%s/.config/carinaeos/molduras", h ? h : "");
    struct stat st;
    const long m = stat(p, &st) == 0 ? (long)st.st_mtime : -1;
    if (m == visto) return;
    visto = m;
    bool claro = true;
    if (m >= 0) {
        FILE *f = fopen(p, "r");
        if (f) {
            char t[32] = {0};
            if (fgets(t, sizeof(t), f) && strncmp(t, "escuro", 6) == 0) claro = false;
            fclose(f);
        }
    }
    tema_claro = claro;
    if (claro) {
        COR_TITULO_ATIVO = (struct cor){ 0.953, 0.949, 0.980 }; COR_TITULO_INATIVO = (struct cor){ 0.910, 0.906, 0.941 };
        COR_TEXTO_ATIVO = (struct cor){ 0.165, 0.153, 0.251 };  COR_TEXTO_INATIVO = (struct cor){ 0.545, 0.533, 0.612 };
    } else {
        COR_TITULO_ATIVO = (struct cor){ 0.125, 0.118, 0.157 }; COR_TITULO_INATIVO = (struct cor){ 0.090, 0.086, 0.110 };
        COR_TEXTO_ATIVO = (struct cor){ 0.945, 0.933, 0.965 };  COR_TEXTO_INATIVO = (struct cor){ 0.55, 0.54, 0.60 };
    }
}

/* centro do botão i (0 fechar, 1 minimizar, 2 maximizar), em coordenadas da moldura */
static double centro_botao_x(int W, int lado, int i) {
    const int dir = W - lado - 8 - BOTAO_W / 2;
    return dir - (i == BOTAO_FECHAR ? 0 : i == BOTAO_MAXIMIZAR ? BOTAO_PASSO : 2 * BOTAO_PASSO);
}

static bool janela_ativa(struct janela *j) {
    return j->mapeada && !wl_list_empty(&j->s->janelas) && j->s->janelas.next == &j->link && !j->minimizada;
}

static void desenhar_moldura(struct janela *j) {
    if (!j->decorada || !j_pronta(j)) return;
    struct wlr_box g = geometria(j);
    if (g.width <= 0 || g.height <= 0) return;
    const int lado = margem_lado(j), topo = margem_topo(j);
    const int W = g.width + 2 * lado, H = g.height + topo + lado;
    const bool ativa = janela_ativa(j);
    atualizar_tema();

    struct buffer_cairo *b = calloc(1, sizeof(*b));
    if (!b) return;
    b->sup = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, W, H);
    if (cairo_surface_status(b->sup) != CAIRO_STATUS_SUCCESS) { cairo_surface_destroy(b->sup); free(b); return; }
    wlr_buffer_init(&b->base, &bc_impl, W, H);

    cairo_t *cr = cairo_create(b->sup);
    cor_cairo(cr, ativa ? COR_TITULO_ATIVO : COR_TITULO_INATIVO);
    cairo_paint(cr);
    /* linha fina por baixo do título */
    if (tema_claro) cairo_set_source_rgba(cr, 0.16, 0.12, 0.35, ativa ? 0.10 : 0.06);
    else cairo_set_source_rgba(cr, 1, 1, 1, ativa ? 0.06 : 0.03);
    cairo_rectangle(cr, 0, TITULO - 1, W, 1);
    cairo_fill(cr);

    /* os botões em caixinhas claras (o fechar fica vermelho debaixo do rato) */
    for (int i = 0; i < 3; ++i) {
        const double cx = centro_botao_x(W, lado, i), cy = TITULO / 2.0;
        const double x0 = cx - BOTAO_W / 2.0, y0 = cy - BOTAO_H / 2.0, w = BOTAO_W, h = BOTAO_H, r = 5;
        const bool sobre = j->hover == i, premido = j->premido == i;
        const bool fechar_vermelho = i == BOTAO_FECHAR && (sobre || premido);
        cairo_new_sub_path(cr);
        cairo_arc(cr, x0 + w - r, y0 + r, r, -M_PI / 2, 0);
        cairo_arc(cr, x0 + w - r, y0 + h - r, r, 0, M_PI / 2);
        cairo_arc(cr, x0 + r, y0 + h - r, r, M_PI / 2, M_PI);
        cairo_arc(cr, x0 + r, y0 + r, r, M_PI, 3 * M_PI / 2);
        cairo_close_path(cr);
        cairo_pattern_t *gr = cairo_pattern_create_linear(0, y0, 0, y0 + h);
        const double a = ativa || sobre ? 1.0 : 0.62;
        if (fechar_vermelho) {
            cairo_pattern_add_color_stop_rgba(gr, 0, premido ? 0.78 : 0.93, premido ? 0.22 : 0.33, premido ? 0.22 : 0.33, 1);
            cairo_pattern_add_color_stop_rgba(gr, 1, premido ? 0.62 : 0.80, 0.16, 0.18, 1);
        } else {
            const double alto = premido ? 0.80 : sobre ? 1.0 : 0.97, baixo = premido ? 0.70 : sobre ? 0.90 : 0.84;
            cairo_pattern_add_color_stop_rgba(gr, 0, alto, alto, alto, a);
            cairo_pattern_add_color_stop_rgba(gr, 1, baixo, baixo, baixo * 1.01, a);
        }
        cairo_set_source(cr, gr);
        cairo_fill_preserve(cr);
        cairo_pattern_destroy(gr);
        cairo_set_source_rgba(cr, 0, 0, 0, (tema_claro ? 0.16 : 0.35) * a);
        cairo_set_line_width(cr, 1);
        cairo_stroke(cr);
        if (fechar_vermelho) cairo_set_source_rgba(cr, 1, 1, 1, 1);
        else cairo_set_source_rgba(cr, 0.10, 0.10, 0.12, 0.9 * a);
        cairo_set_line_width(cr, 1.5);
        cairo_set_line_cap(cr, CAIRO_LINE_CAP_ROUND);
        if (i == BOTAO_FECHAR) {
            cairo_move_to(cr, cx - 4, cy - 4); cairo_line_to(cr, cx + 4, cy + 4);
            cairo_move_to(cr, cx + 4, cy - 4); cairo_line_to(cr, cx - 4, cy + 4);
            cairo_stroke(cr);
        } else if (i == BOTAO_MINIMIZAR) {
            cairo_move_to(cr, cx - 5, cy + 0.5); cairo_line_to(cr, cx + 5, cy + 0.5);
            cairo_stroke(cr);
        } else if (j->maximizada || j->encaixe != ENCAIXE_NENHUM) {      /* repor: dois quadrados */
            cairo_rectangle(cr, cx - 4.5, cy - 2.5, 7, 7);
            cairo_stroke(cr);
            cairo_move_to(cr, cx - 2.5, cy - 4.5); cairo_line_to(cr, cx + 4.5, cy - 4.5);
            cairo_line_to(cr, cx + 4.5, cy + 2.5);
            cairo_stroke(cr);
        } else {
            cairo_rectangle(cr, cx - 4.5, cy - 4.5, 9, 9);
            cairo_stroke(cr);
        }
    }

    /* o título ao centro, cortado com reticências se não couber */
    char t[512];
    snprintf(t, sizeof(t), "%s", j_titulo(j));
    cairo_select_font_face(cr, "Sans", CAIRO_FONT_SLANT_NORMAL, ativa ? CAIRO_FONT_WEIGHT_BOLD : CAIRO_FONT_WEIGHT_NORMAL);
    cairo_set_font_size(cr, 12.5);
    const double max_larg = W - 2 * (lado + 16 + 2 * BOTAO_PASSO + BOTAO_W / 2 + 20);
    cairo_text_extents_t ext;
    cairo_text_extents(cr, t, &ext);
    bool cortado = false;
    size_t n = strlen(t);
    while (n > 0 && ext.x_advance > max_larg) {
        do { n--; } while (n > 0 && ((unsigned char)t[n] & 0xC0) == 0x80);   /* não partir letras UTF-8 */
        t[n] = '\0';
        cortado = true;
        char com[520];
        snprintf(com, sizeof(com), "%s…", t);
        cairo_text_extents(cr, com, &ext);
    }
    if (cortado && n + 4 < sizeof(t)) strcat(t, "…");
    if (max_larg > 20) {
        cairo_text_extents(cr, t, &ext);
        cor_cairo(cr, ativa ? COR_TEXTO_ATIVO : COR_TEXTO_INATIVO);
        cairo_move_to(cr, (W - ext.x_advance) / 2.0, TITULO / 2.0 + 4.5);
        cairo_show_text(cr, t);
    }
    cairo_destroy(cr);
    cairo_surface_flush(b->sup);

    if (!j->moldura) {
        j->moldura = wlr_scene_buffer_create(j->arvore, &b->base);
        wlr_scene_node_lower_to_bottom(&j->moldura->node);
    } else {
        wlr_scene_buffer_set_buffer(j->moldura, &b->base);
    }
    wlr_buffer_drop(&b->base);
    j->moldura_w = W;
    j->moldura_h = H;
    wlr_scene_node_set_enabled(&j->moldura->node, !j->ecra_inteiro);
}

/* em que parte da moldura está o ponto (coordenadas da moldura): botão, bordas ou título */
static int botao_em(struct janela *j, double lx, double ly) {
    if (!j->decorada || ly > TITULO) return BOTAO_NENHUM;
    for (int i = 0; i < 3; ++i) {
        double dx = lx - centro_botao_x(j->moldura_w, margem_lado(j), i), dy = ly - TITULO / 2.0;
        if (fabs(dx) <= BOTAO_W / 2.0 + 1 && fabs(dy) <= BOTAO_H / 2.0 + 3) return i;
    }
    return BOTAO_NENHUM;
}

static uint32_t bordas_em(struct janela *j, double lx, double ly) {
    if (!j->decorada || j->maximizada || j->ecra_inteiro || j->encaixe != ENCAIXE_NENHUM) return 0;
    const int W = j->moldura_w, H = j->moldura_h;
    uint32_t b = 0;
    if (ly < 4) b |= WLR_EDGE_TOP;
    if (ly >= H - BORDA) b |= WLR_EDGE_BOTTOM;
    if (lx < BORDA) b |= WLR_EDGE_LEFT;
    if (lx >= W - BORDA) b |= WLR_EDGE_RIGHT;
    /* cantos: perto de um canto, ao longo de uma borda, redimensiona na diagonal */
    if (b & (WLR_EDGE_TOP | WLR_EDGE_BOTTOM)) {
        if (lx < CANTO) b |= WLR_EDGE_LEFT;
        else if (lx >= W - CANTO) b |= WLR_EDGE_RIGHT;
    }
    if (b & (WLR_EDGE_LEFT | WLR_EDGE_RIGHT)) {
        if (ly < CANTO) b |= WLR_EDGE_TOP;
        else if (ly >= H - CANTO) b |= WLR_EDGE_BOTTOM;
    }
    return b;
}

static const char *cursor_bordas(uint32_t b) {
    if (b == (WLR_EDGE_TOP | WLR_EDGE_LEFT)) return "nw-resize";
    if (b == (WLR_EDGE_TOP | WLR_EDGE_RIGHT)) return "ne-resize";
    if (b == (WLR_EDGE_BOTTOM | WLR_EDGE_LEFT)) return "sw-resize";
    if (b == (WLR_EDGE_BOTTOM | WLR_EDGE_RIGHT)) return "se-resize";
    if (b & WLR_EDGE_TOP) return "n-resize";
    if (b & WLR_EDGE_BOTTOM) return "s-resize";
    if (b & WLR_EDGE_LEFT) return "w-resize";
    if (b & WLR_EDGE_RIGHT) return "e-resize";
    return "default";
}

/* ---- foco ------------------------------------------------------------------------------------- */
static void redesenhar_todas(struct servidor *s) {
    struct janela *j;
    wl_list_for_each(j, &s->janelas, link) desenhar_moldura(j);
    tarefas_estados(s);
}

static void dar_teclado(struct servidor *s, struct wlr_surface *sup) {
    struct wlr_keyboard *k = wlr_seat_get_keyboard(s->seat);
    if (k) wlr_seat_keyboard_notify_enter(s->seat, sup, k->keycodes, k->num_keycodes, &k->modifiers);
    else wlr_seat_keyboard_notify_enter(s->seat, sup, NULL, 0, NULL);
}

static void mostrar_mesa(struct servidor *s, bool sim);

/* a peça da Aurora que tinha o teclado deixa de o ter */
static void largar_foco_papel(struct servidor *s) {
    if (!s->foco_papel) return;
    j_ativar(s->foco_papel, false);
    s->foco_papel = NULL;
}

/* dá o teclado a uma peça da Aurora (Launchpad, campo de pesquisa…), sem a pôr na lista das janelas */
static bool e_bloqueio(struct janela *j) { return j && j->shell && j->shell->papel == PAPEL_BLOQUEIO; }

static void focar_papel(struct janela *j) {
    if (!j || !j->shell || !j->mapeada) return;
    struct servidor *s = j->s;
    if (s->bloqueado && !e_bloqueio(j)) return;     /* bloqueado: o teclado é só do ecrã de bloqueio */
    if (s->foco_papel == j && s->seat->keyboard_state.focused_surface == j_superficie(j)) return;
    largar_foco_papel(s);
    /* a janela normal de cima deixa de estar ativa enquanto a Aurora tem o teclado */
    if (!wl_list_empty(&s->janelas)) {
        struct janela *topo = wl_container_of(s->janelas.next, topo, link);
        j_ativar(topo, false);
    }
    s->foco_papel = j;
    j_ativar(j, true);          /* o Qt só deixa escrever numa janela "ativa" */
    dar_teclado(s, j_superficie(j));
}

/* a camada onde uma janela normal vive: a do ecrã inteiro só para a que está em ecrã inteiro e à frente */
static void por_na_camada(struct janela *j, bool a_frente) {
    if (j->shell || j->menu) return;
    struct wlr_scene_tree *c = (j->ecra_inteiro && a_frente) ? j->s->camada_cheio : j->s->camada_janelas;
    if (j->arvore->node.parent != c) wlr_scene_node_reparent(&j->arvore->node, c);
}

static bool e_teclado_virtual(struct janela *j);

/* uma janela normal só se vê se está mapeada, não minimizada e na área de trabalho à vista */
static void atualizar_visivel(struct janela *j) {
    if (j->shell || j->menu) return;
    wlr_scene_node_set_enabled(&j->arvore->node, j->mapeada && !j->minimizada
                               && (j->area == j->s->area || e_teclado_virtual(j)));
}

/* o teclado virtual do CarinaeOS (carinaeos-teclado): sempre por cima, em todas as áreas, e nunca fica com o
   teclado (senão as teclas que ele manda iam para ele próprio) */
static bool e_teclado_virtual(struct janela *j) {
    return j && j->xdg && j->xdg->app_id && strcmp(j->xdg->app_id, "carinaeos-teclado") == 0;
}

static void focar(struct janela *j) {
    if (!j || j->menu || !j->mapeada || j->shell) return;
    if (e_teclado_virtual(j)) { wlr_scene_node_raise_to_top(&j->arvore->node); return; }
    struct servidor *s = j->s;
    if (s->bloqueado) return;          /* bloqueado: nenhuma janela de fora recebe o teclado */
    if (s->mesa) mostrar_mesa(s, false);
    /* ativar uma janela de outra área leva-nos para lá (como na Gravidade X11) */
    if (j->area != s->area) mudar_area(s, j->area, false);
    struct wlr_surface *antes = s->seat->keyboard_state.focused_surface;
    struct wlr_surface *sup = j_superficie(j);
    if (!sup) return;
    largar_foco_papel(s);
    {
        struct janela *k;
        wl_list_for_each(k, &s->janelas, link) if (k != j && k->ecra_inteiro) por_na_camada(k, false);
        por_na_camada(j, true);
    }
    if (j->minimizada) {
        j->minimizada = false;
        atualizar_visivel(j);
        if (j->xs) wlr_xwayland_surface_set_minimized(j->xs, false);
    }
    wlr_scene_node_raise_to_top(&j->arvore->node);
    wl_list_remove(&j->link);
    wl_list_insert(&s->janelas, &j->link);
    if (antes != sup) {
        struct janela *k;
        wl_list_for_each(k, &s->janelas, link)
            if (k != j && j_superficie(k) == antes) { j_ativar(k, false); break; }
        j_ativar(j, true);
        dar_teclado(s, sup);
    }
    redesenhar_todas(s);
}

/* a primeira janela visível (não minimizada) */
static struct janela *primeira_visivel(struct servidor *s) {
    struct janela *j;
    wl_list_for_each(j, &s->janelas, link) if (!j->minimizada && j->area == s->area) return j;
    return NULL;
}

static void minimizar(struct janela *j) {
    if (!j->mapeada || j->minimizada || j->menu || j->shell) return;
    j->minimizada = true;
    wlr_scene_node_set_enabled(&j->arvore->node, false);
    j_ativar(j, false);
    if (j->xs) wlr_xwayland_surface_set_minimized(j->xs, true);
    /* vai para o fim da lista (o Alt+Tab trá-la de volta) */
    wl_list_remove(&j->link);
    wl_list_insert(j->s->janelas.prev, &j->link);
    struct janela *outra = primeira_visivel(j->s);
    if (outra) focar(outra);
    else wlr_seat_keyboard_notify_clear_focus(j->s->seat);
    redesenhar_todas(j->s);
}

/* ---- maximizar, ecrã inteiro, metades --------------------------------------------------------- */
static void guardar_posicao(struct janela *j) {
    struct wlr_box g = geometria(j);
    j->antes = (struct wlr_box){ j->x, j->y, g.width, g.height };
}

static bool estado_especial(struct janela *j) {
    return j->maximizada || j->ecra_inteiro || j->encaixe != ENCAIXE_NENHUM;
}

static void repor(struct janela *j) {
    j->maximizada = j->ecra_inteiro = false;
    j->encaixe = ENCAIXE_NENHUM;
    j_estado(j, false, false, WLR_EDGE_NONE);
    por_na_camada(j, false);
    if (j->antes.width > 0) {
        colocar(j, j->antes.x, j->antes.y);
        j_tamanho(j, j->antes.width, j->antes.height);
    }
    desenhar_moldura(j);
    tarefas_estados(j->s);
}

static void maximizar(struct janela *j, bool sim) {
    if (!j_pronta(j) || j->menu || j->shell) return;
    if (!sim) { if (estado_especial(j)) repor(j); return; }
    struct wlr_box m;
    if (!caixa_monitor(j->s, j->x + 20, j->y + 20, &m)) return;
    caixa_util(j->s, &m);       /* sem tapar a barra de cima nem a Dock */
    if (!estado_especial(j)) guardar_posicao(j);
    if (j->ecra_inteiro) por_na_camada(j, false);
    j->maximizada = true;
    j->ecra_inteiro = false;
    j->encaixe = ENCAIXE_NENHUM;
    j_estado(j, true, false, WLR_EDGE_NONE);
    const int topo = margem_topo(j);
    colocar(j, m.x, m.y + topo);
    j_tamanho(j, m.width, m.height - topo);
    desenhar_moldura(j);
    tarefas_estados(j->s);
}

static void ecra_inteiro(struct janela *j, bool sim) {
    if (!j_pronta(j) || j->menu || j->shell) return;
    if (!sim) { if (estado_especial(j)) repor(j); return; }
    struct wlr_box m;
    if (!caixa_monitor(j->s, j->x + 20, j->y + 20, &m)) return;
    if (!estado_especial(j)) guardar_posicao(j);
    j->ecra_inteiro = true;
    j->maximizada = false;
    j->encaixe = ENCAIXE_NENHUM;
    j_estado(j, false, true, WLR_EDGE_NONE);
    /* em ecrã inteiro fica por cima da barra e da Dock (enquanto for a janela da frente) */
    por_na_camada(j, j->na_lista && j->s->janelas.next == &j->link);
    colocar(j, m.x, m.y);
    j_tamanho(j, m.width, m.height);
    tarefas_estados(j->s);
}

static void encaixar(struct janela *j, enum encaixe lado) {
    if (!j_pronta(j) || j->menu || j->shell) return;
    if (j->encaixe == lado) { repor(j); return; }
    struct wlr_box m;
    if (!caixa_monitor(j->s, j->x + 20, j->y + 20, &m)) return;
    caixa_util(j->s, &m);
    if (!estado_especial(j)) guardar_posicao(j);
    if (j->ecra_inteiro) por_na_camada(j, false);
    j->maximizada = j->ecra_inteiro = false;
    j->encaixe = lado;
    j_estado(j, false, false, WLR_EDGE_TOP | WLR_EDGE_BOTTOM | (lado == ENCAIXE_ESQ ? WLR_EDGE_LEFT : WLR_EDGE_RIGHT));
    const int topo = margem_topo(j), meia = m.width / 2;
    colocar(j, lado == ENCAIXE_ESQ ? m.x : m.x + meia, m.y + topo);
    j_tamanho(j, lado == ENCAIXE_ESQ ? meia : m.width - meia, m.height - topo);
    desenhar_moldura(j);
    tarefas_estados(j->s);
}

/* ---- teclado ---------------------------------------------------------------------------------- */
/* ---- Alt+Tab: a Gravidade-wl escolhe, a Aurora desenha (evento "switcher" do carinae-shell-v1) ---- */
static struct janela *janela_por_id(struct servidor *s, uint32_t id) {
    struct janela *j;
    wl_list_for_each(j, &s->janelas, link) if (j->id == id) return j;
    return NULL;
}

static void enviar_alternar(struct servidor *s) {
    struct wl_array a;
    wl_array_init(&a);
    for (int i = 0; i < s->alt_n; ++i) {
        uint32_t *p = wl_array_add(&a, sizeof(uint32_t));
        if (p) *p = s->alt_ids[i];
    }
    struct wl_resource *r;
    wl_resource_for_each(r, &s->shells) carinae_shell_v1_send_switcher(r, &a, (uint32_t)s->alt_indice);
    wl_array_release(&a);
}

/* Tab com o Alt carregado: na primeira vez faz a lista (as janelas desta área, da mais recente para a mais
   antiga, também as minimizadas) e escolhe a segunda; depois anda uma para a frente (ou para trás com Shift) */
static void alternar_passo(struct servidor *s, bool para_tras) {
    if (!s->alternando) {
        s->alt_n = 0;
        struct janela *j;
        wl_list_for_each(j, &s->janelas, link) {
            if (s->alt_n >= 64) break;
            if (j->area == s->area && j->na_tarefas) s->alt_ids[s->alt_n++] = j->id;
        }
        if (s->alt_n == 0) return;
        s->alternando = true;
        s->alt_indice = s->alt_n > 1 ? (para_tras ? s->alt_n - 1 : 1) : 0;
    } else if (s->alt_n > 0) {
        s->alt_indice = (s->alt_indice + (para_tras ? s->alt_n - 1 : 1)) % s->alt_n;
    }
    enviar_alternar(s);
}

/* largou o Alt (escolher = true) ou carregou em Esc (escolher = false) */
static void alternar_fim(struct servidor *s, bool escolher) {
    if (!s->alternando) return;
    s->alternando = false;
    struct janela *alvo = (escolher && s->alt_n > 0) ? janela_por_id(s, s->alt_ids[s->alt_indice]) : NULL;
    s->alt_n = 0;
    s->alt_indice = 0;
    enviar_alternar(s);
    if (alvo) focar(alvo);
}

static bool atalho(struct servidor *s, xkb_keysym_t sym) {
    struct janela *ativa = primeira_visivel(s);
    switch (sym) {
    case XKB_KEY_Escape:
        wl_display_terminate(s->display);
        return true;
    case XKB_KEY_Return:
    case XKB_KEY_KP_Enter:
        correr(s->terminal);
        return true;
    /* os mesmos atalhos da sessão X11 (atalhos.conf): ↑/↓ mudam de área (com Shift levam a janela ativa;
       a Aurora anima e depois pede a mudança), PgUp/PgDn maximizam e minimizam, ←/→ encaixam
       (com Ctrl: área anterior/seguinte) */
    case XKB_KEY_Up:
        correr(s->com_shift ? "aurora-wl --enviar levar-acima" : "aurora-wl --enviar area-acima");
        return true;
    case XKB_KEY_Down:
        correr(s->com_shift ? "aurora-wl --enviar levar-abaixo" : "aurora-wl --enviar area-abaixo");
        return true;
    case XKB_KEY_Page_Up:
    case XKB_KEY_m: case XKB_KEY_M:
        if (ativa) maximizar(ativa, !ativa->maximizada);
        return true;
    case XKB_KEY_Page_Down:
        if (ativa) { if (estado_especial(ativa)) repor(ativa); else minimizar(ativa); }
        return true;
    case XKB_KEY_q: case XKB_KEY_Q:
        if (ativa) j_fechar(ativa);
        return true;
    case XKB_KEY_h: case XKB_KEY_H:
        if (ativa) minimizar(ativa);
        return true;
    case XKB_KEY_Left:
        if (s->com_ctrl) correr(s->com_shift ? "aurora-wl --enviar levar-acima" : "aurora-wl --enviar area-acima");
        else if (ativa) encaixar(ativa, ENCAIXE_ESQ);
        return true;
    case XKB_KEY_Right:
        if (s->com_ctrl) correr(s->com_shift ? "aurora-wl --enviar levar-abaixo" : "aurora-wl --enviar area-abaixo");
        else if (ativa) encaixar(ativa, ENCAIXE_DIR);
        return true;
    case XKB_KEY_e: case XKB_KEY_E:
        correr("xdg-open \"$HOME\"");
        return true;
    case XKB_KEY_period:
        correr("carinaeos-emojis");
        return true;
    case XKB_KEY_z: case XKB_KEY_Z:
        correr("carinaeos-zonas");
        return true;
    case XKB_KEY_o: case XKB_KEY_O:
        /* Windows+Ctrl+O (como no Windows; na janela de teste Ctrl+Alt+O): o teclado virtual */
        correr("carinaeos-teclado");
        return true;
    case XKB_KEY_f: case XKB_KEY_F:
        if (ativa) ecra_inteiro(ativa, !ativa->ecra_inteiro);
        return true;
    case XKB_KEY_space:
        /* o Launchpad da Aurora (na sessão própria será a tecla Windows sozinha) */
        correr("aurora-wl --enviar lancador");
        return true;
    case XKB_KEY_d: case XKB_KEY_D:
        mostrar_mesa(s, !s->mesa);
        return true;
    case XKB_KEY_l: case XKB_KEY_L:
        correr("carinaeos-wl-sessao bloquear");
        return true;
    /* na janela de teste a tecla Print fica com a sessão de fora: P captura, G grava (de novo: pára) */
    case XKB_KEY_p: case XKB_KEY_P:
        correr("carinae-captura regiao");
        return true;
    case XKB_KEY_g: case XKB_KEY_G:
        correr("carinae-captura gravar");
        return true;
    default:
        return false;
    }
}

static void teclado_modificadores(struct wl_listener *l, void *data) {
    (void)data;
    struct teclado *t = wl_container_of(l, t, modificadores);
    /* largou o Alt durante o Alt+Tab: fica a janela escolhida */
    if (t->s->alternando && !(wlr_keyboard_get_modifiers(t->wlr_keyboard) & WLR_MODIFIER_ALT)) alternar_fim(t->s, true);
    wlr_seat_set_keyboard(t->s->seat, t->wlr_keyboard);
    wlr_seat_keyboard_notify_modifiers(t->s->seat, &t->wlr_keyboard->modifiers);
}

/* ---- energia: alguém mexeu ---------------------------------------------------------------------- */
static uint64_t agora_ms(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return (uint64_t)t.tv_sec * 1000 + (uint64_t)t.tv_nsec / 1000000;
}

static void ecra_ligado(struct servidor *s, bool ligar);

static void atividade(struct servidor *s) {
    s->ultima_atividade_ms = agora_ms();
    if (s->ecra_apagado) ecra_ligado(s, true);
}

static void teclado_tecla(struct wl_listener *l, void *data) {
    struct teclado *t = wl_container_of(l, t, tecla);
    struct servidor *s = t->s;
    struct wlr_keyboard_key_event *ev = data;
    atividade(s);
    uint32_t codigo = ev->keycode + 8;
    const xkb_keysym_t *syms;
    int n = xkb_state_key_get_syms(t->wlr_keyboard->xkb_state, codigo, &syms);
    /* Ctrl+Alt+F1…F12: outra consola (também com o ecrã bloqueado: lá é preciso entrar com a senha) */
    if (s->sessao && ev->state == WL_KEYBOARD_KEY_STATE_PRESSED) {
        for (int i = 0; i < n; i++) {
            if (syms[i] >= XKB_KEY_XF86Switch_VT_1 && syms[i] <= XKB_KEY_XF86Switch_VT_12) {
                wlr_session_change_vt(s->sessao, syms[i] - XKB_KEY_XF86Switch_VT_1 + 1);
                return;
            }
        }
    }
    bool tratado = false;
    uint32_t mods = wlr_keyboard_get_modifiers(t->wlr_keyboard);
    const bool premida = ev->state == WL_KEYBOARD_KEY_STATE_PRESSED;
    if (s->bloqueado) {
        /* bloqueado: nenhum atalho; as teclas só vão para o ecrã de bloqueio (se for ele a ter o foco) */
        if (e_bloqueio(s->foco_papel) && s->seat->keyboard_state.focused_surface == j_superficie(s->foco_papel)) {
            wlr_seat_set_keyboard(s->seat, t->wlr_keyboard);
            wlr_seat_keyboard_notify_key(s->seat, ev->time_msec, ev->keycode, ev->state);
        }
        return;
    }
    for (int i = 0; i < n && premida; i++) {
        /* Alt+Tab (e Ctrl+Alt+Tab na janela de teste): o painel da Aurora */
        if ((mods & WLR_MODIFIER_ALT) && (syms[i] == XKB_KEY_Tab || syms[i] == XKB_KEY_ISO_Left_Tab)) {
            alternar_passo(s, (mods & WLR_MODIFIER_SHIFT) || syms[i] == XKB_KEY_ISO_Left_Tab);
            tratado = true;
        } else if (s->alternando && syms[i] == XKB_KEY_Escape) {
            alternar_fim(s, false);
            tratado = true;
        }
    }
    /* Print: a Captura (região; Shift = ecrã inteiro; Alt = janela ativa); com uma gravação a decorrer, pára-a */
    for (int i = 0; i < n && premida && !tratado; i++) {
        if (syms[i] == XKB_KEY_XF86PowerOff) {
            correr("carinae-energia-wl --botao");
            tratado = true;
            continue;
        }
        if (syms[i] == XKB_KEY_XF86Sleep) {
            correr("carinaeos-wl-sessao suspender");
            tratado = true;
            continue;
        }
        if (syms[i] == XKB_KEY_Print || syms[i] == XKB_KEY_Sys_Req) {
            correr((mods & WLR_MODIFIER_SHIFT) ? "carinae-captura tela"
                   : (mods & WLR_MODIFIER_ALT) ? "carinae-captura janela" : "carinae-captura regiao");
            tratado = true;
        }
    }
    /* a tecla Windows sozinha (carregar e largar sem mais nada): o Launchpad, como na sessão X11 */
    if (!s->aninhado) {
        bool e_super = false;
        for (int i = 0; i < n; i++) if (syms[i] == XKB_KEY_Super_L || syms[i] == XKB_KEY_Super_R) e_super = true;
        if (e_super && premida) s->so_super = (mods & ~WLR_MODIFIER_LOGO) == 0;
        else if (e_super && !premida) {
            if (s->so_super) { s->so_super = false; correr("aurora-wl --enviar lancador"); }
        } else if (premida) s->so_super = false;
    }
    /* Ctrl+Espaço: o Comando */
    for (int i = 0; i < n && premida && !tratado; i++)
        if (syms[i] == XKB_KEY_space && (mods & (WLR_MODIFIER_CTRL | WLR_MODIFIER_ALT | WLR_MODIFIER_LOGO)) == WLR_MODIFIER_CTRL) {
            correr("carinaeos-comando");
            tratado = true;
        }
    if (!tratado && (mods & s->mod) == s->mod && premida) {
        s->com_shift = mods & WLR_MODIFIER_SHIFT;
        s->com_ctrl = !s->aninhado && (mods & WLR_MODIFIER_CTRL);
        for (int i = 0; i < n; i++) tratado = atalho(s, syms[i]) || tratado;
    }

    if (!tratado) {
        wlr_seat_set_keyboard(s->seat, t->wlr_keyboard);
        wlr_seat_keyboard_notify_key(s->seat, ev->time_msec, ev->keycode, ev->state);
    }
}

static void teclado_destruir(struct wl_listener *l, void *data) {
    (void)data;
    struct teclado *t = wl_container_of(l, t, destruir);
    wl_list_remove(&t->modificadores.link);
    wl_list_remove(&t->tecla.link);
    wl_list_remove(&t->destruir.link);
    wl_list_remove(&t->link);
    free(t);
}

/* ---- teclado e rato: as escolhas das Configurações --------------------------------------------- */
/* um leitor de JSON pequeno: só o que o teclado.json e o rato.json têm (números, true/false, listas de texto) */
static char *ler_texto(const char *nome) {
    char caminho[PATH_MAX];
    const char *casa = getenv("HOME");
    if (!casa) return NULL;
    snprintf(caminho, sizeof caminho, "%s/.config/carinaeos/%s", casa, nome);
    FILE *f = fopen(caminho, "r");
    if (!f) return NULL;
    char *t = calloc(1, 65536);
    if (t) { size_t n = fread(t, 1, 65535, f); t[n] = 0; }
    fclose(f);
    return t;
}

static const char *json_chave(const char *t, const char *chave) {
    if (!t) return NULL;
    char procura[80];
    snprintf(procura, sizeof procura, "\"%s\"", chave);
    const char *p = strstr(t, procura);
    if (!p) return NULL;
    p += strlen(procura);
    while (*p == ' ' || *p == '\t' || *p == '\n' || *p == '\r') p++;
    if (*p != ':') return NULL;
    p++;
    while (*p == ' ' || *p == '\t' || *p == '\n' || *p == '\r') p++;
    return p;
}

static bool json_bool(const char *t, const char *chave, bool omissao) {
    const char *p = json_chave(t, chave);
    if (!p) return omissao;
    if (!strncmp(p, "true", 4)) return true;
    if (!strncmp(p, "false", 5)) return false;
    return omissao;
}

static double json_num(const char *t, const char *chave, double omissao) {
    const char *p = json_chave(t, chave);
    if (!p) return omissao;
    char *fim;
    const double v = strtod(p, &fim);
    return fim == p ? omissao : v;
}

static void json_texto(const char *t, const char *chave, char *out, size_t n, const char *omissao) {
    snprintf(out, n, "%s", omissao);
    const char *p = json_chave(t, chave);
    if (!p || *p != '"') return;
    p++;
    size_t i = 0;
    while (*p && *p != '"' && i + 1 < n) out[i++] = *p++;
    out[i] = 0;
}

/* ["pt", "us"] -> "pt,us" (os textos vazios contam: as variantes vêm alinhadas com as disposições) */
static int json_lista(const char *t, const char *chave, char *out, size_t n) {
    out[0] = 0;
    const char *p = json_chave(t, chave);
    if (!p || *p != '[') return 0;
    p++;
    int quantos = 0;
    size_t i = 0;
    while (*p && *p != ']') {
        if (*p == '"') {
            if (quantos && i + 1 < n) out[i++] = ',';
            p++;
            while (*p && *p != '"' && i + 1 < n) out[i++] = *p++;
            if (*p == '"') p++;
            quantos++;
        } else {
            p++;
        }
    }
    out[i] = 0;
    return quantos;
}

static void aplicar_teclado(struct servidor *s, struct wlr_keyboard *wk) {
    (void)s;
    char *t = ler_texto("teclado.json");
    char disp[256], vari[256], trocar[96], opcoes[256] = "";
    int n = 0;
    if (t) {
        n = json_lista(t, "disposicoes", disp, sizeof disp);
        json_lista(t, "variantes", vari, sizeof vari);
        /* as variantes têm de ter uma por disposição (n-1 vírgulas) */
        int virgulas = 0;
        for (const char *c = vari; *c; c++) if (*c == ',') virgulas++;
        while (virgulas < n - 1 && strlen(vari) + 2 < sizeof vari) { strcat(vari, ","); virgulas++; }
        json_texto(t, "trocar", trocar, sizeof trocar, "grp:alt_shift_toggle");
        if (n > 1 && trocar[0]) snprintf(opcoes, sizeof opcoes, "%s", trocar);
        if (json_bool(t, "capsCtrl", false))
            snprintf(opcoes + strlen(opcoes), sizeof opcoes - strlen(opcoes), "%sctrl:nocaps", opcoes[0] ? "," : "");
    }
    struct xkb_rule_names nomes = { 0 };
    if (n > 0) {
        nomes.layout = disp;
        nomes.variant = vari;
        nomes.options = opcoes[0] ? opcoes : NULL;
    } else {
        /* sem escolhas guardadas: a das variáveis XKB_DEFAULT_* (o lançador põe a da sessão de hoje), senão pt */
        nomes.layout = getenv("XKB_DEFAULT_LAYOUT") ? getenv("XKB_DEFAULT_LAYOUT") : "pt";
        nomes.variant = getenv("XKB_DEFAULT_VARIANT");
        nomes.options = getenv("XKB_DEFAULT_OPTIONS");
    }
    struct xkb_context *ctx = xkb_context_new(XKB_CONTEXT_NO_FLAGS);
    struct xkb_keymap *mapa = xkb_keymap_new_from_names(ctx, &nomes, XKB_KEYMAP_COMPILE_NO_FLAGS);
    if (!mapa) {
        wlr_log(WLR_ERROR, NOME ": a disposição \"%s\" (%s) não existe: fica a de omissão", nomes.layout, nomes.variant ? nomes.variant : "");
        mapa = xkb_keymap_new_from_names(ctx, NULL, XKB_KEYMAP_COMPILE_NO_FLAGS);
    }
    wlr_keyboard_set_keymap(wk, mapa);
    /* Num Lock ligado ao entrar (como o numlockx do X11) */
    if (json_bool(t, "numlock", true)) {
        const xkb_mod_index_t num = xkb_keymap_mod_get_index(mapa, XKB_MOD_NAME_NUM);
        if (num != XKB_MOD_INVALID)
            wlr_keyboard_notify_modifiers(wk, wk->modifiers.depressed, wk->modifiers.latched,
                                          wk->modifiers.locked | (1u << num), wk->modifiers.group);
    }
    xkb_keymap_unref(mapa);
    xkb_context_unref(ctx);
    /* repetição: o "atraso" em ms e o "ritmo" em teclas por segundo, como o xset r rate */
    wlr_keyboard_set_repeat_info(wk, (int32_t)json_num(t, "ritmo", 25), (int32_t)json_num(t, "atraso", 600));
    free(t);
}

static void aplicar_rato(struct servidor *s, struct wlr_input_device *dev) {
    (void)s;
#if WLR_HAS_LIBINPUT_BACKEND
    if (!wlr_input_device_is_libinput(dev)) return;     /* na janela de teste o rato é o do X: nada a mudar */
    struct libinput_device *li = wlr_libinput_get_device_handle(dev);
    if (!li) return;
    char *t = ler_texto("rato.json");
    const bool touchpad = libinput_device_config_tap_get_finger_count(li) > 0;
    double vel = json_num(t, touchpad ? "tpVelocidade" : "velocidade", 0.0);
    if (vel < -1) vel = -1;
    if (vel > 1) vel = 1;
    if (libinput_device_config_accel_is_available(li)) {
        libinput_device_config_accel_set_speed(li, vel);
        if (!touchpad)
            libinput_device_config_accel_set_profile(li, json_bool(t, "aceleracao", true)
                ? LIBINPUT_CONFIG_ACCEL_PROFILE_ADAPTIVE : LIBINPUT_CONFIG_ACCEL_PROFILE_FLAT);
    }
    if (libinput_device_config_scroll_has_natural_scroll(li))
        libinput_device_config_scroll_set_natural_scroll_enabled(li, json_bool(t, touchpad ? "tpNatural" : "natural", touchpad));
    if (libinput_device_config_left_handed_is_available(li))
        libinput_device_config_left_handed_set(li, json_bool(t, "canhoto", false));
    if (touchpad) {
        libinput_device_config_tap_set_enabled(li, json_bool(t, "tpTocar", true) ? LIBINPUT_CONFIG_TAP_ENABLED : LIBINPUT_CONFIG_TAP_DISABLED);
        if (libinput_device_config_dwt_is_available(li))
            libinput_device_config_dwt_set_enabled(li, json_bool(t, "tpDesligarAoEscrever", true)
                ? LIBINPUT_CONFIG_DWT_ENABLED : LIBINPUT_CONFIG_DWT_DISABLED);
    }
    free(t);
#else
    (void)dev;
#endif
}

/* a lista dos ratos e touchpads para a página Rato das Configurações (lá não há xinput) */
static void escrever_ratos(struct servidor *s) {
    const char *casa = getenv("HOME");
    if (!casa) return;
    char caminho[PATH_MAX], tmp[PATH_MAX + 8];
    snprintf(caminho, sizeof caminho, "%s/.cache/carinaeos/ratos-wl.json", casa);
    snprintf(tmp, sizeof tmp, "%s.novo", caminho);
    FILE *f = fopen(tmp, "w");
    if (!f) return;
    fputc('[', f);
    int i = 0;
    struct rato *r;
    wl_list_for_each_reverse(r, &s->ratos, link) {
        bool touchpad = false;
#if WLR_HAS_LIBINPUT_BACKEND
        if (wlr_input_device_is_libinput(r->dev)) {
            struct libinput_device *li = wlr_libinput_get_device_handle(r->dev);
            touchpad = li && libinput_device_config_tap_get_finger_count(li) > 0;
        }
#endif
        fprintf(f, "%s{\"id\": \"%d\", \"nome\": \"", i ? ", " : "", i + 1);
        for (const char *c = r->dev->name ? r->dev->name : "?"; *c; c++)
            if (*c != '"' && *c != '\\' && (unsigned char)*c >= 0x20) fputc(*c, f);
        fprintf(f, "\", \"touchpad\": %s}", touchpad ? "true" : "false");
        i++;
    }
    fputs("]\n", f);
    fclose(f);
    rename(tmp, caminho);
}

static void rato_destruido(struct wl_listener *l, void *data) {
    (void)data;
    struct rato *r = wl_container_of(l, r, destruir);
    struct servidor *s = r->s;
    wl_list_remove(&r->destruir.link);
    wl_list_remove(&r->link);
    free(r);
    escrever_ratos(s);
}

/* as Configurações gravaram o teclado.json ou o rato.json: aplica já */
static int escolhas_mudaram(int fd, uint32_t mascara, void *dados) {
    (void)mascara;
    struct servidor *s = dados;
    char buf[4096] __attribute__((aligned(__alignof__(struct inotify_event))));
    bool teclado = false, rato = false;
    ssize_t n;
    while ((n = read(fd, buf, sizeof buf)) > 0) {
        for (char *p = buf; p < buf + n;) {
            const struct inotify_event *e = (const struct inotify_event *)p;
            if (e->len) {
                if (!strcmp(e->name, "teclado.json")) teclado = true;
                if (!strcmp(e->name, "rato.json")) rato = true;
            }
            p += sizeof(struct inotify_event) + e->len;
        }
    }
    if (teclado) {
        struct teclado *t;
        wl_list_for_each(t, &s->teclados, link) if (!t->virtual) aplicar_teclado(s, t->wlr_keyboard);
        wlr_log(WLR_INFO, NOME ": teclado: as escolhas novas foram aplicadas");
    }
    if (rato) {
        struct rato *r;
        wl_list_for_each(r, &s->ratos, link) aplicar_rato(s, r->dev);
        wlr_log(WLR_INFO, NOME ": rato: as escolhas novas foram aplicadas");
    }
    return 0;
}

static void vigiar_escolhas(struct servidor *s) {
    const char *casa = getenv("HOME");
    if (!casa) return;
    char pasta[PATH_MAX];
    snprintf(pasta, sizeof pasta, "%s/.config/carinaeos", casa);
    mkdir(pasta, 0755);
    const int fd = inotify_init1(IN_NONBLOCK | IN_CLOEXEC);
    if (fd < 0) return;
    if (inotify_add_watch(fd, pasta, IN_CLOSE_WRITE | IN_MOVED_TO) < 0) { close(fd); return; }
    wl_event_loop_add_fd(wl_display_get_event_loop(s->display), fd, WL_EVENT_READABLE, escolhas_mudaram, s);
}

static void teclado_ligar(struct servidor *s, struct wlr_input_device *dev, bool virtual) {
    struct wlr_keyboard *wk = wlr_keyboard_from_input_device(dev);
    struct teclado *t = calloc(1, sizeof(*t));
    if (!t) return;
    t->s = s;
    t->wlr_keyboard = wk;
    t->virtual = virtual;
    if (!virtual) aplicar_teclado(s, wk);   /* disposição, repetição e Num Lock (teclado.json) */
    t->modificadores.notify = teclado_modificadores;
    wl_signal_add(&wk->events.modifiers, &t->modificadores);
    t->tecla.notify = teclado_tecla;
    wl_signal_add(&wk->events.key, &t->tecla);
    t->destruir.notify = teclado_destruir;
    wl_signal_add(&dev->events.destroy, &t->destruir);
    wlr_seat_set_keyboard(s->seat, wk);
    wl_list_insert(&s->teclados, &t->link);
}

static void novo_teclado(struct servidor *s, struct wlr_input_device *dev) {
    teclado_ligar(s, dev, false);
}

/* ---- acesso remoto (wayvnc): o teclado e o rato que vêm do telemóvel ---------------------------- */
static void novo_vteclado(struct wl_listener *l, void *data) {
    struct servidor *s = wl_container_of(l, s, novo_vteclado);
    struct wlr_virtual_keyboard_v1 *vk = data;
    teclado_ligar(s, &vk->keyboard.base, true);
    wlr_seat_set_capabilities(s->seat, WL_SEAT_CAPABILITY_POINTER | WL_SEAT_CAPABILITY_KEYBOARD);
    wlr_log(WLR_INFO, NOME ": acesso remoto: teclado ligado");
}

static void novo_vrato(struct wl_listener *l, void *data) {
    struct servidor *s = wl_container_of(l, s, novo_vrato);
    struct wlr_virtual_pointer_v1_new_pointer_event *ev = data;
    struct wlr_input_device *dev = &ev->new_pointer->pointer.base;
    wlr_cursor_attach_input_device(s->cursor, dev);
    if (ev->suggested_output) wlr_cursor_map_input_to_output(s->cursor, dev, ev->suggested_output);
    wlr_log(WLR_INFO, NOME ": acesso remoto: rato ligado");
}

static void nova_entrada(struct wl_listener *l, void *data) {
    struct servidor *s = wl_container_of(l, s, nova_entrada);
    struct wlr_input_device *dev = data;
    switch (dev->type) {
    case WLR_INPUT_DEVICE_KEYBOARD: novo_teclado(s, dev); break;
    case WLR_INPUT_DEVICE_POINTER: {
        wlr_cursor_attach_input_device(s->cursor, dev);
        struct rato *r = calloc(1, sizeof(*r));
        if (r) {
            r->s = s;
            r->dev = dev;
            r->destruir.notify = rato_destruido;
            wl_signal_add(&dev->events.destroy, &r->destruir);
            wl_list_insert(&s->ratos, &r->link);
            aplicar_rato(s, dev);
            escrever_ratos(s);
        }
        break;
    }
    default: break;
    }
    uint32_t caps = WL_SEAT_CAPABILITY_POINTER;
    if (!wl_list_empty(&s->teclados)) caps |= WL_SEAT_CAPABILITY_KEYBOARD;
    wlr_seat_set_capabilities(s->seat, caps);
}

static void pedido_cursor(struct wl_listener *l, void *data) {
    struct servidor *s = wl_container_of(l, s, pedido_cursor);
    struct wlr_seat_pointer_request_set_cursor_event *ev = data;
    if (s->seat->pointer_state.focused_client == ev->seat_client)
        wlr_cursor_set_surface(s->cursor, ev->surface, ev->hotspot_x, ev->hotspot_y);
}

static void pedido_selecao(struct wl_listener *l, void *data) {
    struct servidor *s = wl_container_of(l, s, pedido_selecao);
    struct wlr_seat_request_set_selection_event *ev = data;
    wlr_seat_set_selection(s->seat, ev->source, ev->serial);
}

/* ---- rato ------------------------------------------------------------------------------------- */
/* a janela debaixo do ponto. *sup = superfície da app (NULL se for a nossa moldura) */
static struct janela *janela_em(struct servidor *s, double lx, double ly, struct wlr_surface **sup, double *sx, double *sy) {
    *sup = NULL;
    struct wlr_scene_node *no = wlr_scene_node_at(&s->cena->tree.node, lx, ly, sx, sy);
    if (!no || no->type != WLR_SCENE_NODE_BUFFER) return NULL;
    struct wlr_scene_buffer *buf = wlr_scene_buffer_from_node(no);
    struct wlr_scene_surface *ss = wlr_scene_surface_try_from_buffer(buf);
    if (ss) *sup = ss->surface;
    struct wlr_scene_tree *arv = no->parent;
    while (arv && arv->node.data == NULL) arv = arv->node.parent;
    return arv ? arv->node.data : NULL;
}

static void largar(struct servidor *s) {
    s->modo = CURSOR_NORMAL;
    s->agarrada = NULL;
}

/* ---- zonas: arrastar uma janela com Shift (como na Gravidade X11) ---------------------------------- */
static void ler_zonas(struct servidor *s) {
    s->n_zonas = 0;
    char caminho[512];
    snprintf(caminho, sizeof(caminho), "%s/.config/carinaeos/zonas.conf", getenv("HOME") ? getenv("HOME") : "");
    FILE *f = fopen(caminho, "r");
    if (f) {
        char l[256];
        while (fgets(l, sizeof(l), f) && s->n_zonas < 16) {
            char *igual = strchr(l, '=');
            if (l[0] == '#' || !igual) continue;
            *igual = '\0';
            if (!strstr(l, "zona")) continue;
            struct zona_f z;
            if (sscanf(igual + 1, "%lf %lf %lf %lf", &z.x, &z.y, &z.w, &z.h) != 4) continue;
            if (z.w <= 0.01 || z.h <= 0.01 || z.x < 0 || z.y < 0 || z.x + z.w > 1.001 || z.y + z.h > 1.001) continue;
            s->zonas[s->n_zonas++] = z;
        }
        fclose(f);
    }
    if (s->n_zonas == 0) {     /* sem o editor: 25 / 50 / 25 */
        s->zonas[0] = (struct zona_f){ 0, 0, 0.25, 1 };
        s->zonas[1] = (struct zona_f){ 0.25, 0, 0.5, 1 };
        s->zonas[2] = (struct zona_f){ 0.75, 0, 0.25, 1 };
        s->n_zonas = 3;
    }
}

static struct wlr_box caixa_zona(struct servidor *s, const struct wlr_box *u, int i) {
    const struct zona_f *z = &s->zonas[i];
    struct wlr_box r;
    r.x = u->x + (int)(z->x * u->width + 0.5);
    r.y = u->y + (int)(z->y * u->height + 0.5);
    r.width = (int)((z->x + z->w) * u->width + 0.5) - (int)(z->x * u->width + 0.5);
    r.height = (int)((z->y + z->h) * u->height + 0.5) - (int)(z->y * u->height + 0.5);
    if (r.width < 60) r.width = 60;
    if (r.height < 30) r.height = 30;
    return r;
}

static int zona_em(struct servidor *s, const struct wlr_box *u, double px, double py) {
    for (int i = s->n_zonas - 1; i >= 0; --i) {       /* as de cima (desenhadas depois) primeiro */
        struct wlr_box r = caixa_zona(s, u, i);
        if (wlr_box_contains_point(&r, px, py)) return i;
    }
    return -1;
}

static void enviar_zonas(struct servidor *s, int realce, const struct wlr_box *u) {
    struct wl_resource *r;
    wl_resource_for_each(r, &s->shells) {
        if (u) carinae_shell_v1_send_zones(r, realce, u->x, u->y, u->width, u->height);
        else carinae_shell_v1_send_zones(r, -1, 0, 0, 0, 0);
    }
}

static void esconder_zonas(struct servidor *s) {
    if (!s->ver_zonas) return;
    s->ver_zonas = false;
    s->zona = -1;
    enviar_zonas(s, -1, NULL);
}

static bool shift_premido(struct servidor *s) {
    struct wlr_keyboard *k = wlr_seat_get_keyboard(s->seat);
    return k && (wlr_keyboard_get_modifiers(k) & WLR_MODIFIER_SHIFT);
}

/* põe a janela na zona i da área útil u */
static void por_em_zona(struct janela *j, int i, const struct wlr_box *u) {
    if (!j_pronta(j) || j->menu || j->shell || i < 0 || i >= j->s->n_zonas) return;
    if (!estado_especial(j)) guardar_posicao(j);
    if (j->ecra_inteiro) por_na_camada(j, false);
    j->maximizada = j->ecra_inteiro = false;
    j->encaixe = ENCAIXE_ZONA;
    j->zona = i;
    j_estado(j, false, false, WLR_EDGE_TOP | WLR_EDGE_BOTTOM | WLR_EDGE_LEFT | WLR_EDGE_RIGHT);
    const struct wlr_box r = caixa_zona(j->s, u, i);
    const int topo = margem_topo(j);
    colocar(j, r.x, r.y + topo);
    j_tamanho(j, r.width, r.height - topo);
    desenhar_moldura(j);
    tarefas_estados(j->s);
}

static void mover(struct servidor *s) {
    struct janela *j = s->agarrada;
    colocar(j, (int)(s->cursor->x - s->agarra_x), (int)(s->cursor->y - s->agarra_y));
    /* com Shift: as zonas aparecem (a Aurora desenha-as) e a de debaixo do rato fica acesa */
    struct wlr_box u;
    if (shift_premido(s) && caixa_monitor(s, s->cursor->x, s->cursor->y, &u)) {
        caixa_util(s, &u);
        if (!s->ver_zonas) ler_zonas(s);
        const int z = zona_em(s, &u, s->cursor->x, s->cursor->y);
        if (!s->ver_zonas || z != s->zona) {
            s->ver_zonas = true;
            s->zona = z;
            enviar_zonas(s, z, &u);
        }
    } else {
        esconder_zonas(s);
    }
}

/* largar o botão no fim de mover/redimensionar: zona, ou encaixar nas bordas do ecrã (como no X11) */
static void acabar_arrasto(struct servidor *s) {
    struct janela *j = s->agarrada;
    const bool movia = s->modo == CURSOR_MOVER;
    const bool via_zonas = s->ver_zonas;
    const int zona = s->ver_zonas ? s->zona : -1;
    largar(s);
    esconder_zonas(s);
    if (!j || !movia) return;
    const double px = s->cursor->x, py = s->cursor->y;
    struct wlr_box m;
    if (!caixa_monitor(s, px, py, &m)) return;
    if (zona >= 0) {
        struct wlr_box u = m;
        caixa_util(s, &u);
        por_em_zona(j, zona, &u);
        return;
    }
    if (via_zonas) return;             /* largou fora das zonas: fica onde está */
    /* nas bordas do ecrã (sem outro monitor do lado): cima maximiza, lados metade */
    if (py <= m.y + 1 && !wlr_output_layout_output_at(s->layout, px, m.y - 2)) maximizar(j, true);
    else if (px <= m.x + 1 && !wlr_output_layout_output_at(s->layout, m.x - 2, py)) encaixar(j, ENCAIXE_ESQ);
    else if (px >= m.x + m.width - 2 && !wlr_output_layout_output_at(s->layout, m.x + m.width + 1, py)) encaixar(j, ENCAIXE_DIR);
}

/* a posição do rato para a Aurora (canto ativo, agitar para achar o cursor), no máximo ~60 vezes por segundo */
static void enviar_rato(struct servidor *s, uint32_t tempo) {
    if (!s->seguir_rato || tempo - s->ultimo_rato_ms < 16) return;
    s->ultimo_rato_ms = tempo;
    struct wl_resource *r;
    wl_resource_for_each(r, &s->shells) carinae_shell_v1_send_pointer(r, (int)s->cursor->x, (int)s->cursor->y);
}

static void redimensionar(struct servidor *s) {
    struct janela *j = s->agarrada;
    double bx = s->cursor->x - s->agarra_x, by = s->cursor->y - s->agarra_y;
    int esq = s->agarra_caixa.x, dir = s->agarra_caixa.x + s->agarra_caixa.width;
    int cima = s->agarra_caixa.y, baixo = s->agarra_caixa.y + s->agarra_caixa.height;
    const int MIN = 120;
    if (s->agarra_bordas & WLR_EDGE_TOP) { cima = by; if (cima > baixo - MIN) cima = baixo - MIN; }
    else if (s->agarra_bordas & WLR_EDGE_BOTTOM) { baixo = by; if (baixo < cima + MIN) baixo = cima + MIN; }
    if (s->agarra_bordas & WLR_EDGE_LEFT) { esq = bx; if (esq > dir - MIN) esq = dir - MIN; }
    else if (s->agarra_bordas & WLR_EDGE_RIGHT) { dir = bx; if (dir < esq + MIN) dir = esq + MIN; }
    colocar(j, esq, cima);
    j_tamanho(j, dir - esq, baixo - cima);
}

static void comecar_agarrar(struct janela *j, enum modo_cursor modo, uint32_t bordas) {
    struct servidor *s = j->s;
    if (j->menu || j->shell) return;
    if (estado_especial(j)) {
        /* agarrar uma janela maximizada/encaixada: volta ao tamanho de antes, debaixo do rato */
        struct wlr_box g = geometria(j);
        double frac = g.width > 0 ? (s->cursor->x - j->x) / g.width : 0.5;
        repor(j);
        if (modo == CURSOR_MOVER && j->antes.width > 0)
            colocar(j, (int)(s->cursor->x - frac * j->antes.width), (int)(s->cursor->y + margem_topo(j) / 2.0));
    }
    s->agarrada = j;
    s->modo = modo;
    if (modo == CURSOR_MOVER) {
        s->agarra_x = s->cursor->x - j->x;
        s->agarra_y = s->cursor->y - j->y;
    } else {
        struct wlr_box g = geometria(j);
        double bx = j->x + ((bordas & WLR_EDGE_RIGHT) ? g.width : 0);
        double by = j->y + ((bordas & WLR_EDGE_BOTTOM) ? g.height : 0);
        s->agarra_x = s->cursor->x - bx;
        s->agarra_y = s->cursor->y - by;
        s->agarra_caixa = (struct wlr_box){ j->x, j->y, g.width, g.height };
        s->agarra_bordas = bordas;
    }
}

static void apagar_hover(struct servidor *s) {
    if (s->sob_rato && (s->sob_rato->hover != BOTAO_NENHUM)) {
        s->sob_rato->hover = BOTAO_NENHUM;
        desenhar_moldura(s->sob_rato);
    }
    s->sob_rato = NULL;
}

static void movimento(struct servidor *s, uint32_t tempo) {
    if (s->modo == CURSOR_MOVER) { mover(s); return; }
    if (s->modo == CURSOR_REDIMENSIONAR) { redimensionar(s); return; }
    double sx, sy;
    struct wlr_surface *sup = NULL;
    struct janela *j = janela_em(s, s->cursor->x, s->cursor->y, &sup, &sx, &sy);
    if (s->bloqueado) {
        /* bloqueado: o rato só existe para o ecrã de bloqueio */
        if (sup && e_bloqueio(j)) {
            wlr_seat_pointer_notify_enter(s->seat, sup, sx, sy);
            wlr_seat_pointer_notify_motion(s->seat, tempo, sx, sy);
        } else {
            wlr_cursor_set_xcursor(s->cursor, s->cursores, "default");
            wlr_seat_pointer_clear_focus(s->seat);
        }
        return;
    }
    if (j && !sup) {
        /* em cima da nossa moldura: botões acesos e o cursor das bordas */
        double lx = s->cursor->x - j->arvore->node.x, ly = s->cursor->y - j->arvore->node.y;
        int b = botao_em(j, lx, ly);
        if (s->sob_rato != j) apagar_hover(s);
        s->sob_rato = j;
        if (b != j->hover) { j->hover = b; desenhar_moldura(j); }
        wlr_cursor_set_xcursor(s->cursor, s->cursores, b != BOTAO_NENHUM ? "default" : cursor_bordas(bordas_em(j, lx, ly)));
        wlr_seat_pointer_clear_focus(s->seat);
        return;
    }
    apagar_hover(s);
    if (!j) wlr_cursor_set_xcursor(s->cursor, s->cursores, "default");
    if (sup) {
        wlr_seat_pointer_notify_enter(s->seat, sup, sx, sy);
        wlr_seat_pointer_notify_motion(s->seat, tempo, sx, sy);
    } else {
        wlr_seat_pointer_clear_focus(s->seat);
    }
}

static void cursor_motion(struct wl_listener *l, void *data) {
    struct servidor *s = wl_container_of(l, s, cursor_motion);
    struct wlr_pointer_motion_event *ev = data;
    atividade(s);
    wlr_cursor_move(s->cursor, &ev->pointer->base, ev->delta_x, ev->delta_y);
    movimento(s, ev->time_msec);
    enviar_rato(s, ev->time_msec);
}

static void cursor_motion_absolute(struct wl_listener *l, void *data) {
    struct servidor *s = wl_container_of(l, s, cursor_motion_absolute);
    struct wlr_pointer_motion_absolute_event *ev = data;
    atividade(s);
    wlr_cursor_warp_absolute(s->cursor, &ev->pointer->base, ev->x, ev->y);
    movimento(s, ev->time_msec);
    enviar_rato(s, ev->time_msec);
}

static bool mod_premido(struct servidor *s) {
    struct wlr_keyboard *k = wlr_seat_get_keyboard(s->seat);
    return k && (wlr_keyboard_get_modifiers(k) & s->mod) == s->mod;
}

#define BTN_ESQ 0x110
#define BTN_DIR 0x111

static void clique_moldura(struct janela *j, struct wlr_pointer_button_event *ev, bool premido) {
    struct servidor *s = j->s;
    double lx = s->cursor->x - j->arvore->node.x, ly = s->cursor->y - j->arvore->node.y;
    int b = botao_em(j, lx, ly);
    if (premido) {
        if (ev->button != BTN_ESQ) return;
        if (b != BOTAO_NENHUM) { j->premido = b; desenhar_moldura(j); return; }
        uint32_t bordas = bordas_em(j, lx, ly);
        if (bordas) { comecar_agarrar(j, CURSOR_REDIMENSIONAR, bordas); return; }
        if (ly <= TITULO) {
            /* duplo clique no título: maximizar / repor */
            if (s->ultimo_clique_janela == j && ev->time_msec - s->ultimo_clique_tempo < 400) {
                s->ultimo_clique_janela = NULL;
                maximizar(j, !estado_especial(j));
                return;
            }
            s->ultimo_clique_janela = j;
            s->ultimo_clique_tempo = ev->time_msec;
            comecar_agarrar(j, CURSOR_MOVER, 0);
        }
        return;
    }
    /* soltar: o botão só conta se ainda estiver por cima dele */
    int p = j->premido;
    j->premido = BOTAO_NENHUM;
    if (p == BOTAO_NENHUM) return;
    desenhar_moldura(j);
    if (p != b) return;
    if (p == BOTAO_FECHAR) j_fechar(j);
    else if (p == BOTAO_MINIMIZAR) minimizar(j);
    else if (p == BOTAO_MAXIMIZAR) maximizar(j, !estado_especial(j));
}

static void cursor_button(struct wl_listener *l, void *data) {
    struct servidor *s = wl_container_of(l, s, cursor_button);
    struct wlr_pointer_button_event *ev = data;
    atividade(s);
    double sx, sy;
    struct wlr_surface *sup = NULL;
    struct janela *j = janela_em(s, s->cursor->x, s->cursor->y, &sup, &sx, &sy);

    if (s->bloqueado) {
        if (s->modo != CURSOR_NORMAL) largar(s);
        if (sup && e_bloqueio(j)) {
            if (ev->state == WL_POINTER_BUTTON_STATE_PRESSED) focar_papel(j);
            wlr_seat_pointer_notify_button(s->seat, ev->time_msec, ev->button, ev->state);
        }
        return;
    }

    if (ev->state == WL_POINTER_BUTTON_STATE_RELEASED) {
        if (s->modo != CURSOR_NORMAL) {
            acabar_arrasto(s);
            /* quando foi a própria app que pediu para ser arrastada (Chrome, apps GTK com a barra delas), ela
               recebeu o "carregar" e tem de receber o "largar": sem isto ficava à espera dele e deixava de
               responder aos cliques na barra (não fechava nem se movia outra vez) */
            wlr_seat_pointer_notify_button(s->seat, ev->time_msec, ev->button, ev->state);
            return;
        }
        if (j && !sup) { clique_moldura(j, ev, false); return; }
        /* soltou fora do botão carregado: apaga-o */
        struct janela *k;
        wl_list_for_each(k, &s->janelas, link)
            if (k->premido != BOTAO_NENHUM) { k->premido = BOTAO_NENHUM; desenhar_moldura(k); }
        wlr_seat_pointer_notify_button(s->seat, ev->time_msec, ev->button, ev->state);
        return;
    }
    if (j && j->shell) {
        /* uma peça da Aurora: o clique vai para ela; o teclado só se ela o aceitar. Se não aceita (a barra,
           a Dock, o fundo), o painel que tinha o teclado perde-o — e fecha, como ao clicar fora no X11 */
        if (j->shell->teclado == CARINAE_SHELL_SURFACE_V1_KEYBOARD_ON_DEMAND) focar_papel(j);
        else if (s->foco_papel && s->foco_papel != j) largar_foco_papel(s);
        wlr_seat_pointer_notify_button(s->seat, ev->time_msec, ev->button, ev->state);
        return;
    }
    if (!j && s->foco_papel) largar_foco_papel(s);   /* clique no vazio: idem */
    if (j && !j->menu) focar(j);
    /* modificador + botão: mover (esquerdo) ou redimensionar (direito), em qualquer ponto da janela */
    if (j && !j->menu && mod_premido(s)) {
        if (ev->button == BTN_ESQ) { comecar_agarrar(j, CURSOR_MOVER, 0); return; }
        if (ev->button == BTN_DIR) {
            struct wlr_box g = geometria(j);
            double cx = s->cursor->x - j->x, cy = s->cursor->y - j->y;
            uint32_t b = (cx < g.width / 2.0 ? WLR_EDGE_LEFT : WLR_EDGE_RIGHT) | (cy < g.height / 2.0 ? WLR_EDGE_TOP : WLR_EDGE_BOTTOM);
            comecar_agarrar(j, CURSOR_REDIMENSIONAR, b);
            return;
        }
    }
    if (j && !sup) { clique_moldura(j, ev, true); return; }
    wlr_seat_pointer_notify_button(s->seat, ev->time_msec, ev->button, ev->state);
}

static void cursor_axis(struct wl_listener *l, void *data) {
    struct servidor *s = wl_container_of(l, s, cursor_axis);
    struct wlr_pointer_axis_event *ev = data;
    atividade(s);
    wlr_seat_pointer_notify_axis(s->seat, ev->time_msec, ev->orientation, ev->delta, ev->delta_discrete,
                                 ev->source, ev->relative_direction);
}

static void cursor_frame(struct wl_listener *l, void *data) {
    (void)data;
    struct servidor *s = wl_container_of(l, s, cursor_frame);
    wlr_seat_pointer_notify_frame(s->seat);
}

/* ---- luz noturna e brilho: a tabela de gama de cada monitor (como o xrandr --gamma --brightness) ---- */
static void aplicar_gama(struct servidor *s, struct wlr_output *o) {
    const size_t n = wlr_output_get_gamma_size(o);
    if (n < 2) {
        static bool avisado = false;
        if (!avisado && (s->gama[0] != 1000 || s->gama[1] != 1000 || s->gama[2] != 1000 || s->gama[3] != 1000)) {
            wlr_log(WLR_INFO, NOME ": o monitor %s não aceita gama (na janela de teste é normal): sem luz noturna", o->name);
            avisado = true;
        }
        return;
    }
    uint16_t *t = calloc(3 * n, sizeof(uint16_t));
    if (!t) return;
    const double brilho = s->gama[3] / 1000.0;
    for (int c = 0; c < 3; ++c) {
        double g = s->gama[c] / 1000.0;
        if (g < 0.1) g = 0.1;
        for (size_t i = 0; i < n; ++i) {
            double v = pow((double)i / (double)(n - 1), 1.0 / g) * brilho;
            if (v < 0) v = 0;
            if (v > 1) v = 1;
            t[c * n + i] = (uint16_t)(v * 65535.0 + 0.5);
        }
    }
    /* com o monitor já a desenhar, a gama vai junto com o próximo desenho: mandá-la à parte, a meio de uma troca
       de imagem, dava "Atomic commit failed: Device or resource busy" e saltava imagens */
    struct monitor *m;
    wl_list_for_each(m, &s->monitores, link) {
        if (m->wlr_output != o) continue;
        free(t);
        m->gama_pendente = true;
        wlr_output_schedule_frame(o);
        return;
    }
    struct wlr_output_state st;
    wlr_output_state_init(&st);
    wlr_output_state_set_gamma_lut(&st, n, t, t + n, t + 2 * n);
    if (!wlr_output_commit_state(o, &st)) wlr_log(WLR_ERROR, NOME ": a gama do monitor %s não foi aceite", o->name);
    wlr_output_state_finish(&st);
    free(t);
}

/* a tabela de gama (luz noturna + brilho) dentro de um estado; falso se o monitor não aceita gama */
static bool gama_no_estado(struct servidor *s, struct wlr_output *o, struct wlr_output_state *st) {
    const size_t n = wlr_output_get_gamma_size(o);
    if (n < 2) return false;
    uint16_t *t = calloc(3 * n, sizeof(uint16_t));
    if (!t) return false;
    const double brilho = s->gama[3] / 1000.0;
    for (int c = 0; c < 3; ++c) {
        double g = s->gama[c] / 1000.0;
        if (g < 0.1) g = 0.1;
        for (size_t i = 0; i < n; ++i) {
            double v = pow((double)i / (double)(n - 1), 1.0 / g) * brilho;
            if (v < 0) v = 0;
            if (v > 1) v = 1;
            t[c * n + i] = (uint16_t)(v * 65535.0 + 0.5);
        }
    }
    wlr_output_state_set_gamma_lut(st, n, t, t + n, t + 2 * n);
    free(t);
    return true;
}

/* ---- monitores -------------------------------------------------------------------------------- */
static void monitor_frame(struct wl_listener *l, void *data) {
    (void)data;
    struct monitor *m = wl_container_of(l, m, frame);
    struct wlr_scene_output *so = wlr_scene_get_scene_output(m->s->cena, m->wlr_output);
    if (!so) return;                   /* desligado nas Telas */
    if (m->gama_pendente) {
        struct wlr_output_state st;
        wlr_output_state_init(&st);
        gama_no_estado(m->s, m->wlr_output, &st);
        if (wlr_scene_output_build_state(so, &st, NULL) && wlr_output_commit_state(m->wlr_output, &st))
            m->gama_pendente = false;
        else
            wlr_output_schedule_frame(m->wlr_output);   /* tenta outra vez no próximo */
        wlr_output_state_finish(&st);
    } else if (!wlr_scene_output_commit(so, NULL)) {
        /* a placa recusou esta imagem (Intel com dois monitores: "Atomic commit failed: Device or resource busy",
           porque o outro monitor ainda estava a trocar a dele). Sem pedir outra, este monitor ficava parado até
           alguma coisa mexer — e as janelas dele (o ElegooSlicer) paravam à espera. Tenta no próximo. */
        wlr_output_schedule_frame(m->wlr_output);
    }
    struct timespec agora;
    clock_gettime(CLOCK_MONOTONIC, &agora);
    wlr_scene_output_send_frame_done(so, &agora);
}

static void monitor_pedido_estado(struct wl_listener *l, void *data) {
    struct monitor *m = wl_container_of(l, m, pedido_estado);
    const struct wlr_output_event_request_state *ev = data;
    wlr_output_commit_state(m->wlr_output, ev->state);
}

static void monitor_destruir(struct wl_listener *l, void *data) {
    (void)data;
    struct monitor *m = wl_container_of(l, m, destruir);
    struct servidor *s = m->s;
    wl_list_remove(&m->frame.link);
    wl_list_remove(&m->pedido_estado.link);
    wl_list_remove(&m->destruir.link);
    wl_list_remove(&m->link);
    free(m);
    /* na janela de teste: fechar a janela (o único "monitor") acaba a sessão de teste */
    if (s->aninhado && wl_list_empty(&s->monitores)) wl_display_terminate(s->display);
}

/* o backend pode acabar sozinho (na janela de teste: fechou-se o Xephyr). Largamos já os nossos sinais
   (o wlroots aborta se ainda estiverem ligados) e saímos limpos. */
static void backend_destruido(struct wl_listener *l, void *data) {
    (void)data;
    struct servidor *s = wl_container_of(l, s, backend_destruido);
    wl_list_remove(&s->backend_destruido.link);
    wl_list_remove(&s->nova_entrada.link);
    wl_list_remove(&s->novo_monitor.link);
    s->backend_morto = true;
    wlr_log(WLR_INFO, NOME ": o ecrã acabou (janela de teste fechada?): a sair");
    wl_display_terminate(s->display);
}

static void novo_monitor(struct wl_listener *l, void *data) {
    struct servidor *s = wl_container_of(l, s, novo_monitor);
    struct wlr_output *o = data;
    wlr_output_init_render(o, s->allocator, s->renderer);
    struct wlr_output_state st;
    wlr_output_state_init(&st);
    wlr_output_state_set_enabled(&st, true);
    struct wlr_output_mode *modo = wlr_output_preferred_mode(o);
    if (modo) {
        wlr_output_state_set_mode(&st, modo);
    } else {
        /* dentro de uma janela não há "modos": usamos o tamanho pedido (--tamanho LxA) */
        int w = 1600, h = 900;
        const char *t = getenv("GRAVIDADE_WL_TAMANHO");
        if (t) sscanf(t, "%dx%d", &w, &h);
        wlr_output_state_set_custom_mode(&st, w, h, 0);
    }
    if (!wlr_output_commit_state(o, &st))
        wlr_log(WLR_ERROR, NOME ": o monitor %s não aceitou acender (%dx%d)", o->name, modo ? modo->width : 0, modo ? modo->height : 0);
    wlr_output_state_finish(&st);
    aplicar_gama(s, o);           /* a luz noturna, se estiver ligada */

    struct monitor *m = calloc(1, sizeof(*m));
    m->s = s;
    m->wlr_output = o;
    m->frame.notify = monitor_frame;
    wl_signal_add(&o->events.frame, &m->frame);
    m->pedido_estado.notify = monitor_pedido_estado;
    wl_signal_add(&o->events.request_state, &m->pedido_estado);
    m->destruir.notify = monitor_destruir;
    wl_signal_add(&o->events.destroy, &m->destruir);
    wl_list_insert(&s->monitores, &m->link);

    struct wlr_output_layout_output *lo = wlr_output_layout_add_auto(s->layout, o);
    struct wlr_scene_output *so = wlr_scene_output_create(s->cena, o);
    wlr_scene_output_layout_add_output(s->cena_layout, lo, so);
    wlr_log(WLR_INFO, NOME ": monitor %s ligado (%dx%d)", o->name, o->width, o->height);
    /* ligou-se outro monitor com a sessão a correr: a disposição guardada nas Telas (se houver) */
    if (s->a_correr && m->link.next != &s->monitores) correr("sleep 1; carinae-telas-wl --aplicar");
}

/* ---- decorações: as apps que aceitam ficam com a moldura do CarinaeOS --------------------------- */
static void aplicar_decoracao(struct janela *j) {
    if (!j->xdg || !j->decoracao || !j->xdg->base->initialized) return;
    /* a app pede para desenhar a sua própria barra (Claude, Chrome, VS Code e outras Electron "sem moldura"):
       respeita-se, como na sessão X11 — senão ficavam duas barras de título */
    if (j->decoracao->requested_mode == WLR_XDG_TOPLEVEL_DECORATION_V1_MODE_CLIENT_SIDE || e_teclado_virtual(j)) {
        wlr_xdg_toplevel_decoration_v1_set_mode(j->decoracao, WLR_XDG_TOPLEVEL_DECORATION_V1_MODE_CLIENT_SIDE);
        if (j->decorada) {
            j->decorada = false;
            if (j->moldura) wlr_scene_node_set_enabled(&j->moldura->node, false);
            if (j->mapeada) colocar(j, j->x, j->y);
        }
        return;
    }
    /* as outras (e as que não dizem nada) ficam com a moldura do CarinaeOS */
    wlr_xdg_toplevel_decoration_v1_set_mode(j->decoracao, WLR_XDG_TOPLEVEL_DECORATION_V1_MODE_SERVER_SIDE);
    if (j->shell) return;       /* as peças da Aurora não têm moldura (e o Qt também não desenha a sua) */
    if (!j->decorada) {
        j->decorada = true;
        if (j->mapeada) { colocar(j, j->x, j->y); desenhar_moldura(j); }
    }
}

static void deco_modo(struct wl_listener *l, void *data) {
    (void)data;
    struct janela *j = wl_container_of(l, j, deco_modo);
    aplicar_decoracao(j);
}

static void deco_destruir(struct wl_listener *l, void *data) {
    (void)data;
    struct janela *j = wl_container_of(l, j, deco_destruir);
    wl_list_remove(&j->deco_modo.link);
    wl_list_remove(&j->deco_destruir.link);
    j->decoracao = NULL;
    j->decorada = false;
    if (j->moldura) wlr_scene_node_set_enabled(&j->moldura->node, false);
    if (j->mapeada) colocar(j, j->x, j->y);
}

static void nova_decoracao(struct wl_listener *l, void *data) {
    struct servidor *s = wl_container_of(l, s, nova_decoracao);
    struct wlr_xdg_toplevel_decoration_v1 *d = data;
    struct janela *j;
    wl_list_for_each(j, &s->todas, link_todas) {
        if (j->xdg != d->toplevel) continue;
        j->decoracao = d;
        j->deco_modo.notify = deco_modo;
        wl_signal_add(&d->events.request_mode, &j->deco_modo);
        j->deco_destruir.notify = deco_destruir;
        wl_signal_add(&d->events.destroy, &j->deco_destruir);
        aplicar_decoracao(j);
        return;
    }
}

/* ---- janelas (comum) -------------------------------------------------------------------------- */
static void centrar_nova(struct janela *j) {
    struct wlr_box m, g = geometria(j);
    int x = 0, y = 0;
    if (caixa_monitor(j->s, j->s->cursor->x, j->s->cursor->y, &m)) {
        caixa_util(j->s, &m);
        x = m.x + (m.width - g.width) / 2;
        y = m.y + (m.height - g.height + margem_topo(j)) / 2;
        if (x < m.x) x = m.x;
        if (y < m.y + margem_topo(j)) y = m.y + margem_topo(j);
    }
    colocar(j, x, y);
    j->posicionada = true;
}

static void janela_map(struct wl_listener *l, void *data) {
    (void)data;
    struct janela *j = wl_container_of(l, j, map);
    struct servidor *s = j->s;
    j->mapeada = true;
    if (j->menu) {
        /* menus e dicas das apps X11: onde a app pediu, por cima de tudo, sem moldura */
        wlr_scene_node_set_enabled(&j->arvore->node, true);
        colocar(j, j->xs->x, j->xs->y);
        wlr_scene_node_raise_to_top(&j->arvore->node);
#if WLR_VERSION_MAJOR == 0 && WLR_VERSION_MINOR < 18
        if (wlr_xwayland_or_surface_wants_focus(j->xs)) dar_teclado(s, j->xs->surface);
#else
        if (wlr_xwayland_surface_override_redirect_wants_focus(j->xs)) dar_teclado(s, j->xs->surface);
#endif
        return;
    }
    if (j->shell) {
        /* uma peça da Aurora: onde ela disse, na camada do seu papel, sem moldura nem lista */
        struct sup_shell *ss = j->shell;
        wlr_scene_node_set_enabled(&j->arvore->node, true);
        colocar(j, ss->tem_posicao ? ss->x : j->x, ss->tem_posicao ? ss->y : j->y);
        wlr_scene_node_raise_to_top(&j->arvore->node);
        if (ss->focar_ao_mapear) { ss->focar_ao_mapear = false; focar_papel(j); }
        /* o ecrã de bloqueio recebe logo o teclado (se outro ecrã de bloqueio ainda não o tiver) */
        if (e_bloqueio(j) && !e_bloqueio(s->foco_papel)) focar_papel(j);
        if (ss->reserva > 0) reaplicar_reservas(s);
        return;
    }
    /* uma janela nova fica na área de trabalho à vista */
    if (!j->area_definida) { j->area = s->area; j->area_definida = true; }
    wl_list_insert(&s->janelas, &j->link);
    j->na_lista = true;
    atualizar_visivel(j);
    if (!j->posicionada) centrar_nova(j);
    if (e_teclado_virtual(j)) {
        /* em baixo, ao centro do monitor do rato, por cima de tudo; não entra na Dock */
        struct wlr_box m, g = geometria(j);
        if (caixa_monitor(s, s->cursor->x, s->cursor->y, &m))
            colocar(j, m.x + (m.width - g.width) / 2, m.y + m.height - g.height - 8);
        wlr_scene_node_reparent(&j->arvore->node, s->camada_sobre);
        wlr_scene_node_raise_to_top(&j->arvore->node);
        return;
    }
    /* pediu ecrã inteiro / maximizada antes de aparecer: fica já assim */
    if (j->xdg && j->xdg->requested.fullscreen) ecra_inteiro(j, true);
    else if (j->xdg && j->xdg->requested.maximized) maximizar(j, true);
    desenhar_moldura(j);
    focar(j);
    /* entra na lista de tarefas (as janelas filhas, como os diálogos, não) */
    if (!(j->xdg && j->xdg->parent)) tarefas_abrir(j);
}

static void janela_unmap(struct wl_listener *l, void *data) {
    (void)data;
    struct janela *j = wl_container_of(l, j, unmap);
    struct servidor *s = j->s;
    if (j == s->agarrada) largar(s);
    if (j == s->sob_rato) s->sob_rato = NULL;
    if (j == s->ultimo_clique_janela) s->ultimo_clique_janela = NULL;
    if (!j->mapeada) return;
    j->mapeada = false;
    wlr_scene_node_set_enabled(&j->arvore->node, false);   /* a moldura sai com a janela */
    if (j->menu) return;
    if (j->shell) {
        if (s->foco_papel == j) {
            s->foco_papel = NULL;
            wlr_seat_keyboard_notify_clear_focus(s->seat);
            if (s->bloqueado) {
                /* bloqueado: o teclado passa para outro ecrã de bloqueio (nunca para uma janela de fora) */
                struct sup_shell *x;
                wl_list_for_each(x, &s->superficies_shell, link)
                    if (x->janela && x->janela != j && x->janela->mapeada && e_bloqueio(x->janela)) { focar_papel(x->janela); break; }
            } else {
                struct janela *outra = primeira_visivel(s);
                if (outra) focar(outra);
            }
        }
        if (j->shell->reserva > 0) reaplicar_reservas(s);
        return;
    }
    tarefas_fechar(j);
    if (j->na_lista) { wl_list_remove(&j->link); j->na_lista = false; }
    struct janela *outra = primeira_visivel(s);
    if (outra) focar(outra);
}

static void janela_commit(struct wl_listener *l, void *data) {
    (void)data;
    struct janela *j = wl_container_of(l, j, commit);
    if (j->xdg && j->xdg->base->initial_commit) {
        /* a app pode pedir logo ecrã inteiro ou maximizada (antes de aparecer): já vai com esse tamanho */
        struct wlr_box m;
        const bool cheia = j->xdg->requested.fullscreen, max = j->xdg->requested.maximized;
        if ((cheia || max) && !j->shell && caixa_monitor(j->s, j->s->cursor->x, j->s->cursor->y, &m)) {
            if (!cheia) caixa_util(j->s, &m);
            wlr_xdg_toplevel_set_fullscreen(j->xdg, cheia);
            wlr_xdg_toplevel_set_maximized(j->xdg, max && !cheia);
            wlr_xdg_toplevel_set_size(j->xdg, m.width, m.height - (cheia ? 0 : TITULO));
        } else {
            wlr_xdg_toplevel_set_size(j->xdg, 0, 0);   /* a app escolhe o tamanho */
        }
        aplicar_decoracao(j);
        return;
    }
    if (!j->mapeada || j->menu) return;
    /* a app mudou de tamanho (ou de margens): a moldura acompanha */
    struct wlr_box g = geometria(j);
    const int W = g.width + 2 * margem_lado(j), H = g.height + margem_topo(j) + margem_lado(j);
    if (j->conteudo) wlr_scene_node_set_position(&j->conteudo->node, margem_lado(j) - g.x, margem_topo(j) - g.y);
    if (j->decorada && (W != j->moldura_w || H != j->moldura_h)) desenhar_moldura(j);
}

static void janela_pedido_mover(struct wl_listener *l, void *data) {
    (void)data;
    struct janela *j = wl_container_of(l, j, pedido_mover);
    comecar_agarrar(j, CURSOR_MOVER, 0);
}

static void janela_pedido_redimensionar(struct wl_listener *l, void *data) {
    struct janela *j = wl_container_of(l, j, pedido_redimensionar);
    uint32_t bordas;
    if (j->xs) bordas = ((struct wlr_xwayland_resize_event *)data)->edges;
    else bordas = ((struct wlr_xdg_toplevel_resize_event *)data)->edges;
    comecar_agarrar(j, CURSOR_REDIMENSIONAR, bordas);
}

static void janela_pedido_maximizar(struct wl_listener *l, void *data) {
    (void)data;
    struct janela *j = wl_container_of(l, j, pedido_maximizar);
    if (j->xs) {
        maximizar(j, !j->maximizada);
        return;
    }
    if (!j->xdg->base->initialized) return;
    maximizar(j, j->xdg->requested.maximized);
    wlr_xdg_surface_schedule_configure(j->xdg->base);
}

static void janela_pedido_ecra_inteiro(struct wl_listener *l, void *data) {
    (void)data;
    struct janela *j = wl_container_of(l, j, pedido_ecra_inteiro);
    if (j->xs) {
        ecra_inteiro(j, j->xs->fullscreen);
        return;
    }
    if (!j->xdg->base->initialized) return;
    ecra_inteiro(j, j->xdg->requested.fullscreen);
    wlr_xdg_surface_schedule_configure(j->xdg->base);
}

static void janela_pedido_minimizar(struct wl_listener *l, void *data) {
    struct janela *j = wl_container_of(l, j, pedido_minimizar);
    if (j->xs) {
        struct wlr_xwayland_minimize_event *ev = data;
        if (ev->minimize) minimizar(j);
        else focar(j);
        return;
    }
    minimizar(j);
}

static void janela_titulo(struct wl_listener *l, void *data) {
    (void)data;
    struct janela *j = wl_container_of(l, j, titulo);
    if (j->mapeada) desenhar_moldura(j);
    tarefas_texto(j);
}

static void janela_app_id(struct wl_listener *l, void *data) {
    (void)data;
    struct janela *j = wl_container_of(l, j, app_id);
    tarefas_texto(j);
}

/* ---- janelas Wayland (xdg) -------------------------------------------------------------------- */
static void janela_destruir(struct wl_listener *l, void *data) {
    (void)data;
    struct janela *j = wl_container_of(l, j, destruir);
    if (j->decoracao) {
        wl_list_remove(&j->deco_modo.link);
        wl_list_remove(&j->deco_destruir.link);
    }
    wl_list_remove(&j->map.link);
    wl_list_remove(&j->unmap.link);
    wl_list_remove(&j->commit.link);
    wl_list_remove(&j->destruir.link);
    wl_list_remove(&j->pedido_mover.link);
    wl_list_remove(&j->pedido_redimensionar.link);
    wl_list_remove(&j->pedido_maximizar.link);
    wl_list_remove(&j->pedido_ecra_inteiro.link);
    wl_list_remove(&j->pedido_minimizar.link);
    wl_list_remove(&j->titulo.link);
    wl_list_remove(&j->app_id.link);
    wl_list_remove(&j->sem_resposta.link);
    wl_list_remove(&j->link_todas);
    tarefas_fechar(j);
    if (j->na_lista) { wl_list_remove(&j->link); j->na_lista = false; }
    if (j->shell) { j->shell->janela = NULL; j->shell = NULL; }
    if (j->s->foco_papel == j) j->s->foco_papel = NULL;
    if (j->s->sob_rato == j) j->s->sob_rato = NULL;
    if (j->s->ultimo_clique_janela == j) j->s->ultimo_clique_janela = NULL;
    if (j->s->agarrada == j) largar(j->s);
    wlr_scene_node_destroy(&j->arvore->node);
    free(j);
}

/* As janelas escondidas (noutra área de trabalho, minimizadas ou tapadas) não recebem "frames" da cena. Muitas apps
   (Qt, GTK, Chromium/Electron, tudo o que usa o Mesa com vsync) ficam então paradas à espera dentro do
   eglSwapBuffers — e uma app parada nem o "fechar" ouve. Quatro vezes por segundo damos-lhes um frame para não
   ficarem presas (como fazem o KWin e o Mutter); as que estão à vista continuam com os frames do monitor. */
#define BATIDA_MS 250
static void frame_para(struct wlr_surface *sup, int sx, int sy, void *dados) {
    (void)sx; (void)sy;
    wlr_surface_send_frame_done(sup, dados);
}
static void frame_tapada(struct wlr_scene_buffer *sb, int sx, int sy, void *dados) {
    (void)sx; (void)sy;
    if (sb->primary_output) return;    /* um monitor mostra-a: recebe os frames dele */
    struct wlr_scene_surface *ss = wlr_scene_surface_try_from_buffer(sb);
    if (ss && ss->surface) wlr_surface_send_frame_done(ss->surface, dados);
}
static int batida_janelas(void *dados) {
    struct servidor *s = dados;
    struct timespec agora;
    clock_gettime(CLOCK_MONOTONIC, &agora);
    struct janela *j;
    wl_list_for_each(j, &s->todas, link_todas) {
        if (!j->xdg || !j->xdg->base->surface->mapped) continue;
        if (j->shell) continue;
        if (!j->arvore->node.enabled)
            wlr_xdg_surface_for_each_surface(j->xdg->base, frame_para, &agora);
        else   /* à vista mas talvez tapada por outra: só as partes que nenhum monitor está a mostrar */
            wlr_scene_node_for_each_buffer(&j->conteudo->node, frame_tapada, &agora);
    }
    wl_event_source_timer_update(s->batida, BATIDA_MS);
    return 0;
}

static void nova_janela(struct wl_listener *l, void *data) {
    struct servidor *s = wl_container_of(l, s, nova_janela);
    struct wlr_xdg_toplevel *xdg = data;
    struct janela *j = calloc(1, sizeof(*j));
    j->s = s;
    j->xdg = xdg;
    j->hover = j->premido = BOTAO_NENHUM;
    j->arvore = wlr_scene_tree_create(s->camada_janelas);
    j->arvore->node.data = j;
    j->conteudo = wlr_scene_xdg_surface_create(j->arvore, xdg->base);
    xdg->base->data = j->conteudo;      /* os menus (popups) penduram-se aqui */
    wl_list_insert(&s->todas, &j->link_todas);
    wl_list_init(&j->tarefas);
    j->id = ++s->proximo_id;

    j->map.notify = janela_map;
    wl_signal_add(&xdg->base->surface->events.map, &j->map);
    j->unmap.notify = janela_unmap;
    wl_signal_add(&xdg->base->surface->events.unmap, &j->unmap);
    j->commit.notify = janela_commit;
    wl_signal_add(&xdg->base->surface->events.commit, &j->commit);
    j->destruir.notify = janela_destruir;
    wl_signal_add(&xdg->events.destroy, &j->destruir);
    j->pedido_mover.notify = janela_pedido_mover;
    wl_signal_add(&xdg->events.request_move, &j->pedido_mover);
    j->pedido_redimensionar.notify = janela_pedido_redimensionar;
    wl_signal_add(&xdg->events.request_resize, &j->pedido_redimensionar);
    j->pedido_maximizar.notify = janela_pedido_maximizar;
    wl_signal_add(&xdg->events.request_maximize, &j->pedido_maximizar);
    j->pedido_ecra_inteiro.notify = janela_pedido_ecra_inteiro;
    wl_signal_add(&xdg->events.request_fullscreen, &j->pedido_ecra_inteiro);
    j->pedido_minimizar.notify = janela_pedido_minimizar;
    wl_signal_add(&xdg->events.request_minimize, &j->pedido_minimizar);
    j->titulo.notify = janela_titulo;
    wl_signal_add(&xdg->events.set_title, &j->titulo);
    j->app_id.notify = janela_app_id;
    wl_signal_add(&xdg->events.set_app_id, &j->app_id);
    j->sem_resposta.notify = janela_sem_resposta;
    wl_signal_add(&xdg->base->events.ping_timeout, &j->sem_resposta);

    /* a Aurora pode ter marcado esta superfície antes de ela ser uma janela */
    struct sup_shell *ss;
    wl_list_for_each(ss, &s->superficies_shell, link)
        if (ss->superficie == xdg->base->surface && !ss->janela) { ligar_shell(j, ss); break; }
}

static void popup_commit(struct wl_listener *l, void *data) {
    (void)data;
    struct popup *p = wl_container_of(l, p, commit);
    if (p->xdg_popup->base->initial_commit) wlr_xdg_surface_schedule_configure(p->xdg_popup->base);
}

static void popup_destruir(struct wl_listener *l, void *data) {
    (void)data;
    struct popup *p = wl_container_of(l, p, destruir);
    wl_list_remove(&p->commit.link);
    wl_list_remove(&p->destruir.link);
    free(p);
}

static void novo_popup(struct wl_listener *l, void *data) {
    (void)l;
    struct wlr_xdg_popup *xp = data;
    struct popup *p = calloc(1, sizeof(*p));
    p->xdg_popup = xp;
    struct wlr_xdg_surface *pai = wlr_xdg_surface_try_from_wlr_surface(xp->parent);
    if (!pai || !pai->data) { free(p); return; }
    struct wlr_scene_tree *arv_pai = pai->data;
    xp->base->data = wlr_scene_xdg_surface_create(arv_pai, xp->base);
    p->commit.notify = popup_commit;
    wl_signal_add(&xp->base->surface->events.commit, &p->commit);
    p->destruir.notify = popup_destruir;
    wl_signal_add(&xp->events.destroy, &p->destruir);
}

/* ---- janelas X11 (pelo Xwayland) --------------------------------------------------------------- */
static void x_associar(struct wl_listener *l, void *data) {
    (void)data;
    struct janela *j = wl_container_of(l, j, x_associar);
    struct wlr_xwayland_surface *xs = j->xs;
    /* a superfície existe agora: menus por cima de tudo; janelas normais com a nossa moldura,
       a menos que a app diga que se desenha sozinha (como o Chrome com o título próprio) */
    j->menu = xs->override_redirect;
    if (j->menu) wlr_scene_node_reparent(&j->arvore->node, j->s->camada_menus);
    j->decorada = !j->menu && xs->decorations == WLR_XWAYLAND_SURFACE_DECORATIONS_ALL;
    j->conteudo = wlr_scene_subsurface_tree_create(j->arvore, xs->surface);
    j->map.notify = janela_map;
    wl_signal_add(&xs->surface->events.map, &j->map);
    j->unmap.notify = janela_unmap;
    wl_signal_add(&xs->surface->events.unmap, &j->unmap);
    j->commit.notify = janela_commit;
    wl_signal_add(&xs->surface->events.commit, &j->commit);
    j->x_ligada = true;
}

static void x_dissociar(struct wl_listener *l, void *data) {
    (void)data;
    struct janela *j = wl_container_of(l, j, x_dissociar);
    if (!j->x_ligada) return;
    if (j->mapeada) janela_unmap(&j->unmap, NULL);
    wl_list_remove(&j->map.link);
    wl_list_remove(&j->unmap.link);
    wl_list_remove(&j->commit.link);
    if (j->conteudo) { wlr_scene_node_destroy(&j->conteudo->node); j->conteudo = NULL; }
    j->x_ligada = false;
}

static void x_configurar(struct wl_listener *l, void *data) {
    struct janela *j = wl_container_of(l, j, x_configurar);
    struct wlr_xwayland_surface_configure_event *ev = data;
    if (j->menu || !j->mapeada) {
        /* antes de aparecer (e nos menus): a app escolhe onde e com que tamanho */
        wlr_xwayland_surface_configure(j->xs, ev->x, ev->y, ev->width, ev->height);
        if (j->menu && j->mapeada) colocar(j, ev->x, ev->y);
        return;
    }
    /* depois de aparecer: deixamos mudar o tamanho, a posição é nossa */
    if (estado_especial(j)) {
        struct wlr_box g = geometria(j);
        wlr_xwayland_surface_configure(j->xs, j->x, j->y, g.width, g.height);
        return;
    }
    wlr_xwayland_surface_configure(j->xs, j->x, j->y, ev->width, ev->height);
}

static void x_ativar(struct wl_listener *l, void *data) {
    (void)data;
    struct janela *j = wl_container_of(l, j, x_ativar);
    if (j->mapeada && !j->menu) focar(j);
}

static void x_geometria(struct wl_listener *l, void *data) {
    (void)data;
    struct janela *j = wl_container_of(l, j, x_geometria);
    /* os menus mexem-se sozinhos (ex.: submenus) */
    if (j->menu && j->mapeada) colocar(j, j->xs->x, j->xs->y);
}

static void x_destruir(struct wl_listener *l, void *data) {
    (void)data;
    struct janela *j = wl_container_of(l, j, destruir);
    x_dissociar(&j->x_dissociar, NULL);
    wl_list_remove(&j->destruir.link);
    wl_list_remove(&j->x_associar.link);
    wl_list_remove(&j->x_dissociar.link);
    wl_list_remove(&j->x_configurar.link);
    wl_list_remove(&j->x_ativar.link);
    wl_list_remove(&j->x_geometria.link);
    wl_list_remove(&j->pedido_mover.link);
    wl_list_remove(&j->pedido_redimensionar.link);
    wl_list_remove(&j->pedido_maximizar.link);
    wl_list_remove(&j->pedido_ecra_inteiro.link);
    wl_list_remove(&j->pedido_minimizar.link);
    wl_list_remove(&j->titulo.link);
    tarefas_fechar(j);
    if (j->s->sob_rato == j) j->s->sob_rato = NULL;
    if (j->s->ultimo_clique_janela == j) j->s->ultimo_clique_janela = NULL;
    if (j->s->agarrada == j) largar(j->s);
    wlr_scene_node_destroy(&j->arvore->node);
    free(j);
}

static void nova_janela_x(struct wl_listener *l, void *data) {
    struct servidor *s = wl_container_of(l, s, nova_janela_x);
    struct wlr_xwayland_surface *xs = data;
    struct janela *j = calloc(1, sizeof(*j));
    j->s = s;
    j->xs = xs;
    j->hover = j->premido = BOTAO_NENHUM;
    j->arvore = wlr_scene_tree_create(s->camada_janelas);
    j->arvore->node.data = j;
    wlr_scene_node_set_enabled(&j->arvore->node, false);
    wl_list_init(&j->link_todas);
    wl_list_init(&j->tarefas);
    wl_list_init(&j->app_id.link);
    j->id = ++s->proximo_id;

    j->destruir.notify = x_destruir;
    wl_signal_add(&xs->events.destroy, &j->destruir);
    j->x_associar.notify = x_associar;
    wl_signal_add(&xs->events.associate, &j->x_associar);
    j->x_dissociar.notify = x_dissociar;
    wl_signal_add(&xs->events.dissociate, &j->x_dissociar);
    j->x_configurar.notify = x_configurar;
    wl_signal_add(&xs->events.request_configure, &j->x_configurar);
    j->x_ativar.notify = x_ativar;
    wl_signal_add(&xs->events.request_activate, &j->x_ativar);
    j->x_geometria.notify = x_geometria;
    wl_signal_add(&xs->events.set_geometry, &j->x_geometria);
    j->pedido_mover.notify = janela_pedido_mover;
    wl_signal_add(&xs->events.request_move, &j->pedido_mover);
    j->pedido_redimensionar.notify = janela_pedido_redimensionar;
    wl_signal_add(&xs->events.request_resize, &j->pedido_redimensionar);
    j->pedido_maximizar.notify = janela_pedido_maximizar;
    wl_signal_add(&xs->events.request_maximize, &j->pedido_maximizar);
    j->pedido_ecra_inteiro.notify = janela_pedido_ecra_inteiro;
    wl_signal_add(&xs->events.request_fullscreen, &j->pedido_ecra_inteiro);
    j->pedido_minimizar.notify = janela_pedido_minimizar;
    wl_signal_add(&xs->events.request_minimize, &j->pedido_minimizar);
    j->titulo.notify = janela_titulo;
    wl_signal_add(&xs->events.set_title, &j->titulo);
}

static void xwayland_pronto(struct wl_listener *l, void *data) {
    (void)data;
    struct servidor *s = wl_container_of(l, s, xwayland_pronto);
    wlr_xwayland_set_seat(s->xwayland, s->seat);
    /* a seta por omissão dos programas X11: sem isto o Xwayland mostrava o "X" antigo do X11
       sobre as janelas que não escolhem cursor (ElegooSlicer, WinBox…) */
    if (wlr_xcursor_manager_load(s->cursores, 1)) {
        struct wlr_xcursor *xc = wlr_xcursor_manager_get_xcursor(s->cursores, "default", 1);
        if (!xc) xc = wlr_xcursor_manager_get_xcursor(s->cursores, "left_ptr", 1);
        if (xc && xc->image_count > 0) {
            struct wlr_xcursor_image *im = xc->images[0];
            wlr_xwayland_set_cursor(s->xwayland, im->buffer, im->width * 4, im->width, im->height,
                                    (int32_t)im->hotspot_x, (int32_t)im->hotspot_y);
        }
    }
    wlr_log(WLR_INFO, NOME ": Xwayland pronto em DISPLAY=%s", s->xwayland->display_name);
}

/* ---- carinae-shell-v1: o protocolo da Aurora ---------------------------------------------------- */

/* --- espaço reservado pelos painéis (a barra de cima e a Dock) --- */
static void caixa_util(struct servidor *s, struct wlr_box *m) {
    int cima = m->y, baixo = m->y + m->height;
    struct sup_shell *ss;
    wl_list_for_each(ss, &s->superficies_shell, link) {
        struct janela *j = ss->janela;
        if (!j || !j->mapeada || ss->reserva <= 0 || ss->borda == CARINAE_SHELL_SURFACE_V1_EDGE_NONE) continue;
        struct wlr_box g = geometria(j);
        /* só contam os painéis deste monitor (pelo centro do painel) */
        const int cx = j->x + g.width / 2, cy = j->y + g.height / 2;
        if (cx < m->x || cx >= m->x + m->width || cy < m->y || cy >= m->y + m->height) continue;
        if (ss->borda == CARINAE_SHELL_SURFACE_V1_EDGE_TOP) {
            const int b = j->y + ss->reserva;
            if (b > cima) cima = b;
        } else {
            const int t = j->y + g.height - ss->reserva;
            if (t < baixo) baixo = t;
        }
    }
    if (baixo - cima < 100) return;     /* reservas sem sentido: ignora */
    m->y = cima;
    m->height = baixo - cima;
}

/* um painel apareceu, mudou ou saiu: as janelas maximizadas e encaixadas voltam a caber */
static void reaplicar_reservas(struct servidor *s) {
    struct janela *j;
    wl_list_for_each(j, &s->janelas, link) {
        if (j->ecra_inteiro || j->minimizada) continue;
        const struct wlr_box antes = j->antes;
        if (j->maximizada) {
            maximizar(j, true);
        } else if (j->encaixe == ENCAIXE_ZONA) {
            struct wlr_box u;
            if (caixa_monitor(s, j->x + 20, j->y + 20, &u)) {
                caixa_util(s, &u);
                por_em_zona(j, j->zona, &u);
            }
        } else if (j->encaixe != ENCAIXE_NENHUM) {
            const enum encaixe lado = j->encaixe;
            j->encaixe = ENCAIXE_NENHUM;
            j->maximizada = true;       /* para o encaixar não guardar a posição de agora como "antes" */
            encaixar(j, lado);
        }
        j->antes = antes;
    }
}

/* --- mostrar a área de trabalho --- */
static void mostrar_mesa(struct servidor *s, bool sim) {
    if (s->mesa == sim || s->bloqueado) return;
    s->mesa = sim;
    wlr_scene_node_set_enabled(&s->camada_janelas->node, !sim);
    wlr_scene_node_set_enabled(&s->camada_cheio->node, !sim);
    if (sim) {
        if (!s->foco_papel) wlr_seat_keyboard_notify_clear_focus(s->seat);
    } else {
        struct janela *j = primeira_visivel(s);
        if (j) focar(j);
    }
}

/* --- áreas de trabalho --- */
#define MAX_AREAS 20

static void enviar_areas(struct servidor *s) {
    struct wl_resource *r;
    wl_resource_for_each(r, &s->shells) carinae_shell_v1_send_workspaces(r, s->area, s->num_areas);
}

/* mostra só as janelas da área n; dá o foco à de cima dessa área (se focar_primeira) */
static void mudar_area(struct servidor *s, uint32_t n, bool focar_primeira) {
    if (n >= s->num_areas) n = s->num_areas - 1;
    if (n == s->area) return;
    if (s->agarrada) largar(s);
    alternar_fim(s, false);
    s->area = n;
    struct janela *j;
    wl_list_for_each(j, &s->janelas, link) atualizar_visivel(j);
    if (focar_primeira) {
        struct janela *f = primeira_visivel(s);
        if (f) focar(f);
        else if (!s->foco_papel) wlr_seat_keyboard_notify_clear_focus(s->seat);
    }
    enviar_areas(s);
    tarefas_estados(s);
}

/* leva uma janela para outra área */
static void levar_para_area(struct janela *j, uint32_t n) {
    struct servidor *s = j->s;
    if (n >= s->num_areas || j->area == n || j->shell) return;
    const bool tinha_foco = s->seat->keyboard_state.focused_surface == j_superficie(j);
    j->area = n;
    j->area_definida = true;
    atualizar_visivel(j);
    tarefas_area(j);
    if (tinha_foco && n != s->area) {
        struct janela *f = primeira_visivel(s);
        if (f) focar(f);
        else wlr_seat_keyboard_notify_clear_focus(s->seat);
    }
    tarefas_estados(s);
}

static void definir_num_areas(struct servidor *s, uint32_t n) {
    if (n < 1) n = 1;
    if (n > MAX_AREAS) n = MAX_AREAS;
    if (n == s->num_areas) return;
    s->num_areas = n;
    /* as janelas das áreas que saem vão para a última que fica (sem mexer no foco dentro do ciclo:
       focar muda a ordem da lista) */
    struct janela *j;
    wl_list_for_each(j, &s->janelas, link) {
        if (j->area < n) continue;
        j->area = n - 1;
        atualizar_visivel(j);
        tarefas_area(j);
    }
    if (s->area >= n) mudar_area(s, n - 1, true);
    else enviar_areas(s);
    tarefas_estados(s);
}

static void apagar_area(struct servidor *s, uint32_t k) {
    if (s->num_areas <= 1 || k >= s->num_areas) return;
    const uint32_t destino = k > 0 ? k - 1 : 0;
    struct janela *j;
    wl_list_for_each(j, &s->janelas, link) {
        uint32_t a = j->area;
        if (a == k) a = destino;
        else if (a > k) a = a - 1;
        if (a != j->area) { j->area = a; tarefas_area(j); }
    }
    uint32_t atual = s->area == k ? destino : (s->area > k ? s->area - 1 : s->area);
    s->num_areas--;
    if (atual >= s->num_areas) atual = s->num_areas - 1;
    if (s->agarrada) largar(s);
    alternar_fim(s, false);
    s->area = atual;
    wl_list_for_each(j, &s->janelas, link) atualizar_visivel(j);
    struct janela *f = primeira_visivel(s);
    if (f) focar(f);
    else if (!s->foco_papel) wlr_seat_keyboard_notify_clear_focus(s->seat);
    enviar_areas(s);
    tarefas_estados(s);
}

/* --- a lista de tarefas (para a Dock) --- */
static const char *j_app_id(struct janela *j) {
    if (j->xs) return j->xs->class ? j->xs->class : "";
    return j->xdg->app_id ? j->xdg->app_id : "";
}

static uint32_t j_pid(struct janela *j) {
    if (j->xs) return (uint32_t)j->xs->pid;
    pid_t pid = 0;
    uid_t uid;
    gid_t gid;
    wl_client_get_credentials(wl_resource_get_client(j->xdg->resource), &pid, &uid, &gid);
    return (uint32_t)pid;
}

static uint32_t estado_tarefa(struct janela *j) {
    uint32_t e = 0;
    if (janela_ativa(j) && !j->s->mesa && j->area == j->s->area) e |= CARINAE_TASK_V1_STATE_ACTIVE;
    if (j->minimizada) e |= CARINAE_TASK_V1_STATE_MINIMIZED;
    if (j->maximizada) e |= CARINAE_TASK_V1_STATE_MAXIMIZED;
    if (j->ecra_inteiro) e |= CARINAE_TASK_V1_STATE_FULLSCREEN;
    return e;
}

static struct janela *janela_da_tarefa(struct wl_resource *r) { return wl_resource_get_user_data(r); }

static void tarefa_req_destruir(struct wl_client *c, struct wl_resource *r) { (void)c; wl_resource_destroy(r); }

static void tarefa_req_ativar(struct wl_client *c, struct wl_resource *r) {
    (void)c;
    struct janela *j = janela_da_tarefa(r);
    if (j) focar(j);
}

static void tarefa_req_minimizar(struct wl_client *c, struct wl_resource *r, uint32_t sim) {
    (void)c;
    struct janela *j = janela_da_tarefa(r);
    if (!j) return;
    if (sim) minimizar(j);
    else focar(j);
}

static void tarefa_req_maximizar(struct wl_client *c, struct wl_resource *r, uint32_t sim) {
    (void)c;
    struct janela *j = janela_da_tarefa(r);
    if (j) maximizar(j, sim != 0);
}

static void tarefa_req_fechar(struct wl_client *c, struct wl_resource *r) {
    (void)c;
    struct janela *j = janela_da_tarefa(r);
    if (j) j_fechar(j);
}

/* --- fotografias das janelas (miniaturas da Dock e do Alt+Tab) --- */
struct captura {
    struct servidor *s;
    uint32_t id;                        /* a janela (pelo id da tarefa: a janela pode fechar entretanto) */
};

static struct wlr_texture *textura_de(struct servidor *s, uint32_t id) {
    struct janela *j = janela_por_id(s, id);
    struct wlr_surface *sup = j ? j_superficie(j) : NULL;
    return sup ? wlr_surface_get_texture(sup) : NULL;
}

static void captura_req_destruir(struct wl_client *c, struct wl_resource *r) { (void)c; wl_resource_destroy(r); }

static void captura_req_copiar(struct wl_client *c, struct wl_resource *r, struct wl_resource *buf_r) {
    (void)c;
    struct captura *cap = wl_resource_get_user_data(r);
    struct wlr_texture *tex = cap->s ? textura_de(cap->s, cap->id) : NULL;
    struct wlr_buffer *buf = wlr_buffer_try_from_resource(buf_r);
    bool ok = false;
    if (tex && buf && buf->width >= (int)tex->width && buf->height >= (int)tex->height) {
        void *dados = NULL;
        uint32_t formato = 0;
        size_t passo = 0;
        if (wlr_buffer_begin_data_ptr_access(buf, WLR_BUFFER_DATA_PTR_ACCESS_WRITE, &dados, &formato, &passo)) {
            if (formato == DRM_FORMAT_ARGB8888) {
                struct wlr_texture_read_pixels_options op = {
                    .data = dados,
                    .format = DRM_FORMAT_ARGB8888,
                    .stride = (uint32_t)passo,
                    .dst_x = 0,
                    .dst_y = 0,
                    .src_box = { 0, 0, (int)tex->width, (int)tex->height },
                };
                ok = wlr_texture_read_pixels(tex, &op);
            }
            wlr_buffer_end_data_ptr_access(buf);
        }
    }
    if (buf) wlr_buffer_unlock(buf);
    if (ok) carinae_capture_v1_send_ready(r);
    else carinae_capture_v1_send_failed(r);
}

static const struct carinae_capture_v1_interface captura_impl = {
    .destroy = captura_req_destruir,
    .copy = captura_req_copiar,
};

static void captura_recurso_destruido(struct wl_resource *r) { free(wl_resource_get_user_data(r)); }

static void tarefa_req_capturar(struct wl_client *c, struct wl_resource *r, uint32_t id) {
    struct janela *j = janela_da_tarefa(r);
    struct captura *cap = calloc(1, sizeof(*cap));
    if (!cap) { wl_client_post_no_memory(c); return; }
    struct wl_resource *cr = wl_resource_create(c, &carinae_capture_v1_interface, wl_resource_get_version(r), id);
    if (!cr) { free(cap); wl_client_post_no_memory(c); return; }
    wl_resource_set_implementation(cr, &captura_impl, cap, captura_recurso_destruido);
    if (!j) { cap->s = NULL; carinae_capture_v1_send_failed(cr); return; }
    cap->s = j->s;
    cap->id = j->id;
    struct wlr_texture *tex = textura_de(j->s, j->id);
    if (!tex) carinae_capture_v1_send_failed(cr);
    else carinae_capture_v1_send_size(cr, tex->width, tex->height);
}

static void tarefa_req_area(struct wl_client *c, struct wl_resource *r, uint32_t n) {
    (void)c;
    struct janela *j = janela_da_tarefa(r);
    if (j) levar_para_area(j, n);
}

static const struct carinae_task_v1_interface tarefa_impl = {
    .destroy = tarefa_req_destruir,
    .activate = tarefa_req_ativar,
    .set_minimized = tarefa_req_minimizar,
    .set_maximized = tarefa_req_maximizar,
    .close = tarefa_req_fechar,
    .set_workspace = tarefa_req_area,
    .capture = tarefa_req_capturar,
};

static void tarefa_recurso_destruido(struct wl_resource *r) {
    wl_list_remove(wl_resource_get_link(r));
}

static void tarefa_criar(struct janela *j, struct wl_resource *gestor) {
    struct wl_client *c = wl_resource_get_client(gestor);
    struct wl_resource *r = wl_resource_create(c, &carinae_task_v1_interface, wl_resource_get_version(gestor), 0);
    if (!r) { wl_client_post_no_memory(c); return; }
    wl_resource_set_implementation(r, &tarefa_impl, j, tarefa_recurso_destruido);
    wl_list_insert(&j->tarefas, wl_resource_get_link(r));
    carinae_task_manager_v1_send_task(gestor, r);
    carinae_task_v1_send_id(r, j->id);
    carinae_task_v1_send_title(r, j_titulo(j));
    carinae_task_v1_send_app_id(r, j_app_id(j));
    carinae_task_v1_send_pid(r, j_pid(j));
    carinae_task_v1_send_state(r, estado_tarefa(j));
    carinae_task_v1_send_workspace(r, j->area);
    carinae_task_v1_send_done(r);
}

static void tarefas_area(struct janela *j) {
    if (!j->na_tarefas) return;
    struct wl_resource *r;
    wl_resource_for_each(r, &j->tarefas) {
        carinae_task_v1_send_workspace(r, j->area);
        carinae_task_v1_send_done(r);
    }
}

static void tarefas_abrir(struct janela *j) {
    if (j->na_tarefas || j->shell || j->menu) return;
    j->na_tarefas = true;
    j->estado_enviado = estado_tarefa(j);
    struct wl_resource *g;
    wl_resource_for_each(g, &j->s->gestores_tarefas) tarefa_criar(j, g);
}

static void tarefas_fechar(struct janela *j) {
    if (!j->na_tarefas) return;
    j->na_tarefas = false;
    struct wl_resource *r, *tmp;
    wl_resource_for_each_safe(r, tmp, &j->tarefas) {
        carinae_task_v1_send_closed(r);
        wl_resource_set_user_data(r, NULL);
        wl_list_remove(wl_resource_get_link(r));
        wl_list_init(wl_resource_get_link(r));
    }
}

static void tarefas_texto(struct janela *j) {
    if (!j->na_tarefas) return;
    struct wl_resource *r;
    wl_resource_for_each(r, &j->tarefas) {
        carinae_task_v1_send_title(r, j_titulo(j));
        carinae_task_v1_send_app_id(r, j_app_id(j));
        carinae_task_v1_send_done(r);
    }
}

static void tarefas_estados(struct servidor *s) {
    struct janela *j;
    wl_list_for_each(j, &s->janelas, link) {
        if (!j->na_tarefas) continue;
        const uint32_t e = estado_tarefa(j);
        if (e == j->estado_enviado) continue;
        j->estado_enviado = e;
        struct wl_resource *r;
        wl_resource_for_each(r, &j->tarefas) {
            carinae_task_v1_send_state(r, e);
            carinae_task_v1_send_done(r);
        }
    }
}

static void gestor_req_destruir(struct wl_client *c, struct wl_resource *r) { (void)c; wl_resource_destroy(r); }
static const struct carinae_task_manager_v1_interface gestor_impl = { .destroy = gestor_req_destruir };
static void gestor_recurso_destruido(struct wl_resource *r) { wl_list_remove(wl_resource_get_link(r)); }

/* --- as peças da Aurora --- */
static struct wlr_scene_tree *camada_do_papel(struct servidor *s, uint32_t papel) {
    switch (papel) {
    case CARINAE_SHELL_SURFACE_V1_ROLE_BACKGROUND: return s->camada_fundo;
    case CARINAE_SHELL_SURFACE_V1_ROLE_PANEL: return s->camada_paineis;
    case CARINAE_SHELL_SURFACE_V1_ROLE_NOTIFICATION: return s->camada_avisos;
    case PAPEL_BLOQUEIO: return s->camada_bloqueio;
    default: return s->camada_sobre;
    }
}

static void aplicar_papel(struct janela *j) {
    struct sup_shell *ss = j->shell;
    if (!ss) return;
    struct wlr_scene_tree *c = camada_do_papel(j->s, ss->papel);
    if (j->arvore->node.parent != c) wlr_scene_node_reparent(&j->arvore->node, c);
    j->decorada = false;
    j->maximizada = j->ecra_inteiro = j->minimizada = false;
    j->encaixe = ENCAIXE_NENHUM;
    if (j->moldura) wlr_scene_node_set_enabled(&j->moldura->node, false);
    if (ss->tem_posicao) colocar(j, ss->x, ss->y);
    if (j->mapeada) {
        wlr_scene_node_set_enabled(&j->arvore->node, true);
        if (ss->reserva > 0) reaplicar_reservas(j->s);
    }
}

static void ligar_shell(struct janela *j, struct sup_shell *ss) {
    j->shell = ss;
    ss->janela = j;
    /* já estava à vista como janela normal: sai da lista e das tarefas */
    tarefas_fechar(j);
    if (j->na_lista) {
        wl_list_remove(&j->link);
        j->na_lista = false;
        struct janela *outra = primeira_visivel(j->s);
        if (outra) focar(outra);
    }
    aplicar_papel(j);
}

static struct sup_shell *sup_do_recurso(struct wl_resource *r) { return wl_resource_get_user_data(r); }

static void ss_req_destruir(struct wl_client *c, struct wl_resource *r) { (void)c; wl_resource_destroy(r); }

static void ss_req_papel(struct wl_client *c, struct wl_resource *r, uint32_t papel) {
    (void)c;
    struct sup_shell *ss = sup_do_recurso(r);
    if (!ss || ss->papel == PAPEL_BLOQUEIO) return;
    /* só os papéis do protocolo (o do bloqueio não se pede por aqui) */
    if (papel > CARINAE_SHELL_SURFACE_V1_ROLE_NOTIFICATION) papel = CARINAE_SHELL_SURFACE_V1_ROLE_OVERLAY;
    ss->papel = papel;
    if (ss->janela) aplicar_papel(ss->janela);
}

static void ss_req_posicao(struct wl_client *c, struct wl_resource *r, int32_t x, int32_t y) {
    (void)c;
    struct sup_shell *ss = sup_do_recurso(r);
    if (!ss) return;
    const bool mudou = !ss->tem_posicao || ss->x != x || ss->y != y;
    ss->x = x;
    ss->y = y;
    ss->tem_posicao = true;
    if (ss->janela && mudou) {
        colocar(ss->janela, x, y);
        if (ss->reserva > 0 && ss->janela->mapeada) reaplicar_reservas(ss->s);
    }
}

static void ss_req_teclado(struct wl_client *c, struct wl_resource *r, uint32_t modo) {
    (void)c;
    struct sup_shell *ss = sup_do_recurso(r);
    if (ss) ss->teclado = modo;
}

static void ss_req_reserva(struct wl_client *c, struct wl_resource *r, uint32_t borda, int32_t tamanho) {
    (void)c;
    struct sup_shell *ss = sup_do_recurso(r);
    if (!ss) return;
    const int nova = (borda == CARINAE_SHELL_SURFACE_V1_EDGE_NONE || tamanho < 0) ? 0 : tamanho;
    if (ss->borda == borda && ss->reserva == nova) return;
    ss->borda = borda;
    ss->reserva = nova;
    if (ss->janela && ss->janela->mapeada) reaplicar_reservas(ss->s);
}

static void ss_req_focar(struct wl_client *c, struct wl_resource *r) {
    (void)c;
    struct sup_shell *ss = sup_do_recurso(r);
    if (!ss) return;
    if (ss->janela && ss->janela->mapeada) focar_papel(ss->janela);
    else ss->focar_ao_mapear = true;
}

static const struct carinae_shell_surface_v1_interface ss_impl = {
    .destroy = ss_req_destruir,
    .set_role = ss_req_papel,
    .set_position = ss_req_posicao,
    .set_keyboard = ss_req_teclado,
    .set_exclusive_zone = ss_req_reserva,
    .focus = ss_req_focar,
};

static void ss_largar_janela(struct sup_shell *ss) {
    struct janela *j = ss->janela;
    if (!j) return;
    ss->janela = NULL;
    j->shell = NULL;
    if (j->s->foco_papel == j) largar_foco_papel(j->s);
    /* a superfície continua viva mas deixou de ser peça da Aurora: fica escondida até desaparecer */
    wlr_scene_node_set_enabled(&j->arvore->node, false);
    if (ss->reserva > 0) reaplicar_reservas(j->s);
}

static void ss_sup_destruida(struct wl_listener *l, void *data) {
    (void)data;
    struct sup_shell *ss = wl_container_of(l, ss, sup_destruir);
    ss_largar_janela(ss);
    ss->superficie = NULL;
    wl_list_remove(&ss->sup_destruir.link);
    wl_list_init(&ss->sup_destruir.link);
}

static void ss_recurso_destruido(struct wl_resource *r) {
    struct sup_shell *ss = sup_do_recurso(r);
    if (!ss) return;
    ss_largar_janela(ss);
    wl_list_remove(&ss->sup_destruir.link);
    wl_list_remove(&ss->link);
    free(ss);
}

static void shell_req_destruir(struct wl_client *c, struct wl_resource *r) { (void)c; wl_resource_destroy(r); }

static void shell_req_superficie(struct wl_client *c, struct wl_resource *r, uint32_t id, struct wl_resource *sup_r) {
    struct servidor *s = wl_resource_get_user_data(r);
    struct wlr_surface *sup = wlr_surface_from_resource(sup_r);
    struct sup_shell *ss = calloc(1, sizeof(*ss));
    if (!ss) { wl_client_post_no_memory(c); return; }
    ss->recurso = wl_resource_create(c, &carinae_shell_surface_v1_interface, wl_resource_get_version(r), id);
    if (!ss->recurso) { free(ss); wl_client_post_no_memory(c); return; }
    ss->s = s;
    ss->superficie = sup;
    ss->papel = CARINAE_SHELL_SURFACE_V1_ROLE_OVERLAY;
    ss->teclado = CARINAE_SHELL_SURFACE_V1_KEYBOARD_ON_DEMAND;
    ss->borda = CARINAE_SHELL_SURFACE_V1_EDGE_NONE;
    wl_resource_set_implementation(ss->recurso, &ss_impl, ss, ss_recurso_destruido);
    ss->sup_destruir.notify = ss_sup_destruida;
    wl_signal_add(&sup->events.destroy, &ss->sup_destruir);
    wl_list_insert(&s->superficies_shell, &ss->link);
    struct janela *j;
    wl_list_for_each(j, &s->todas, link_todas)
        if (j->xdg && j->xdg->base->surface == sup && !j->shell) { ligar_shell(j, ss); break; }
}

static void shell_req_tarefas(struct wl_client *c, struct wl_resource *r, uint32_t id) {
    struct servidor *s = wl_resource_get_user_data(r);
    struct wl_resource *g = wl_resource_create(c, &carinae_task_manager_v1_interface, wl_resource_get_version(r), id);
    if (!g) { wl_client_post_no_memory(c); return; }
    wl_resource_set_implementation(g, &gestor_impl, s, gestor_recurso_destruido);
    wl_list_insert(&s->gestores_tarefas, wl_resource_get_link(g));
    /* as janelas que já existem (a Aurora ordena-as pelo id) */
    struct janela *j;
    wl_list_for_each_reverse(j, &s->janelas, link) if (j->na_tarefas) tarefa_criar(j, g);
}

static void shell_req_mesa(struct wl_client *c, struct wl_resource *r) {
    (void)c;
    struct servidor *s = wl_resource_get_user_data(r);
    mostrar_mesa(s, !s->mesa);
}

static void shell_req_area(struct wl_client *c, struct wl_resource *r, uint32_t n) {
    (void)c;
    mudar_area(wl_resource_get_user_data(r), n, true);
}

static void shell_req_num_areas(struct wl_client *c, struct wl_resource *r, uint32_t n) {
    (void)c;
    definir_num_areas(wl_resource_get_user_data(r), n);
}

static void shell_req_apagar_area(struct wl_client *c, struct wl_resource *r, uint32_t n) {
    (void)c;
    apagar_area(wl_resource_get_user_data(r), n);
}

static void shell_req_seguir_rato(struct wl_client *c, struct wl_resource *r, uint32_t sim) {
    (void)c;
    struct servidor *s = wl_resource_get_user_data(r);
    s->seguir_rato = sim != 0;
    if (s->seguir_rato) {
        struct wl_resource *x;
        wl_resource_for_each(x, &s->shells) carinae_shell_v1_send_pointer(x, (int)s->cursor->x, (int)s->cursor->y);
    }
}

static void shell_req_gama(struct wl_client *c, struct wl_resource *r, uint32_t vermelho, uint32_t verde, uint32_t azul, uint32_t brilho) {
    (void)c;
    struct servidor *s = wl_resource_get_user_data(r);
    const uint32_t v[4] = { vermelho, verde, azul, brilho };
    for (int i = 0; i < 4; ++i) s->gama[i] = v[i] < 100 ? 100 : (v[i] > 1000 ? 1000 : v[i]);
    struct monitor *m;
    wl_list_for_each(m, &s->monitores, link) aplicar_gama(s, m->wlr_output);
}

/* ---- os comandos dos nossos programas: gravidade-wl --enviar … ---------------------------------- */
/* Ctrl+V na janela que tem o teclado (o "escrever" dos Emojis, que no X11 era o xdotool) */
static void colar(struct servidor *s) {
    struct wlr_keyboard *kb = wlr_seat_get_keyboard(s->seat);
    if (!kb || !kb->keymap || !s->seat->keyboard_state.focused_surface) return;
    const xkb_mod_index_t ctrl = xkb_keymap_mod_get_index(kb->keymap, XKB_MOD_NAME_CTRL);
    if (ctrl == XKB_MOD_INVALID) return;
    const struct wlr_keyboard_modifiers antes = kb->modifiers;
    struct wlr_keyboard_modifiers com_ctrl = { .depressed = 1u << ctrl, .latched = 0,
                                               .locked = antes.locked, .group = antes.group };
    const uint32_t t = (uint32_t)agora_ms();
    wlr_seat_keyboard_notify_modifiers(s->seat, &com_ctrl);
    wlr_seat_keyboard_notify_key(s->seat, t, 47 /* KEY_V */, WL_KEYBOARD_KEY_STATE_PRESSED);
    wlr_seat_keyboard_notify_key(s->seat, t + 1, 47, WL_KEYBOARD_KEY_STATE_RELEASED);
    wlr_seat_keyboard_notify_modifiers(s->seat, &antes);
}

/* "tecla ctrl+shift+t", "tecla ccedilla", "tecla Return": carrega e larga essa tecla na janela que tem o
   teclado, com os modificadores pedidos (o teclado virtual usa isto; no X11 é o xdotool). A tecla procura-se
   no mapa do teclado em uso, com o nível (Shift, AltGr) que a dá. */
static bool tecla_sintetica(struct servidor *s, const char *combo) {
    struct wlr_keyboard *kb = wlr_seat_get_keyboard(s->seat);
    if (!kb || !kb->keymap || !s->seat->keyboard_state.focused_surface) return false;
    struct xkb_keymap *mapa = kb->keymap;
    char copia[128];
    snprintf(copia, sizeof copia, "%s", combo);
    uint32_t mods = 0;
    char *nome = copia, *mais;
    /* "+" sozinho (ou no fim) é a própria tecla "plus" */
    while ((mais = strchr(nome, '+')) && mais[1]) {
        *mais = 0;
        const char *m = nome;
        const char *xkbnome = !strcasecmp(m, "ctrl") ? XKB_MOD_NAME_CTRL : !strcasecmp(m, "shift") ? XKB_MOD_NAME_SHIFT
                            : !strcasecmp(m, "alt") ? XKB_MOD_NAME_ALT : !strcasecmp(m, "super") ? XKB_MOD_NAME_LOGO
                            : !strcasecmp(m, "altgr") ? "Mod5" : NULL;
        if (xkbnome) {
            const xkb_mod_index_t i = xkb_keymap_mod_get_index(mapa, xkbnome);
            if (i != XKB_MOD_INVALID) mods |= 1u << i;
        }
        nome = mais + 1;
    }
    xkb_keysym_t alvo = xkb_keysym_from_name(nome, XKB_KEYSYM_NO_FLAGS);
    if (alvo == XKB_KEY_NoSymbol) alvo = xkb_keysym_from_name(nome, XKB_KEYSYM_CASE_INSENSITIVE);
    if (alvo == XKB_KEY_NoSymbol) return false;
    const xkb_layout_index_t grupo = kb->modifiers.group;
    /* primeiro as teclas que a dão sem modificadores, depois com Shift, depois com AltGr… */
    for (xkb_level_index_t nivel = 0; nivel < 8; nivel++) {
        for (xkb_keycode_t kc = xkb_keymap_min_keycode(mapa); kc <= xkb_keymap_max_keycode(mapa); kc++) {
            if (nivel >= xkb_keymap_num_levels_for_key(mapa, kc, grupo)) continue;
            const xkb_keysym_t *syms;
            const int ns = xkb_keymap_key_get_syms_by_level(mapa, kc, grupo, nivel, &syms);
            if (ns != 1 || syms[0] != alvo) continue;
            xkb_mod_mask_t mascara = 0;
            if (nivel > 0) xkb_keymap_key_get_mods_for_level(mapa, kc, grupo, nivel, &mascara, 1);
            const struct wlr_keyboard_modifiers antes = kb->modifiers;
            struct wlr_keyboard_modifiers com = { .depressed = mods | mascara, .latched = 0,
                                                  .locked = antes.locked, .group = antes.group };
            const uint32_t t = (uint32_t)agora_ms();
            wlr_seat_keyboard_notify_modifiers(s->seat, &com);
            wlr_seat_keyboard_notify_key(s->seat, t, kc - 8, WL_KEYBOARD_KEY_STATE_PRESSED);
            wlr_seat_keyboard_notify_key(s->seat, t + 1, kc - 8, WL_KEYBOARD_KEY_STATE_RELEASED);
            wlr_seat_keyboard_notify_modifiers(s->seat, &antes);
            return true;
        }
    }
    return false;
}

static void executar_comando(struct servidor *s, char *linha, char *resposta, size_t n) {
    char *palavras[8] = {0};
    int k = 0;
    for (char *p = strtok(linha, " \t\r\n"); p && k < 8; p = strtok(NULL, " \t\r\n")) palavras[k++] = p;
    snprintf(resposta, n, "ok\n");
    if (!k) { snprintf(resposta, n, "erro: comando vazio\n"); return; }
    if (s->bloqueado) { snprintf(resposta, n, "erro: o ecrã está bloqueado\n"); return; }
    struct janela *ativa = primeira_visivel(s);
    if (!strcmp(palavras[0], "colar")) colar(s);
    else if (!strcmp(palavras[0], "tecla") && k >= 2) {
        if (!tecla_sintetica(s, palavras[1])) snprintf(resposta, n, "erro: não encontrei a tecla \"%s\"\n", palavras[1]);
    }
    else if (!strcmp(palavras[0], "encaixar-esq")) { if (ativa) encaixar(ativa, ENCAIXE_ESQ); }
    else if (!strcmp(palavras[0], "encaixar-dir")) { if (ativa) encaixar(ativa, ENCAIXE_DIR); }
    else if (!strcmp(palavras[0], "maximizar")) { if (ativa) maximizar(ativa, !ativa->maximizada); }
    else if (!strcmp(palavras[0], "gama") && k == 5) {
        for (int i = 0; i < 4; ++i) {
            const double v = atof(palavras[i + 1]);
            const int m = (int)(v * 1000.0 + 0.5);
            s->gama[i] = m < 100 ? 100 : (m > 1000 ? 1000 : (uint32_t)m);
        }
        struct monitor *m;
        wl_list_for_each(m, &s->monitores, link) aplicar_gama(s, m->wlr_output);
    } else snprintf(resposta, n, "erro: não conheço \"%s\" (colar, encaixar-esq, encaixar-dir, maximizar, gama V A Z BRILHO)\n", palavras[0]);
}

static int comando_chegou(int fd, uint32_t mascara, void *dados) {
    (void)mascara;
    struct servidor *s = dados;
    const int c = accept4(fd, NULL, NULL, SOCK_CLOEXEC);
    if (c < 0) return 0;
    struct ucred quem;
    socklen_t tam = sizeof quem;
    if (getsockopt(c, SOL_SOCKET, SO_PEERCRED, &quem, &tam) < 0 || quem.uid != getuid()) { close(c); return 0; }
    const struct timeval espera = { .tv_sec = 0, .tv_usec = 300000 };
    setsockopt(c, SOL_SOCKET, SO_RCVTIMEO, &espera, sizeof espera);
    char linha[512];
    const ssize_t n = read(c, linha, sizeof linha - 1);
    if (n > 0) {
        linha[n] = 0;
        char resposta[256];
        executar_comando(s, linha, resposta, sizeof resposta);
        if (write(c, resposta, strlen(resposta)) < 0) { /* quem pediu já foi embora */ }
    }
    close(c);
    return 0;
}

static void abrir_comandos(struct servidor *s, const char *wayland_display) {
    const char *run = getenv("XDG_RUNTIME_DIR");
    if (!run) return;
    snprintf(s->socket_comandos, sizeof s->socket_comandos, "%s/gravidade-wl-%s.sock", run, wayland_display);
    const int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_NONBLOCK | SOCK_CLOEXEC, 0);
    if (fd < 0) return;
    struct sockaddr_un end = { .sun_family = AF_UNIX };
    snprintf(end.sun_path, sizeof end.sun_path, "%s", s->socket_comandos);
    unlink(s->socket_comandos);
    if (bind(fd, (struct sockaddr *)&end, sizeof end) < 0 || listen(fd, 8) < 0) {
        wlr_log(WLR_ERROR, NOME ": sem o socket dos comandos (%s)", s->socket_comandos);
        close(fd);
        s->socket_comandos[0] = 0;
        return;
    }
    chmod(s->socket_comandos, 0600);
    wl_event_loop_add_fd(wl_display_get_event_loop(s->display), fd, WL_EVENT_READABLE, comando_chegou, s);
}

/* gravidade-wl --enviar …: manda o comando à Gravidade-wl desta sessão (WAYLAND_DISPLAY) */
static int enviar(int argc, char **argv) {
    const char *run = getenv("XDG_RUNTIME_DIR"), *wd = getenv("WAYLAND_DISPLAY");
    if (!run || !wd) { fprintf(stderr, NOME ": fora da sessão Wayland (sem WAYLAND_DISPLAY)\n"); return 1; }
    char linha[512] = "";
    for (int i = 2; i < argc; i++)
        snprintf(linha + strlen(linha), sizeof linha - strlen(linha), "%s%s", i > 2 ? " " : "", argv[i]);
    strncat(linha, "\n", sizeof linha - strlen(linha) - 1);
    struct sockaddr_un end = { .sun_family = AF_UNIX };
    snprintf(end.sun_path, sizeof end.sun_path, "%s/gravidade-wl-%s.sock", run, wd);
    const int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    if (fd < 0 || connect(fd, (struct sockaddr *)&end, sizeof end) < 0) {
        fprintf(stderr, NOME ": a Gravidade-wl desta sessão não está a responder (%s)\n", end.sun_path);
        return 1;
    }
    if (write(fd, linha, strlen(linha)) < 0) return 1;
    char resposta[256];
    const ssize_t n = read(fd, resposta, sizeof resposta - 1);
    close(fd);
    if (n <= 0) return 1;
    resposta[n] = 0;
    fputs(resposta, strncmp(resposta, "ok", 2) ? stderr : stdout);
    return strncmp(resposta, "ok", 2) ? 1 : 0;
}

static const struct carinae_shell_v1_interface shell_impl = {
    .destroy = shell_req_destruir,
    .get_shell_surface = shell_req_superficie,
    .get_task_manager = shell_req_tarefas,
    .toggle_desktop = shell_req_mesa,
    .set_workspace = shell_req_area,
    .set_workspace_count = shell_req_num_areas,
    .remove_workspace = shell_req_apagar_area,
    .set_pointer_tracking = shell_req_seguir_rato,
    .set_gamma = shell_req_gama,
};

static void shell_recurso_destruido(struct wl_resource *r) { wl_list_remove(wl_resource_get_link(r)); }

static void shell_ligar(struct wl_client *c, void *dados, uint32_t versao, uint32_t id) {
    struct servidor *s = dados;
    struct wl_resource *r = wl_resource_create(c, &carinae_shell_v1_interface, versao, id);
    if (!r) { wl_client_post_no_memory(c); return; }
    wl_resource_set_implementation(r, &shell_impl, dados, shell_recurso_destruido);
    wl_list_insert(&s->shells, wl_resource_get_link(r));
    carinae_shell_v1_send_workspaces(r, s->area, s->num_areas);
}

/* --- o bloqueio do ecrã (carinae-lock-v1) --- */
static void tapar_tudo(struct servidor *s, bool tapar) {
    wlr_scene_node_set_enabled(&s->camada_fundo->node, !tapar);
    wlr_scene_node_set_enabled(&s->camada_janelas->node, !tapar && !s->mesa);
    wlr_scene_node_set_enabled(&s->camada_paineis->node, !tapar);
    wlr_scene_node_set_enabled(&s->camada_cheio->node, !tapar && !s->mesa);
    wlr_scene_node_set_enabled(&s->camada_sobre->node, !tapar);
    wlr_scene_node_set_enabled(&s->camada_avisos->node, !tapar);
    wlr_scene_node_set_enabled(&s->camada_menus->node, !tapar);
    wlr_scene_node_set_enabled(&s->camada_bloqueio->node, tapar);
}

static void bloquear(struct servidor *s) {
    if (s->bloqueado) return;
    s->bloqueado = true;
    alternar_fim(s, false);
    esconder_zonas(s);
    if (s->modo != CURSOR_NORMAL) largar(s);
    largar_foco_papel(s);
    tapar_tudo(s, true);
    wlr_seat_keyboard_notify_clear_focus(s->seat);
    wlr_seat_pointer_clear_focus(s->seat);
    /* o cursor da app que estava debaixo do rato (às vezes nenhum, num vídeo) não fica no ecrã de bloqueio */
    wlr_cursor_set_xcursor(s->cursor, s->cursores, "default");
    wlr_log(WLR_INFO, NOME ": ecrã bloqueado");
}

static void desbloquear(struct servidor *s) {
    if (!s->bloqueado) return;
    s->bloqueado = false;
    largar_foco_papel(s);
    wlr_seat_keyboard_notify_clear_focus(s->seat);
    tapar_tudo(s, false);
    struct janela *j = primeira_visivel(s);
    if (j) focar(j);
    wlr_log(WLR_INFO, NOME ": ecrã desbloqueado");
}

/* o programa de bloqueio caiu com o ecrã bloqueado: lançá-lo outra vez (e insistir) */
static int relancar_bloqueio(void *dados) {
    struct servidor *s = dados;
    if (s->bloqueado && !s->bloqueio) {
        wlr_log(WLR_INFO, NOME ": o ecrã de bloqueio não está a correr: a lançá-lo outra vez");
        correr("carinae-bloqueio-wl");
        wl_event_source_timer_update(s->relancar, 5000);
    }
    return 0;
}

static void bloqueio_recurso_destruido(struct wl_resource *r) {
    struct servidor *s = wl_resource_get_user_data(r);
    if (!s || s->bloqueio != r) return;
    s->bloqueio = NULL;
    /* acabou sem desbloquear: continua tudo tapado e volta o ecrã de bloqueio */
    if (s->bloqueado) wl_event_source_timer_update(s->relancar, 800);
}

static void bloqueio_req_destruir(struct wl_client *c, struct wl_resource *r) { (void)c; wl_resource_destroy(r); }

static void bloqueio_req_desbloquear(struct wl_client *c, struct wl_resource *r) {
    (void)c;
    struct servidor *s = wl_resource_get_user_data(r);
    if (s && s->bloqueio == r) {
        s->bloqueio = NULL;
        desbloquear(s);
    }
    wl_resource_destroy(r);
}

static void sup_bloqueio_posicao(struct wl_client *c, struct wl_resource *r, int32_t x, int32_t y) { ss_req_posicao(c, r, x, y); }

static const struct carinae_lock_surface_v1_interface sup_bloqueio_impl = {
    .destroy = ss_req_destruir,
    .set_position = sup_bloqueio_posicao,
};

static void bloqueio_req_superficie(struct wl_client *c, struct wl_resource *r, uint32_t id, struct wl_resource *sup_r) {
    struct servidor *s = wl_resource_get_user_data(r);
    struct wlr_surface *sup = wlr_surface_from_resource(sup_r);
    struct sup_shell *ss = calloc(1, sizeof(*ss));
    if (!ss) { wl_client_post_no_memory(c); return; }
    ss->recurso = wl_resource_create(c, &carinae_lock_surface_v1_interface, wl_resource_get_version(r), id);
    if (!ss->recurso) { free(ss); wl_client_post_no_memory(c); return; }
    wl_resource_set_implementation(ss->recurso, &sup_bloqueio_impl, ss, ss_recurso_destruido);
    ss->s = s;
    ss->superficie = sup;
    /* só o bloqueio que está a valer tem superfícies de bloqueio; um recusado fica com uma peça inerte */
    ss->papel = (s && s->bloqueio == r) ? PAPEL_BLOQUEIO : CARINAE_SHELL_SURFACE_V1_ROLE_OVERLAY;
    ss->teclado = (s && s->bloqueio == r) ? CARINAE_SHELL_SURFACE_V1_KEYBOARD_ON_DEMAND : CARINAE_SHELL_SURFACE_V1_KEYBOARD_NONE;
    ss->borda = CARINAE_SHELL_SURFACE_V1_EDGE_NONE;
    ss->sup_destruir.notify = ss_sup_destruida;
    wl_signal_add(&sup->events.destroy, &ss->sup_destruir);
    if (!s) { wl_list_init(&ss->link); return; }
    wl_list_insert(&s->superficies_shell, &ss->link);
    struct janela *j;
    wl_list_for_each(j, &s->todas, link_todas)
        if (j->xdg && j->xdg->base->surface == sup && !j->shell) { ligar_shell(j, ss); break; }
}

static const struct carinae_lock_v1_interface bloqueio_impl = {
    .destroy = bloqueio_req_destruir,
    .get_lock_surface = bloqueio_req_superficie,
    .unlock_and_destroy = bloqueio_req_desbloquear,
};

static void gestor_bloqueio_req_destruir(struct wl_client *c, struct wl_resource *r) { (void)c; wl_resource_destroy(r); }

static void gestor_bloqueio_req_bloquear(struct wl_client *c, struct wl_resource *r, uint32_t id) {
    struct servidor *s = wl_resource_get_user_data(r);
    struct wl_resource *b = wl_resource_create(c, &carinae_lock_v1_interface, wl_resource_get_version(r), id);
    if (!b) { wl_client_post_no_memory(c); return; }
    if (s->bloqueio) {
        /* já há um ecrã de bloqueio a correr: este fica recusado (e inerte) */
        wl_resource_set_implementation(b, &bloqueio_impl, NULL, bloqueio_recurso_destruido);
        carinae_lock_v1_send_finished(b);
        return;
    }
    wl_resource_set_implementation(b, &bloqueio_impl, s, bloqueio_recurso_destruido);
    s->bloqueio = b;
    bloquear(s);
    carinae_lock_v1_send_locked(b);
}

static const struct carinae_lock_manager_v1_interface gestor_bloqueio_impl = {
    .destroy = gestor_bloqueio_req_destruir,
    .lock = gestor_bloqueio_req_bloquear,
};

static void bloqueio_ligar(struct wl_client *c, void *dados, uint32_t versao, uint32_t id) {
    struct wl_resource *r = wl_resource_create(c, &carinae_lock_manager_v1_interface, versao, id);
    if (!r) { wl_client_post_no_memory(c); return; }
    wl_resource_set_implementation(r, &gestor_bloqueio_impl, dados, NULL);
}

/* --- fotografias do ecrã (carinae-screenshot-v1): para a Captura de ecrã e a gravação de vídeo --- */
static void fotografia_req_destruir(struct wl_client *c, struct wl_resource *r) { (void)c; wl_resource_destroy(r); }

/* desenha cada monitor (tudo, não só o que mudou) e copia-o para o buffer do cliente, no sítio certo */
static void fotografia_req_copiar(struct wl_client *c, struct wl_resource *r, struct wl_resource *buf_r) {
    (void)c;
    struct servidor *s = wl_resource_get_user_data(r);
    struct wlr_buffer *buf = wlr_buffer_try_from_resource(buf_r);
    bool ok = false;
    struct wlr_box caixa;
    wlr_output_layout_get_box(s->layout, NULL, &caixa);
    void *dados = NULL;
    uint32_t formato = 0;
    size_t passo = 0;
    if (!s->bloqueado && buf && !wlr_box_empty(&caixa) && buf->width >= caixa.width && buf->height >= caixa.height
        && wlr_buffer_begin_data_ptr_access(buf, WLR_BUFFER_DATA_PTR_ACCESS_WRITE, &dados, &formato, &passo)) {
        if (formato == DRM_FORMAT_ARGB8888) {
            ok = true;
            struct monitor *m;
            wl_list_for_each(m, &s->monitores, link) {
                struct wlr_scene_output *so = wlr_scene_get_scene_output(s->cena, m->wlr_output);
                struct wlr_box mb;
                wlr_output_layout_get_box(s->layout, m->wlr_output, &mb);
                if (!so || wlr_box_empty(&mb)) continue;
                wlr_damage_ring_add_whole(&so->damage_ring);
                struct wlr_output_state st;
                wlr_output_state_init(&st);
                bool este = false;
                if (wlr_scene_output_build_state(so, &st, NULL) && st.buffer) {
                    struct wlr_texture *tex = wlr_texture_from_buffer(s->renderer, st.buffer);
                    if (tex) {
                        const int w = (int)tex->width < mb.width ? (int)tex->width : mb.width;
                        const int h = (int)tex->height < mb.height ? (int)tex->height : mb.height;
                        struct wlr_texture_read_pixels_options op = {
                            .data = dados,
                            .format = DRM_FORMAT_ARGB8888,
                            .stride = (uint32_t)passo,
                            .dst_x = (uint32_t)(mb.x - caixa.x),
                            .dst_y = (uint32_t)(mb.y - caixa.y),
                            .src_box = { 0, 0, w, h },
                        };
                        este = wlr_texture_read_pixels(tex, &op);
                        wlr_texture_destroy(tex);
                    }
                }
                wlr_output_state_finish(&st);
                /* o próximo desenho do monitor volta a ser completo */
                wlr_damage_ring_add_whole(&so->damage_ring);
                wlr_output_schedule_frame(m->wlr_output);
                ok = ok && este;
            }
        }
        wlr_buffer_end_data_ptr_access(buf);
    }
    if (buf) wlr_buffer_unlock(buf);
    if (ok) carinae_screenshot_v1_send_ready(r);
    else carinae_screenshot_v1_send_failed(r);
}

static const struct carinae_screenshot_v1_interface fotografia_impl = {
    .destroy = fotografia_req_destruir,
    .copy = fotografia_req_copiar,
};

static void gestor_fotografia_req_destruir(struct wl_client *c, struct wl_resource *r) { (void)c; wl_resource_destroy(r); }

static void gestor_fotografia_req_capturar(struct wl_client *c, struct wl_resource *r, uint32_t id) {
    struct servidor *s = wl_resource_get_user_data(r);
    struct wl_resource *f = wl_resource_create(c, &carinae_screenshot_v1_interface, wl_resource_get_version(r), id);
    if (!f) { wl_client_post_no_memory(c); return; }
    wl_resource_set_implementation(f, &fotografia_impl, s, NULL);
    struct wlr_box caixa;
    wlr_output_layout_get_box(s->layout, NULL, &caixa);
    if (s->bloqueado || wlr_box_empty(&caixa)) { carinae_screenshot_v1_send_failed(f); return; }
    carinae_screenshot_v1_send_area(f, caixa.x, caixa.y, caixa.width, caixa.height);
    /* a janela da frente (com a moldura), para "capturar a janela ativa" */
    struct janela *j = primeira_visivel(s);
    if (j && !s->mesa) {
        const struct wlr_box g = geometria(j);
        const int lado = margem_lado(j), topo = margem_topo(j);
        carinae_screenshot_v1_send_active_window(f, j->x - lado, j->y - topo, g.width + 2 * lado, g.height + topo + lado);
    }
}

static const struct carinae_screenshot_manager_v1_interface gestor_fotografia_impl = {
    .destroy = gestor_fotografia_req_destruir,
    .capture = gestor_fotografia_req_capturar,
};

static void fotografia_ligar(struct wl_client *c, void *dados, uint32_t versao, uint32_t id) {
    struct wl_resource *r = wl_resource_create(c, &carinae_screenshot_manager_v1_interface, versao, id);
    if (!r) { wl_client_post_no_memory(c); return; }
    wl_resource_set_implementation(r, &gestor_fotografia_impl, dados, NULL);
}

/* --- energia (carinae-power-v1) --- */
/* apagar/acender os monitores. Na janela de teste apagar o "monitor" fechava a janela: tapa-se de preto */
static void ecra_ligado(struct servidor *s, bool ligar) {
    if (s->ecra_apagado == !ligar) return;
    s->ecra_apagado = !ligar;
    if (s->aninhado) {
        wlr_scene_node_set_enabled(&s->camada_apagado->node, !ligar);
    } else {
        struct monitor *m;
        wl_list_for_each(m, &s->monitores, link) {
            if (m->desligado) continue;
            struct wlr_output_state st;
            wlr_output_state_init(&st);
            wlr_output_state_set_enabled(&st, ligar);
            if (!wlr_output_commit_state(m->wlr_output, &st))
                wlr_log(WLR_ERROR, NOME ": não consegui %s o monitor %s", ligar ? "acender" : "apagar", m->wlr_output->name);
            wlr_output_state_finish(&st);
        }
        if (ligar) {
            /* os monitores voltaram, mas o cursor não vinha com eles (ficava invisível, por exemplo no ecrã de
               bloqueio): desenha-se outra vez e a janela debaixo do rato volta a pôr o dela */
            wlr_cursor_unset_image(s->cursor);
            wlr_cursor_set_xcursor(s->cursor, s->cursores, "default");
            wlr_seat_pointer_clear_focus(s->seat);
            movimento(s, (uint32_t)agora_ms());
        }
    }
    wlr_log(WLR_INFO, NOME ": ecrã %s", ligar ? "aceso" : "apagado");
}

struct inibicao { struct servidor *s; struct wl_listener destruir; };

static void inibicao_destruida(struct wl_listener *l, void *data) {
    (void)data;
    struct inibicao *i = wl_container_of(l, i, destruir);
    i->s->n_inibicoes--;
    wl_list_remove(&i->destruir.link);
    free(i);
}

static void nova_inibicao(struct wl_listener *l, void *data) {
    struct servidor *s = wl_container_of(l, s, nova_inibicao);
    struct wlr_idle_inhibitor_v1 *ini = data;
    struct inibicao *i = calloc(1, sizeof(*i));
    if (!i) return;
    i->s = s;
    i->destruir.notify = inibicao_destruida;
    wl_signal_add(&ini->events.destroy, &i->destruir);
    s->n_inibicoes++;
}

static void energia_req_destruir(struct wl_client *c, struct wl_resource *r) { (void)c; wl_resource_destroy(r); }

static void energia_req_parado(struct wl_client *c, struct wl_resource *r) {
    (void)c;
    struct servidor *s = wl_resource_get_user_data(r);
    const uint64_t ms = agora_ms() - s->ultima_atividade_ms;
    carinae_power_v1_send_idle(r, (uint32_t)(ms / 1000), s->n_inibicoes > 0 ? 1 : 0);
}

static void energia_req_ecra(struct wl_client *c, struct wl_resource *r, uint32_t ligar) {
    (void)c;
    ecra_ligado(wl_resource_get_user_data(r), ligar != 0);
}

static void energia_req_mexer(struct wl_client *c, struct wl_resource *r) {
    (void)c;
    atividade(wl_resource_get_user_data(r));
}

static const struct carinae_power_v1_interface energia_impl = {
    .destroy = energia_req_destruir,
    .query_idle = energia_req_parado,
    .set_screen = energia_req_ecra,
    .reset_idle = energia_req_mexer,
};

static void energia_ligar(struct wl_client *c, void *dados, uint32_t versao, uint32_t id) {
    struct wl_resource *r = wl_resource_create(c, &carinae_power_v1_interface, versao, id);
    if (!r) { wl_client_post_no_memory(c); return; }
    wl_resource_set_implementation(r, &energia_impl, dados, NULL);
}

/* --- monitores (carinae-output-v1) --- */
#define MAX_CFG_MONITORES 16
struct cfg_monitor { char nome[64]; bool ligado; int w, h, taxa, x, y; uint32_t rot; };
struct pedido_monitores { struct servidor *s; struct cfg_monitor c[MAX_CFG_MONITORES]; int n; };

static struct monitor *monitor_por_nome(struct servidor *s, const char *nome) {
    struct monitor *m;
    wl_list_for_each(m, &s->monitores, link)
        if (strcmp(m->wlr_output->name, nome) == 0) return m;
    return NULL;
}

static void monitores_req_destruir(struct wl_client *c, struct wl_resource *r) { (void)c; wl_resource_destroy(r); }

static void monitores_req_ler(struct wl_client *c, struct wl_resource *r) {
    (void)c;
    struct pedido_monitores *p = wl_resource_get_user_data(r);
    struct monitor *m;
    /* do mais antigo para o mais novo (a lista tem o último ligado à frente) */
    wl_list_for_each_reverse(m, &p->s->monitores, link) {
        struct wlr_output *o = m->wlr_output;
        struct wlr_box b = {0};
        if (o->enabled) wlr_output_layout_get_box(p->s->layout, o, &b);
        int w = o->width, h = o->height, taxa = o->refresh;
        if (o->current_mode) { w = o->current_mode->width; h = o->current_mode->height; taxa = o->current_mode->refresh; }
        carinae_output_manager_v1_send_head(r, o->name, o->make ? o->make : "", o->model ? o->model : "",
                                            o->phys_width, o->phys_height, o->enabled && !m->desligado ? 1 : 0,
                                            b.x, b.y, (uint32_t)o->transform, w, h, taxa);
        struct wlr_output_mode *modo;
        bool algum = false;
        wl_list_for_each(modo, &o->modes, link) {
            carinae_output_manager_v1_send_mode(r, modo->width, modo->height, modo->refresh, modo->preferred ? 1 : 0);
            algum = true;
        }
        if (!algum) {
            /* na janela de teste não há modos: o atual e alguns tamanhos comuns que lhe cabem */
            carinae_output_manager_v1_send_mode(r, w, h, taxa, 1);
            static const int comuns[][2] = {{1920, 1080}, {1600, 900}, {1366, 768}, {1280, 720}, {1024, 768}};
            for (size_t i = 0; i < sizeof(comuns) / sizeof(comuns[0]); i++)
                if (comuns[i][0] != w || comuns[i][1] != h)
                    carinae_output_manager_v1_send_mode(r, comuns[i][0], comuns[i][1], taxa, 0);
        }
    }
    carinae_output_manager_v1_send_done(r);
}

static void monitores_req_cfg(struct wl_client *c, struct wl_resource *r, const char *nome, uint32_t ligado,
                              int32_t w, int32_t h, int32_t taxa, int32_t x, int32_t y, uint32_t rot) {
    (void)c;
    struct pedido_monitores *p = wl_resource_get_user_data(r);
    if (p->n >= MAX_CFG_MONITORES) return;
    struct cfg_monitor *k = &p->c[p->n++];
    snprintf(k->nome, sizeof(k->nome), "%s", nome);
    k->ligado = ligado != 0;
    k->w = w; k->h = h; k->taxa = taxa; k->x = x; k->y = y;
    k->rot = rot > WL_OUTPUT_TRANSFORM_FLIPPED_270 ? WL_OUTPUT_TRANSFORM_NORMAL : rot;
}

/* o modo do monitor com este tamanho e a frequência mais perto da pedida */
static struct wlr_output_mode *modo_mais_perto(struct wlr_output *o, int w, int h, int taxa) {
    struct wlr_output_mode *melhor = NULL, *modo;
    wl_list_for_each(modo, &o->modes, link) {
        if (modo->width != w || modo->height != h) continue;
        if (!melhor || (taxa > 0 && abs(modo->refresh - taxa) < abs(melhor->refresh - taxa))
            || (taxa <= 0 && modo->refresh > melhor->refresh))
            melhor = modo;
    }
    return melhor;
}

/* as janelas que ficaram fora de todos os monitores (o delas foi desligado ou mudou de sítio) voltam */
static void recolher_janelas(struct servidor *s) {
    struct wlr_box prim = {0};
    struct monitor *m;
    wl_list_for_each_reverse(m, &s->monitores, link)
        if (m->wlr_output->enabled && !m->desligado) { wlr_output_layout_get_box(s->layout, m->wlr_output, &prim); break; }
    if (wlr_box_empty(&prim)) return;
    struct janela *j;
    wl_list_for_each(j, &s->janelas, link) {
        const struct wlr_box g = geometria(j);
        const double cx = j->x + g.width / 2.0, cy = j->y + g.height / 2.0;
        if (wlr_output_layout_output_at(s->layout, cx, cy)) continue;
        int nx = prim.x + (prim.width - g.width) / 2, ny = prim.y + (prim.height - g.height) / 2;
        if (nx < prim.x) nx = prim.x;
        if (ny < prim.y) ny = prim.y;
        colocar(j, nx, ny);
    }
    if (!wlr_output_layout_output_at(s->layout, s->cursor->x, s->cursor->y))
        wlr_cursor_warp(s->cursor, NULL, prim.x + prim.width / 2.0, prim.y + prim.height / 2.0);
}

static void monitores_req_aplicar(struct wl_client *c, struct wl_resource *r, uint32_t so_testar) {
    (void)c;
    struct pedido_monitores *p = wl_resource_get_user_data(r);
    struct servidor *s = p->s;
    char msg[160] = "";
    int ligados = 0;
    struct wlr_output_state st[MAX_CFG_MONITORES];
    struct monitor *alvo[MAX_CFG_MONITORES] = {0};
    for (int i = 0; i < p->n; i++) wlr_output_state_init(&st[i]);
    bool ok = p->n > 0;
    if (!ok) snprintf(msg, sizeof msg, "nenhum monitor no pedido");
    for (int i = 0; ok && i < p->n; i++) {
        const struct cfg_monitor *k = &p->c[i];
        alvo[i] = monitor_por_nome(s, k->nome);
        if (!alvo[i]) { ok = false; snprintf(msg, sizeof msg, "não há o monitor %s", k->nome); break; }
        struct wlr_output *o = alvo[i]->wlr_output;
        wlr_output_state_set_enabled(&st[i], k->ligado);
        if (!k->ligado) continue;
        ligados++;
        if (!wl_list_empty(&o->modes)) {
            struct wlr_output_mode *modo = modo_mais_perto(o, k->w, k->h, k->taxa);
            if (!modo) { ok = false; snprintf(msg, sizeof msg, "o monitor %s não tem %dx%d", k->nome, k->w, k->h); break; }
            wlr_output_state_set_mode(&st[i], modo);
        } else {
            wlr_output_state_set_custom_mode(&st[i], k->w, k->h, k->taxa > 0 ? k->taxa : 0);
        }
        wlr_output_state_set_transform(&st[i], (enum wl_output_transform)k->rot);
        if (!wlr_output_test_state(o, &st[i])) {
            ok = false; snprintf(msg, sizeof msg, "o monitor %s não aceita esta configuração", k->nome);
        }
    }
    /* nunca ficar sem nenhum monitor: conta também os que não vêm no pedido e estão ligados */
    if (ok) {
        struct monitor *m;
        wl_list_for_each(m, &s->monitores, link) {
            bool no_pedido = false;
            for (int i = 0; i < p->n; i++) if (alvo[i] == m) no_pedido = true;
            if (!no_pedido && m->wlr_output->enabled && !m->desligado) ligados++;
        }
        if (ligados == 0) { ok = false; snprintf(msg, sizeof msg, "tem de ficar pelo menos um monitor ligado"); }
    }
    if (ok && !so_testar) {
        for (int i = 0; i < p->n; i++) {
            const struct cfg_monitor *k = &p->c[i];
            struct monitor *m = alvo[i];
            struct wlr_output *o = m->wlr_output;
            if (!wlr_output_commit_state(o, &st[i])) {
                ok = false; snprintf(msg, sizeof msg, "o monitor %s recusou a mudança", k->nome);
                continue;
            }
            const bool estava_desligado = m->desligado;
            m->desligado = !k->ligado;
            if (k->ligado) {
                struct wlr_output_layout_output *lo = wlr_output_layout_add(s->layout, o, k->x, k->y);
                struct wlr_scene_output *velho = wlr_scene_get_scene_output(s->cena, o);
                /* voltou a ligar-se: a cena dele começa de novo, já presa à posição nova */
                if (lo && (estava_desligado || !velho)) {
                    if (velho) wlr_scene_output_destroy(velho);
                    struct wlr_scene_output *so = wlr_scene_output_create(s->cena, o);
                    wlr_scene_output_layout_add_output(s->cena_layout, lo, so);
                }
                aplicar_gama(s, o);
            } else {
                wlr_output_layout_remove(s->layout, o);
            }
            wlr_log(WLR_INFO, NOME ": monitor %s %s", o->name, k->ligado ? "mudado" : "desligado");
        }
        reaplicar_reservas(s);
        recolher_janelas(s);
    }
    for (int i = 0; i < p->n; i++) wlr_output_state_finish(&st[i]);
    p->n = 0;
    carinae_output_manager_v1_send_applied(r, ok ? 1 : 0, msg);
}

static const struct carinae_output_manager_v1_interface monitores_impl = {
    .destroy = monitores_req_destruir,
    .query = monitores_req_ler,
    .config_head = monitores_req_cfg,
    .apply = monitores_req_aplicar,
};

static void monitores_recurso_fim(struct wl_resource *r) { free(wl_resource_get_user_data(r)); }

static void monitores_ligar(struct wl_client *c, void *dados, uint32_t versao, uint32_t id) {
    struct wl_resource *r = wl_resource_create(c, &carinae_output_manager_v1_interface, versao, id);
    struct pedido_monitores *p = calloc(1, sizeof(*p));
    if (!r || !p) { free(p); wl_client_post_no_memory(c); return; }
    p->s = dados;
    wl_resource_set_implementation(r, &monitores_impl, p, monitores_recurso_fim);
}

/* só a Aurora (o programa aurora-wl, do mesmo utilizador) vê o carinae_shell_v1: um programa qualquer
   não pode fazer-se passar por painel nem ler os títulos das janelas dos outros */
static bool programa_e(const struct wl_client *c, const char *programa);

static bool filtro_globais(const struct wl_client *c, const struct wl_global *g, void *dados) {
    struct servidor *s = dados;
    if (g == s->carinae_global) return programa_e(c, "aurora-wl");
    if (g == s->bloqueio_global) return programa_e(c, "carinae-bloqueio-wl");
    if (g == s->fotografia_global) return programa_e(c, "carinae-captura-wl");
    if (g == s->energia_global) return programa_e(c, "carinae-energia-wl");
    if (g == s->monitores_global) return programa_e(c, "carinae-monitores-wl");
    /* ver o ecrã e mexer no teclado e no rato à distância: só o wayvnc (Configurações › Acesso remoto) */
    if (g == s->copia_global || g == s->vteclado_global || g == s->vrato_global) return programa_e(c, "wayvnc");
    return true;
}

/* o cliente é este programa nosso (pelo executável, do mesmo utilizador)? */
static bool programa_e(const struct wl_client *c, const char *programa) {
    pid_t pid = 0;
    uid_t uid = (uid_t)-1;
    gid_t gid;
    wl_client_get_credentials((struct wl_client *)c, &pid, &uid, &gid);
    if (pid <= 0 || uid != getuid()) return false;
    char ligacao[64], exe[4096];
    snprintf(ligacao, sizeof(ligacao), "/proc/%d/exe", (int)pid);
    const ssize_t n = readlink(ligacao, exe, sizeof(exe) - 1);
    if (n <= 0) return false;
    exe[n] = '\0';
    char *apagado = strstr(exe, " (deleted)");   /* a Aurora reinstalada enquanto corria */
    if (apagado) *apagado = '\0';
    const char *nome = strrchr(exe, '/');
    return strcmp(nome ? nome + 1 : exe, programa) == 0;
}

static int sinal_sair(int sinal, void *dados) {
    (void)sinal;
    wl_display_terminate(dados);
    return 0;
}

/* ---- arranque --------------------------------------------------------------------------------- */
static void ajuda(void) {
    printf("uso: " NOME " [--janela] [--tamanho LxA] [--arrancar COMANDO] [--terminal COMANDO] [--sem-x11] [--debug]\n"
           "  --janela      corre dentro de uma janela da sessão atual (teclas com Ctrl+Alt)\n"
           "  --tamanho     tamanho da janela de teste (ex.: 1600x900)\n"
           "  --arrancar    comando a correr quando arranca (ex.: carinae-terminal)\n"
           "  --com-x11     ligar o Xwayland (programas antigos de X11) — desligado por omissão\n");
}

int main(int argc, char **argv) {
    if (argc >= 2 && !strcmp(argv[1], "--enviar")) return enviar(argc, argv);
    struct servidor s = { 0 };
    const char *arrancar = NULL;
    bool debug = false, sem_x11 = true;   /* sem Xwayland por omissão: tudo nativo */
    s.terminal = getenv("GRAVIDADE_WL_TERMINAL") ? getenv("GRAVIDADE_WL_TERMINAL") : "carinae-terminal || foot || xterm";
    static const struct option opcoes[] = {
        { "janela", no_argument, 0, 'j' }, { "tamanho", required_argument, 0, 't' },
        { "arrancar", required_argument, 0, 'a' }, { "terminal", required_argument, 0, 'T' },
        { "sem-x11", no_argument, 0, 'x' }, { "com-x11", no_argument, 0, 'X' },
        { "debug", no_argument, 0, 'd' }, { "ajuda", no_argument, 0, 'h' }, { "help", no_argument, 0, 'h' }, { 0, 0, 0, 0 } };
    int c;
    while ((c = getopt_long(argc, argv, "jt:a:T:xXdh", opcoes, NULL)) != -1) {
        switch (c) {
        case 'j': s.aninhado = true; break;
        case 't': setenv("GRAVIDADE_WL_TAMANHO", optarg, 1); break;
        case 'a': arrancar = optarg; break;
        case 'T': s.terminal = optarg; break;
        case 'x': sem_x11 = true; break;
        case 'X': sem_x11 = false; break;
        case 'd': debug = true; break;
        default: ajuda(); return c == 'h' ? 0 : 1;
        }
    }
    /* dentro de outra sessão (X11 ou Wayland) a tecla Windows é da sessão de fora: usamos Ctrl+Alt */
    if (getenv("DISPLAY") || getenv("WAYLAND_DISPLAY")) s.aninhado = true;
    s.mod = s.aninhado ? (WLR_MODIFIER_CTRL | WLR_MODIFIER_ALT) : WLR_MODIFIER_LOGO;

    wlr_log_init(debug ? WLR_DEBUG : WLR_INFO, NULL);
    signal(SIGCHLD, SIG_DFL);   /* NÃO ignorar: passava para o Xwayland e partia-o (ver correr()) */

    s.display = wl_display_create();
    /* na sessão própria o wlroots abre a sessão do logind (placa, teclado, rato, trocar de consola) */
    s.backend = wlr_backend_autocreate(wl_display_get_event_loop(s.display), s.aninhado ? NULL : &s.sessao);
    if (!s.backend) { wlr_log(WLR_ERROR, NOME ": não consegui abrir o ecrã (backend)"); return 1; }
    s.renderer = wlr_renderer_autocreate(s.backend);
    if (!s.renderer) { wlr_log(WLR_ERROR, NOME ": não consegui criar o desenhador (renderer)"); return 1; }
    wlr_renderer_init_wl_display(s.renderer, s.display);
    s.allocator = wlr_allocator_autocreate(s.backend, s.renderer);
    if (!s.allocator) { wlr_log(WLR_ERROR, NOME ": não consegui criar o alocador"); return 1; }

    s.compositor = wlr_compositor_create(s.display, 5, s.renderer);
    wlr_subcompositor_create(s.display);
    wlr_data_device_manager_create(s.display);

    s.layout = wlr_output_layout_create(s.display);
    wl_list_init(&s.monitores);
    s.novo_monitor.notify = novo_monitor;
    wl_signal_add(&s.backend->events.new_output, &s.novo_monitor);

    s.cena = wlr_scene_create();
    s.cena_layout = wlr_scene_attach_output_layout(s.cena, s.layout);
    s.camada_fundo = wlr_scene_tree_create(&s.cena->tree);
    s.camada_janelas = wlr_scene_tree_create(&s.cena->tree);
    s.camada_paineis = wlr_scene_tree_create(&s.cena->tree);
    s.camada_cheio = wlr_scene_tree_create(&s.cena->tree);
    s.camada_sobre = wlr_scene_tree_create(&s.cena->tree);
    s.camada_avisos = wlr_scene_tree_create(&s.cena->tree);
    s.camada_menus = wlr_scene_tree_create(&s.cena->tree);
    s.camada_bloqueio = wlr_scene_tree_create(&s.cena->tree);
    {
        const float preto[4] = { 0.0f, 0.0f, 0.0f, 1.0f };
        s.preto_bloqueio = wlr_scene_rect_create(s.camada_bloqueio, 16384, 16384, preto);
        wlr_scene_node_set_position(&s.preto_bloqueio->node, -8192, -8192);
    }
    wlr_scene_node_set_enabled(&s.camada_bloqueio->node, false);
    /* "ecrã apagado" na janela de teste: tudo preto, por cima até do bloqueio */
    s.camada_apagado = wlr_scene_tree_create(&s.cena->tree);
    {
        const float preto[4] = { 0.0f, 0.0f, 0.0f, 1.0f };
        struct wlr_scene_rect *r = wlr_scene_rect_create(s.camada_apagado, 16384, 16384, preto);
        wlr_scene_node_set_position(&r->node, -8192, -8192);
    }
    wlr_scene_node_set_enabled(&s.camada_apagado->node, false);
    /* a cor de fundo enquanto a Aurora não põe o papel de parede (que fica por cima disto) */
    const float cor[4] = { 0.071f, 0.059f, 0.110f, 1.0f };   /* #120f1c */
    s.fundo = wlr_scene_rect_create(s.camada_fundo, 16384, 16384, cor);

    /* a posição de cada monitor para as apps (o Qt precisa disto para saber onde está cada ecrã) */
    wlr_xdg_output_manager_v1_create(s.display, s.layout);

    /* o protocolo da Aurora (só ela o vê: filtro_globais) */
    wl_list_init(&s.superficies_shell);
    wl_list_init(&s.gestores_tarefas);
    wl_list_init(&s.shells);
    s.area = 0;
    s.num_areas = 1;
    s.zona = -1;
    for (int i = 0; i < 4; ++i) s.gama[i] = 1000;
    ler_zonas(&s);
    s.carinae_global = wl_global_create(s.display, &carinae_shell_v1_interface, 1, &s, shell_ligar);
    /* o bloqueio do ecrã (só o carinae-bloqueio-wl o vê) */
    s.bloqueio_global = wl_global_create(s.display, &carinae_lock_manager_v1_interface, 1, &s, bloqueio_ligar);
    s.relancar = wl_event_loop_add_timer(wl_display_get_event_loop(s.display), relancar_bloqueio, &s);
    /* a captura e a gravação do ecrã (só o carinae-captura-wl o vê) */
    s.fotografia_global = wl_global_create(s.display, &carinae_screenshot_manager_v1_interface, 1, &s, fotografia_ligar);
    /* a energia (só o carinae-energia-wl a vê) e o idle-inhibit padrão das apps */
    s.energia_global = wl_global_create(s.display, &carinae_power_v1_interface, 1, &s, energia_ligar);
    /* os monitores (só o carinae-monitores-wl os vê) */
    s.monitores_global = wl_global_create(s.display, &carinae_output_manager_v1_interface, 1, &s, monitores_ligar);
    s.ultima_atividade_ms = agora_ms();
    s.inibicoes = wlr_idle_inhibit_v1_create(s.display);
    s.nova_inibicao.notify = nova_inibicao;
    wl_signal_add(&s.inibicoes->events.new_inhibitor, &s.nova_inibicao);
    wl_display_set_global_filter(s.display, filtro_globais, &s);

    wl_list_init(&s.janelas);
    wl_list_init(&s.todas);
    s.xdg_shell = wlr_xdg_shell_create(s.display, 3);
    s.xdg_shell->ping_timeout = 3000;   /* 3 s sem responder = presa (ver janela_sem_resposta) */
    s.batida = wl_event_loop_add_timer(wl_display_get_event_loop(s.display), batida_janelas, &s);
    wl_event_source_timer_update(s.batida, BATIDA_MS);
    s.nova_janela.notify = nova_janela;
    wl_signal_add(&s.xdg_shell->events.new_toplevel, &s.nova_janela);
    s.novo_popup.notify = novo_popup;
    wl_signal_add(&s.xdg_shell->events.new_popup, &s.novo_popup);

    /* as apps que aceitam ficam com a moldura do CarinaeOS (as que se desenham sozinhas ficam como são) */
    s.decoracoes = wlr_xdg_decoration_manager_v1_create(s.display);
    s.nova_decoracao.notify = nova_decoracao;
    wl_signal_add(&s.decoracoes->events.new_toplevel_decoration, &s.nova_decoracao);

    s.cursor = wlr_cursor_create();
    wlr_cursor_attach_output_layout(s.cursor, s.layout);
    s.cursores = wlr_xcursor_manager_create(getenv("XCURSOR_THEME"), 24);
    s.modo = CURSOR_NORMAL;
    s.cursor_motion.notify = cursor_motion;
    wl_signal_add(&s.cursor->events.motion, &s.cursor_motion);
    s.cursor_motion_absolute.notify = cursor_motion_absolute;
    wl_signal_add(&s.cursor->events.motion_absolute, &s.cursor_motion_absolute);
    s.cursor_button.notify = cursor_button;
    wl_signal_add(&s.cursor->events.button, &s.cursor_button);
    s.cursor_axis.notify = cursor_axis;
    wl_signal_add(&s.cursor->events.axis, &s.cursor_axis);
    s.cursor_frame.notify = cursor_frame;
    wl_signal_add(&s.cursor->events.frame, &s.cursor_frame);

    wl_list_init(&s.teclados);
    wl_list_init(&s.ratos);
    s.nova_entrada.notify = nova_entrada;
    wl_signal_add(&s.backend->events.new_input, &s.nova_entrada);
    s.backend_destruido.notify = backend_destruido;
    wl_signal_add(&s.backend->events.destroy, &s.backend_destruido);
    s.seat = wlr_seat_create(s.display, "seat0");
    s.pedido_cursor.notify = pedido_cursor;
    wl_signal_add(&s.seat->events.request_set_cursor, &s.pedido_cursor);
    s.pedido_selecao.notify = pedido_selecao;
    wl_signal_add(&s.seat->events.request_set_selection, &s.pedido_selecao);

    /* acesso remoto pelo wayvnc (só ele vê estes três: filtro_globais) */
    struct wlr_screencopy_manager_v1 *copia = wlr_screencopy_manager_v1_create(s.display);
    struct wlr_virtual_keyboard_manager_v1 *vteclados = wlr_virtual_keyboard_manager_v1_create(s.display);
    struct wlr_virtual_pointer_manager_v1 *vratos = wlr_virtual_pointer_manager_v1_create(s.display);
    if (copia) s.copia_global = copia->global;
    if (vteclados) {
        s.vteclado_global = vteclados->global;
        s.novo_vteclado.notify = novo_vteclado;
        wl_signal_add(&vteclados->events.new_virtual_keyboard, &s.novo_vteclado);
    } else wl_list_init(&s.novo_vteclado.link);
    if (vratos) {
        s.vrato_global = vratos->global;
        s.novo_vrato.notify = novo_vrato;
        wl_signal_add(&vratos->events.new_virtual_pointer, &s.novo_vrato);
    } else wl_list_init(&s.novo_vrato.link);

    /* Xwayland: os programas antigos (só X11) — arranca só quando o primeiro precisar ("lazy") */
    if (!sem_x11) {
        s.xwayland = wlr_xwayland_create(s.display, s.compositor, true);
        if (s.xwayland) {
            s.xwayland_pronto.notify = xwayland_pronto;
            wl_signal_add(&s.xwayland->events.ready, &s.xwayland_pronto);
            s.nova_janela_x.notify = nova_janela_x;
            wl_signal_add(&s.xwayland->events.new_surface, &s.nova_janela_x);
            snprintf(g_display_x, sizeof(g_display_x), "%s", s.xwayland->display_name);
        } else {
            wlr_log(WLR_ERROR, NOME ": o Xwayland não arrancou (os programas antigos de X11 não vão abrir)");
        }
    }

    /* Ctrl+C / pkill: sair limpo (sem isto o processo morria a meio) */
    struct wl_event_loop *ciclo = wl_display_get_event_loop(s.display);
    wl_event_loop_add_signal(ciclo, SIGTERM, sinal_sair, s.display);
    wl_event_loop_add_signal(ciclo, SIGINT, sinal_sair, s.display);
    vigiar_escolhas(&s);              /* o teclado.json e o rato.json mudam na hora */

    /* nos erros do arranque não se destrói nada: o processo acaba e o sistema limpa tudo
       (destruir aqui o backend com os sinais ainda ligados fazia o wlroots abortar) */
    const char *socket = wl_display_add_socket_auto(s.display);
    if (!socket) { wlr_log(WLR_ERROR, NOME ": sem socket Wayland"); return 1; }
    if (!wlr_backend_start(s.backend)) {
        wlr_log(WLR_ERROR, NOME ": o ecrã não arrancou");
        return 1;
    }
    /* na sessão própria, nenhum monitor acendeu: a placa não aceitou este modo de desenhar.
       Sai com 3 para o startcarinae-wl tentar outro (desenho por software). */
    if (!s.aninhado) {
        int acesos = 0;
        struct monitor *m;
        wl_list_for_each(m, &s.monitores, link) if (m->wlr_output->enabled) acesos++;
        if (acesos == 0) {
            wlr_log(WLR_ERROR, NOME ": nenhum monitor acendeu com este modo de desenhar (%s)",
                    getenv("WLR_RENDERER") ? getenv("WLR_RENDERER") : "placa");
            return 3;
        }
    }
    setenv("WAYLAND_DISPLAY", socket, true);
    s.a_correr = true;
    abrir_comandos(&s, socket);
    wlr_log(WLR_INFO, NOME ": a correr em WAYLAND_DISPLAY=%s, X11 em DISPLAY=%s (%s)", socket,
            g_display_x[0] ? g_display_x : "-",
            s.aninhado ? "numa janela; teclas com Ctrl+Alt" : "sessão própria; teclas com a tecla Windows");
    correr(arrancar);

    wl_display_run(s.display);

    /* sair limpo: o wlroots 0.19 exige que se larguem os sinais antes de destruir as peças */
    if (s.xwayland) {
        wl_list_remove(&s.xwayland_pronto.link);
        wl_list_remove(&s.nova_janela_x.link);
        wlr_xwayland_destroy(s.xwayland);
    }
    wl_display_destroy_clients(s.display);
    wl_global_destroy(s.carinae_global);
    wl_global_destroy(s.bloqueio_global);
    wl_global_destroy(s.fotografia_global);
    wl_global_destroy(s.energia_global);
    wl_global_destroy(s.monitores_global);
    wl_list_remove(&s.nova_inibicao.link);
    wl_event_source_remove(s.relancar);
    wl_list_remove(&s.nova_janela.link);
    wl_list_remove(&s.novo_popup.link);
    wl_list_remove(&s.nova_decoracao.link);
    wl_list_remove(&s.cursor_motion.link);
    wl_list_remove(&s.cursor_motion_absolute.link);
    wl_list_remove(&s.cursor_button.link);
    wl_list_remove(&s.cursor_axis.link);
    wl_list_remove(&s.cursor_frame.link);
    wl_list_remove(&s.pedido_cursor.link);
    wl_list_remove(&s.pedido_selecao.link);
    wl_list_remove(&s.novo_vteclado.link);
    wl_list_remove(&s.novo_vrato.link);
    if (!s.backend_morto) {
        wl_list_remove(&s.backend_destruido.link);
        wl_list_remove(&s.nova_entrada.link);
        wl_list_remove(&s.novo_monitor.link);
    }
    wlr_scene_node_destroy(&s.cena->tree.node);
    wlr_xcursor_manager_destroy(s.cursores);
    wlr_cursor_destroy(s.cursor);
    wlr_allocator_destroy(s.allocator);
    wlr_renderer_destroy(s.renderer);
    if (!s.backend_morto) wlr_backend_destroy(s.backend);
    wl_display_destroy(s.display);
    if (s.socket_comandos[0]) unlink(s.socket_comandos);
    return 0;
}
