/* CarinaeOS — carinae-monitores-wl: ler e mudar os monitores na sessão Wayland (no lugar do xrandr).
 * Fala com a Gravidade-wl pelo protocolo nosso carinae-output-v1 (só este programa o vê).
 *   carinae-monitores-wl --listar                 os monitores em JSON (o mesmo formato das Telas)
 *   carinae-monitores-wl --aplicar [--testar] NOME LIGADO LxA TAXA X Y ROTACAO [NOME ...]
 *        LIGADO 1/0 · TAXA em Hz (ex.: 59.95; 0 = a maior) · ROTACAO normal|left|inverted|right
 *        responde "ok" ou "erro: …"
 * SPDX-License-Identifier: GPL-2.0-or-later */
#define _POSIX_C_SOURCE 200809L
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <wayland-client.h>
#include "carinae-output-v1-client-protocol.h"

#define MAX_MON 16
#define MAX_MODOS 256

struct modo { int w, h, taxa; bool pref; };
struct mon {
    char nome[64], marca[96], modelo[96];
    int mm_w, mm_h, ligado, x, y, w, h, taxa;
    unsigned rot;
    struct modo modos[MAX_MODOS];
    int n_modos;
};

static struct carinae_output_manager_v1 *gestor;
static struct mon mons[MAX_MON];
static int n_mons;
static int acabou, resultado = -1;
static char mensagem[256];

static void copia(char *d, size_t n, const char *s) { snprintf(d, n, "%s", s ? s : ""); }

static void ev_head(void *d, struct carinae_output_manager_v1 *g, const char *nome, const char *marca, const char *modelo,
                    int32_t mm_w, int32_t mm_h, uint32_t ligado, int32_t x, int32_t y, uint32_t rot,
                    int32_t w, int32_t h, int32_t taxa) {
    (void)d; (void)g;
    if (n_mons >= MAX_MON) return;
    struct mon *m = &mons[n_mons++];
    memset(m, 0, sizeof(*m));
    copia(m->nome, sizeof m->nome, nome);
    copia(m->marca, sizeof m->marca, marca);
    copia(m->modelo, sizeof m->modelo, modelo);
    m->mm_w = mm_w; m->mm_h = mm_h; m->ligado = ligado; m->x = x; m->y = y; m->rot = rot;
    m->w = w; m->h = h; m->taxa = taxa;
}

static void ev_modo(void *d, struct carinae_output_manager_v1 *g, int32_t w, int32_t h, int32_t taxa, uint32_t pref) {
    (void)d; (void)g;
    if (!n_mons) return;
    struct mon *m = &mons[n_mons - 1];
    if (m->n_modos >= MAX_MODOS) return;
    m->modos[m->n_modos++] = (struct modo){w, h, taxa, pref != 0};
}

static void ev_fim(void *d, struct carinae_output_manager_v1 *g) { (void)d; (void)g; acabou = 1; }

static void ev_aplicado(void *d, struct carinae_output_manager_v1 *g, uint32_t ok, const char *msg) {
    (void)d; (void)g;
    resultado = ok ? 1 : 0;
    copia(mensagem, sizeof mensagem, msg);
}

static const struct carinae_output_manager_v1_listener ouvinte = {
    .head = ev_head, .mode = ev_modo, .done = ev_fim, .applied = ev_aplicado,
};

static void reg_global(void *d, struct wl_registry *r, uint32_t nome, const char *iface, uint32_t v) {
    (void)d; (void)v;
    if (strcmp(iface, carinae_output_manager_v1_interface.name) == 0)
        gestor = wl_registry_bind(r, nome, &carinae_output_manager_v1_interface, 1);
}
static void reg_fora(void *d, struct wl_registry *r, uint32_t nome) { (void)d; (void)r; (void)nome; }
static const struct wl_registry_listener ouvinte_reg = { reg_global, reg_fora };

static const char *rot_nome(unsigned r) {
    /* wl_output.transform conta no sentido contrário ao dos ponteiros, como o "left" do xrandr */
    switch (r) { case 1: return "left"; case 2: return "inverted"; case 3: return "right"; default: return "normal"; }
}
static unsigned rot_valor(const char *s) {
    if (!strcmp(s, "left")) return 1;
    if (!strcmp(s, "inverted")) return 2;
    if (!strcmp(s, "right")) return 3;
    return 0;
}

static void json_texto(const char *s) {
    putchar('"');
    for (; *s; s++) {
        if (*s == '"' || *s == '\\') printf("\\%c", *s);
        else if ((unsigned char)*s < 0x20) printf("\\u%04x", *s);
        else putchar(*s);
    }
    putchar('"');
}

