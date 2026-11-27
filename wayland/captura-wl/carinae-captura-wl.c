/*
 * carinae-captura-wl — fotografias do ecrã na sessão Wayland do CarinaeOS (para a Captura).
 * Pede-as à Gravidade-wl pelo nosso protocolo carinae-screenshot-v1 (só este programa o pode usar).
 *
 *   carinae-captura-wl --png FICHEIRO           guarda o ecrã todo em PNG; escreve no stdout:
 *                                               "ecra X Y L A" e, se houver, "janela X Y L A"
 *   carinae-captura-wl --video FPS X Y L A      escreve no stdout imagens BGRA dessa região, FPS por
 *                                               segundo, até ser parado (para o ffmpeg gravar o vídeo)
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#define _GNU_SOURCE
#include <cairo.h>
#include <errno.h>
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>

#include "carinae-screenshot-v1-client-protocol.h"

static struct wl_display *display;
static struct wl_shm *shm;
static struct carinae_screenshot_manager_v1 *gestor;
static volatile sig_atomic_t parar = 0;

static void global(void *d, struct wl_registry *r, uint32_t nome, const char *iface, uint32_t versao) {
    (void)d; (void)versao;
    if (strcmp(iface, wl_shm_interface.name) == 0) shm = wl_registry_bind(r, nome, &wl_shm_interface, 1);
    else if (strcmp(iface, carinae_screenshot_manager_v1_interface.name) == 0)
        gestor = wl_registry_bind(r, nome, &carinae_screenshot_manager_v1_interface, 1);
}
static void global_saiu(void *d, struct wl_registry *r, uint32_t nome) { (void)d; (void)r; (void)nome; }
static const struct wl_registry_listener ouvir_registo = { global, global_saiu };

/* ---- uma fotografia ---- */
struct foto {
    int x, y, w, h;                 /* a área (todos os monitores) */
    int jx, jy, jw, jh;             /* a janela da frente (jw = 0: não há) */
    bool tem_area, pronta, falhou;
};

static void ev_area(void *d, struct carinae_screenshot_v1 *s, int32_t x, int32_t y, int32_t w, int32_t h) {
    (void)s; struct foto *f = d;
    f->x = x; f->y = y; f->w = w; f->h = h; f->tem_area = true;
}
static void ev_janela(void *d, struct carinae_screenshot_v1 *s, int32_t x, int32_t y, int32_t w, int32_t h) {
    (void)s; struct foto *f = d;
    f->jx = x; f->jy = y; f->jw = w; f->jh = h;
}
static void ev_pronta(void *d, struct carinae_screenshot_v1 *s) { (void)s; ((struct foto *)d)->pronta = true; }
static void ev_falhou(void *d, struct carinae_screenshot_v1 *s) { (void)s; ((struct foto *)d)->falhou = true; }
static const struct carinae_screenshot_v1_listener ouvir_foto = { ev_area, ev_janela, ev_pronta, ev_falhou };

/* a memória partilhada onde a Gravidade-wl escreve (refeita só se o tamanho mudar) */
static struct {
    int w, h, passo;
    size_t tamanho;
    void *mem;
    struct wl_buffer *buffer;
} mem;

