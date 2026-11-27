// CarinaeOS — Carinae Tube: a "rede de segurança" e o SponsorBlock (corre num mundo à parte da página).
// - esconde os restos de anúncios (caixas vazias, banners, "Experimente o Premium");
// - se algum anúncio escapar ao motor, tira-lhe o som, acelera-o até ao fim e carrega em "Saltar";
// - salta sozinho os patrocínios dentro dos vídeos (SponsorBlock);
// - no YouTube Music, responde "Sim" ao "Ainda está aí?" e conta o que toca ao leitor da Dock.
(() => {
    "use strict";
    if (window.__carinaeAjudante) return;
    window.__carinaeAjudante = true;

    const MUSIC = location.hostname === "music.youtube.com";
    const TV = location.pathname.startsWith("/tv");
    let ponte = null;
    const filaPonte = [];
    const comPonte = f => { if (ponte) f(ponte); else filaPonte.push(f); };
    try {
        new QWebChannel(qt.webChannelTransport, canal => {
            ponte = canal.objects.ponte;
            ponte.segmentosProntos.connect((id, json) => {
                if (id !== idAtual) return;
                try { segmentos = JSON.parse(json) || []; } catch (e) { segmentos = []; }
            });
            while (filaPonte.length) filaPonte.shift()(ponte);
        });
    } catch (e) { console.log("carinae-tube: sem ponte", e); }

    // ---------------------------------------------------------------------------------------------
    // 1) esconder o que sobra dos anúncios
    const CSS = [
        "ytd-ad-slot-renderer", "ytd-in-feed-ad-layout-renderer", "ytd-promoted-sparkles-web-renderer",
        "ytd-promoted-video-renderer", "ytd-display-ad-renderer", "ytd-banner-promo-renderer",
        "ytd-statement-banner-renderer", "ytd-search-pyv-renderer", "ytd-merch-shelf-renderer",
        "ytd-brand-video-singleton-renderer", "ytd-player-legacy-desktop-watch-ads-renderer",
        "ytd-companion-slot-renderer", "ytd-action-companion-ad-renderer", "ytd-mealbar-promo-renderer",
        "ytd-rich-item-renderer:has(ytd-ad-slot-renderer)", "ytd-rich-section-renderer:has(ytd-statement-banner-renderer)",
        "#masthead-ad", "#player-ads", ".ytp-ad-overlay-container", ".ytp-ad-overlay-slot", ".ytp-ad-image-overlay",
        "ytd-enforcement-message-view-model", "tp-yt-paper-dialog:has(ytd-enforcement-message-view-model)",
        "ytmusic-mealbar-promo-renderer", "ytmusic-statement-banner-renderer",
        "tp-yt-paper-dialog:has(ytmusic-mealbar-promo-renderer)"
    ].join(",\n") + " { display: none !important; }";
    function porEstilo() {
        if (document.getElementById("carinae-tube-css")) return;
        const s = document.createElement("style");
        s.id = "carinae-tube-css";
        s.textContent = CSS;
        (document.head || document.documentElement).appendChild(s);
    }

    // ---------------------------------------------------------------------------------------------
    // 2) aviso pequeno no canto (sem innerHTML: o YouTube usa Trusted Types)
    let aviso = null, avisoTempo = 0;
    function avisar(texto) {
        if (!document.body) return;
        if (!aviso) {
            aviso = document.createElement("div");
            aviso.style.cssText = "position:fixed;z-index:2147483647;right:24px;bottom:" + (MUSIC ? "96px" : "24px") + ";" +
                "background:rgba(28,27,34,.94);color:#f2f0f6;font:500 14px Inter,Roboto,sans-serif;padding:10px 16px;" +
                "border-radius:10px;border:1px solid rgba(242,193,78,.55);box-shadow:0 6px 24px rgba(0,0,0,.4);" +
                "transition:opacity .25s;opacity:0;pointer-events:none";
            document.body.appendChild(aviso);
        }
        aviso.textContent = texto;
        aviso.style.opacity = "1";
        clearTimeout(avisoTempo);
        avisoTempo = setTimeout(() => { aviso.style.opacity = "0"; }, 2600);
    }

    // ---------------------------------------------------------------------------------------------
    // 3) rede de segurança para anúncios que escapem
    let calamos = false, emAnuncio = false, saltados = 0, velocidade = 1;
    const BOTOES_SALTAR = ".ytp-skip-ad-button, .ytp-ad-skip-button, .ytp-ad-skip-button-modern, " +
                          ".ytp-ad-skip-button-slot button, .ytp-ad-skip-button-container button";
    function leitor() {
        return document.querySelector("#movie_player") || document.querySelector(".html5-video-player");
    }
    function video() {
        const p = leitor();
        return (p && p.querySelector("video")) || document.querySelector("video");
    }
    function vigiarAnuncio() {
        const p = leitor(), v = video();
        if (!p || !v) return;
        const anuncio = p.classList.contains("ad-showing") || p.classList.contains("ad-interrupting");
        if (anuncio) {
            if (!emAnuncio) {
                emAnuncio = true;
                saltados++;
                velocidade = v.playbackRate > 0 && v.playbackRate <= 4 ? v.playbackRate : 1;
                comPonte(b => b.anuncioSaltado());
            }
            if (!v.muted) { v.muted = true; calamos = true; }
            const b = document.querySelector(BOTOES_SALTAR);
            if (b) b.click();
            try {
                if (isFinite(v.duration) && v.duration > 0 && v.currentTime < v.duration - 0.2) v.currentTime = v.duration - 0.1;
                v.playbackRate = 16;
            } catch (e) { /* nada */ }
        } else if (emAnuncio) {
            emAnuncio = false;
            try { v.playbackRate = velocidade; } catch (e) { /* nada */ }
            if (calamos) { v.muted = false; calamos = false; }
        }
        // a janela "bloqueadores de anúncios não são permitidos": fechar e continuar o vídeo
        const bloq = document.querySelector("ytd-enforcement-message-view-model");
        if (bloq) {
            const d = bloq.closest("tp-yt-paper-dialog");
            if (d) d.remove();
            document.querySelectorAll("tp-yt-iron-overlay-backdrop").forEach(x => x.remove());
            if (v.paused) v.play().catch(() => {});
        }
        if (MUSIC) {
            // "A reprodução foi colocada em pausa. Ainda está aí?" → Sim
            const ali = document.querySelector("ytmusic-you-there-renderer");
            if (ali) {
                const b = ali.querySelector("button, yt-button-renderer, tp-yt-paper-button");
                if (b) { b.click(); if (v.paused) v.play().catch(() => {}); }
            }
        }
    }

    // ---------------------------------------------------------------------------------------------
    // 4) SponsorBlock: saltar patrocínios, autopromoção e "subscreve/gosto"
    const NOMES = { sponsor: "Patrocínio", selfpromo: "Autopromoção", interaction: "Pedido de subscrição",
                    music_offtopic: "Parte sem música", intro: "Introdução", outro: "Final", preview: "Resumo" };
    let idAtual = "", segmentos = [], jaSaltados = new Set();
    function idDoVideo() {
        try {
            const u = new URL(location.href);
            if (u.searchParams.get("v")) return u.searchParams.get("v");
            const m = location.pathname.match(/^\/(?:shorts|live|embed)\/([\w-]{11})/);
            if (m) return m[1];
            if (TV) {
                const h = new URLSearchParams((location.hash.split("?")[1]) || "");
                if (h.get("v")) return h.get("v");
            }
        } catch (e) { /* nada */ }
        return "";
    }
    function novoVideo() {
        const id = idDoVideo();
        if (id === idAtual) return;
        idAtual = id;
        segmentos = [];
        jaSaltados = new Set();
        if (!id) return;
        comPonte(b => b.pedirSegmentos(id));
    }
    function vigiarPatrocinio() {
        if (!segmentos.length || emAnuncio) return;
        const v = video();
        if (!v || v.paused && v.currentTime === 0) return;
        const t = v.currentTime;
        for (const s of segmentos) {
            const [a, b] = s.segment;
            if (t >= a && t < b - 0.4) {
                // só salta uma vez cada (se a pessoa voltar atrás de propósito, deixa ver)
                const chave = s.UUID + ":" + Math.floor(a);
                if (jaSaltados.has(chave)) continue;
                jaSaltados.add(chave);
                v.currentTime = Math.min(b, isFinite(v.duration) ? v.duration - 0.2 : b);
                avisar("⏭  " + (NOMES[s.category] || "Patrocínio") + " saltado (" + Math.round(b - a) + " s)");
                comPonte(p => p.patrocinioSaltado(s.UUID, b - a));
                return;
            }
        }
    }

    // ---------------------------------------------------------------------------------------------
    // 5) o que está a tocar (para o leitor de música da Dock / teclas multimédia)
    let ultimoEstado = "";
    function contarEstado() {
        const v = video();
        let titulo = "", artista = "", capa = "", album = "";
        try {
            const md = navigator.mediaSession && navigator.mediaSession.metadata;
            if (md) {
                titulo = md.title || ""; artista = md.artist || ""; album = md.album || "";
                const arte = md.artwork || [];
                if (arte.length) capa = arte[arte.length - 1].src || "";
            }
        } catch (e) { /* nada */ }
        if (!titulo && MUSIC) {
            const barra = document.querySelector("ytmusic-player-bar");
            if (barra) {
                const t = barra.querySelector(".title");
                const by = barra.querySelector(".byline");
                const img = barra.querySelector("img.image, img");
                titulo = t ? t.textContent.trim() : "";
                artista = by ? by.textContent.split("•")[0].trim() : "";
                capa = img ? img.src : "";
            }
        }
        if (!titulo) titulo = document.title.replace(/ - YouTube( Music)?$/, "");
        const estado = JSON.stringify({
            tocar: !!(v && !v.paused && !v.ended), tem: !!(v && v.currentSrc && idAtual),
            titulo, artista, album, capa, duracao: v && isFinite(v.duration) ? v.duration : 0,
            posicao: v ? v.currentTime : 0, id: idAtual, anuncios: Number(document.documentElement.dataset.carinaeAnuncios || 0)
        });
        // só manda quando muda alguma coisa importante (a posição vai à parte, de 5 em 5 s)
        const semPos = estado.replace(/"posicao":[\d.]+/, "");
        if (semPos !== ultimoEstado) { ultimoEstado = semPos; comPonte(p => p.estado(estado)); }
    }
    window.__carinaeControlo = (acao) => {
        const v = video();
        const clicar = sel => { const b = document.querySelector(sel); if (b) { b.click(); return true; } return false; };
        if (acao === "tocar-pausa" && v) v.paused ? v.play().catch(() => {}) : v.pause();
        else if (acao === "tocar" && v) v.play().catch(() => {});
        else if (acao === "pausa" && v) v.pause();
        else if (acao === "seguinte") MUSIC ? clicar("ytmusic-player-bar .next-button") : clicar(".ytp-next-button");
        else if (acao === "anterior") {
            if (v && v.currentTime > 5) v.currentTime = 0;
            else if (MUSIC) clicar("ytmusic-player-bar .previous-button");
            else history.back();
        } else if (acao.startsWith("ir:") && v) v.currentTime = Number(acao.slice(3)) || 0;
    };

    // ---------------------------------------------------------------------------------------------
    let tique = 0;
    setInterval(() => {
        porEstilo();
        vigiarAnuncio();
        novoVideo();
        vigiarPatrocinio();
        if (++tique % 4 === 0) contarEstado();
    }, 250);
    setInterval(() => { const v = video(); if (v && !v.paused) comPonte(p => p.posicao(v.currentTime)); }, 5000);
    document.addEventListener("yt-navigate-finish", novoVideo);
})();