static void listar(void) {
    printf("[");
    for (int i = 0; i < n_mons; i++) {
        struct mon *m = &mons[i];
        char res[32], pref[32] = "";
        snprintf(res, sizeof res, "%dx%d", m->w, m->h);
        for (int k = 0; k < m->n_modos; k++)
            if (m->modos[k].pref) { snprintf(pref, sizeof pref, "%dx%d", m->modos[k].w, m->modos[k].h); break; }
        if (!pref[0] && m->n_modos) snprintf(pref, sizeof pref, "%dx%d", m->modos[0].w, m->modos[0].h);
        char nomemon[200];
        snprintf(nomemon, sizeof nomemon, "%s", m->modelo[0] ? m->modelo : m->marca);
        printf("%s\n {\"nome\": ", i ? "," : "");
        json_texto(m->nome);
        printf(", \"principal\": false, \"ativo\": %s, \"x\": %d, \"y\": %d, \"rotacao\": \"%s\", \"modo\": \"%s\", \"taxa\": \"%.2f\", ",
               m->ligado ? "true" : "false", m->x, m->y, rot_nome(m->rot), res, m->taxa / 1000.0);
        printf("\"monitor\": ");
        json_texto(nomemon);
        printf(", \"marca\": ");
        json_texto(m->marca);
        printf(", \"mm\": [%d, %d], \"preferido\": \"%s\", \"modos\": [", m->mm_w, m->mm_h, pref);
        /* agrupa por resolução, como o xrandr: {"res": "1920x1080", "taxas": ["60.00", "50.00"]} */
        int visto[MAX_MODOS] = {0}, primeiro = 1;
        for (int k = 0; k < m->n_modos; k++) {
            if (visto[k]) continue;
            printf("%s{\"res\": \"%dx%d\", \"taxas\": [", primeiro ? "" : ", ", m->modos[k].w, m->modos[k].h);
            primeiro = 0;
            int pt = 1;
            for (int q = k; q < m->n_modos; q++) {
                if (m->modos[q].w != m->modos[k].w || m->modos[q].h != m->modos[k].h) continue;
                visto[q] = 1;
                /* sem repetir taxas iguais ao centésimo */
                int dup = 0;
                for (int z = k; z < q; z++)
                    if (visto[z] && m->modos[z].w == m->modos[q].w && m->modos[z].h == m->modos[q].h
                        && m->modos[z].taxa / 10 == m->modos[q].taxa / 10) dup = 1;
                if (dup) continue;
                printf("%s\"%.2f\"", pt ? "" : ", ", m->modos[q].taxa / 1000.0);
                pt = 0;
            }
            printf("]}");
        }
        printf("]}");
    }
    printf("\n]\n");
}

int main(int argc, char **argv) {
    const int a_listar = argc >= 2 && !strcmp(argv[1], "--listar");
    const int a_aplicar = argc >= 2 && !strcmp(argv[1], "--aplicar");
    if (!a_listar && !a_aplicar) {
        fprintf(stderr, "uso: carinae-monitores-wl --listar | --aplicar [--testar] NOME LIGADO LxA TAXA X Y ROTACAO ...\n");
        return 2;
    }
    struct wl_display *d = wl_display_connect(NULL);
    if (!d) { fprintf(stderr, "carinae-monitores-wl: sem sessão Wayland\n"); return 1; }
    struct wl_registry *reg = wl_display_get_registry(d);
    wl_registry_add_listener(reg, &ouvinte_reg, NULL);
    wl_display_roundtrip(d);
    if (!gestor) { fprintf(stderr, "carinae-monitores-wl: a Gravidade-wl não me deu o carinae_output_manager_v1\n"); return 1; }
    carinae_output_manager_v1_add_listener(gestor, &ouvinte, NULL);

    if (a_listar) {
        carinae_output_manager_v1_query(gestor);
        while (!acabou && wl_display_dispatch(d) != -1) {}
        listar();
        return 0;
    }
    int i = 2, testar = 0;
    if (i < argc && !strcmp(argv[i], "--testar")) { testar = 1; i++; }
    if ((argc - i) % 7 != 0 || argc - i == 0) { printf("erro: argumentos errados (7 por monitor)\n"); return 2; }
    for (; i + 6 < argc; i += 7) {
        int w = 0, h = 0;
        sscanf(argv[i + 2], "%dx%d", &w, &h);
        const int taxa = (int)(atof(argv[i + 3]) * 1000.0 + 0.5);
        carinae_output_manager_v1_config_head(gestor, argv[i], atoi(argv[i + 1]) ? 1 : 0, w, h, taxa,
                                              atoi(argv[i + 4]), atoi(argv[i + 5]), rot_valor(argv[i + 6]));
    }
    carinae_output_manager_v1_apply(gestor, testar);
    while (resultado < 0 && wl_display_dispatch(d) != -1) {}
    if (resultado == 1) { printf("ok\n"); return 0; }
    printf("erro: %s\n", mensagem[0] ? mensagem : "a Gravidade-wl não respondeu");
    return 1;
}