static bool preparar_memoria(int w, int h) {
    if (mem.buffer && mem.w == w && mem.h == h) return true;
    if (mem.buffer) { wl_buffer_destroy(mem.buffer); munmap(mem.mem, mem.tamanho); mem.buffer = NULL; }
    mem.w = w; mem.h = h; mem.passo = w * 4;
    mem.tamanho = (size_t)mem.passo * (size_t)h;
    int fd = memfd_create("carinae-captura", MFD_CLOEXEC);
    if (fd < 0 || ftruncate(fd, (off_t)mem.tamanho) != 0) { if (fd >= 0) close(fd); return false; }
    mem.mem = mmap(NULL, mem.tamanho, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    if (mem.mem == MAP_FAILED) { close(fd); mem.mem = NULL; return false; }
    struct wl_shm_pool *pool = wl_shm_create_pool(shm, fd, (int32_t)mem.tamanho);
    mem.buffer = wl_shm_pool_create_buffer(pool, 0, w, h, mem.passo, WL_SHM_FORMAT_ARGB8888);
    wl_shm_pool_destroy(pool);
    close(fd);
    return mem.buffer != NULL;
}

/* tira uma fotografia para a memória partilhada; false se falhou */
static bool fotografar(struct foto *f) {
    memset(f, 0, sizeof(*f));
    struct carinae_screenshot_v1 *s = carinae_screenshot_manager_v1_capture(gestor);
    carinae_screenshot_v1_add_listener(s, &ouvir_foto, f);
    if (wl_display_roundtrip(display) < 0) return false;
    if (f->falhou || !f->tem_area || f->w <= 0 || f->h <= 0 || !preparar_memoria(f->w, f->h)) {
        carinae_screenshot_v1_destroy(s);
        return false;
    }
    carinae_screenshot_v1_copy(s, mem.buffer);
    while (!f->pronta && !f->falhou)
        if (wl_display_dispatch(display) < 0) break;
    carinae_screenshot_v1_destroy(s);
    return f->pronta;
}

static void ao_sinal(int sig) { (void)sig; parar = 1; }

static double agora(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec + t.tv_nsec / 1e9;
}

/* escreve tudo (o ffmpeg pode ler devagar) */
static bool escrever(const void *p, size_t n) {
    const char *c = p;
    while (n > 0) {
        ssize_t r = write(STDOUT_FILENO, c, n);
        if (r < 0) { if (errno == EINTR) { if (parar) return false; continue; } return false; }
        c += r; n -= (size_t)r;
    }
    return true;
}

int main(int argc, char **argv) {
    const bool png = argc == 3 && strcmp(argv[1], "--png") == 0;
    const bool video = argc == 7 && strcmp(argv[1], "--video") == 0;
    if (!png && !video) {
        fprintf(stderr, "uso: carinae-captura-wl --png FICHEIRO | --video FPS X Y L A\n");
        return 2;
    }
    display = wl_display_connect(NULL);
    if (!display) { fprintf(stderr, "carinae-captura-wl: sem ligação ao Wayland\n"); return 1; }
    struct wl_registry *reg = wl_display_get_registry(display);
    wl_registry_add_listener(reg, &ouvir_registo, NULL);
    wl_display_roundtrip(display);
    if (!shm || !gestor) {
        fprintf(stderr, "carinae-captura-wl: esta sessão não é a Gravidade-wl (falta o carinae_screenshot_manager_v1)\n");
        return 1;
    }

    struct foto f;
    if (png) {
        if (!fotografar(&f)) { fprintf(stderr, "carinae-captura-wl: a fotografia falhou (ecrã bloqueado?)\n"); return 1; }
        cairo_surface_t *sup = cairo_image_surface_create_for_data(mem.mem, CAIRO_FORMAT_ARGB32, f.w, f.h, mem.passo);
        const cairo_status_t r = cairo_surface_write_to_png(sup, argv[2]);
        cairo_surface_destroy(sup);
        if (r != CAIRO_STATUS_SUCCESS) { fprintf(stderr, "carinae-captura-wl: não consegui escrever %s\n", argv[2]); return 1; }
        printf("ecra %d %d %d %d\n", f.x, f.y, f.w, f.h);
        if (f.jw > 0) printf("janela %d %d %d %d\n", f.jx, f.jy, f.jw, f.jh);
        return 0;
    }

    /* vídeo: a região (em coordenadas do ecrã), FPS vezes por segundo */
    const int fps = atoi(argv[2]) > 0 ? atoi(argv[2]) : 30;
    const int rx = atoi(argv[3]), ry = atoi(argv[4]), rw = atoi(argv[5]), rh = atoi(argv[6]);
    if (rw <= 0 || rh <= 0) return 2;
    signal(SIGTERM, ao_sinal);
    signal(SIGINT, ao_sinal);
    signal(SIGPIPE, ao_sinal);
    uint8_t *quadro = calloc((size_t)rw * (size_t)rh, 4);
    if (!quadro) return 1;
    const double passo = 1.0 / fps;
    double proximo = agora();
    while (!parar) {
        if (fotografar(&f)) {
            /* recorta a região (o resto fica preto se a região sair da área) */
            for (int y = 0; y < rh; ++y) {
                uint8_t *dst = quadro + (size_t)y * rw * 4;
                const int sy = ry - f.y + y;
                if (sy < 0 || sy >= f.h) { memset(dst, 0, (size_t)rw * 4); continue; }
                for (int x = 0; x < rw; ++x) {
                    const int sx = rx - f.x + x;
                    if (sx < 0 || sx >= f.w) memset(dst + x * 4, 0, 4);
                    else memcpy(dst + x * 4, (uint8_t *)mem.mem + (size_t)sy * mem.passo + (size_t)sx * 4, 4);
                }
            }
        }
        /* com o ecrã bloqueado a fotografia falha: repete-se o último quadro */
        if (!escrever(quadro, (size_t)rw * rh * 4)) break;
        proximo += passo;
        const double falta = proximo - agora();
        if (falta > 0) {
            struct timespec t = { (time_t)falta, (long)((falta - (time_t)falta) * 1e9) };
            nanosleep(&t, NULL);
        } else if (falta < -1.0) {
            proximo = agora();       /* muito atrasado: recomeça a contar (não tenta recuperar) */
        }
    }
    free(quadro);
    wl_display_disconnect(display);
    return 0;
}
