// CarinaeOS — Carinae Tube: o motor que tira os anúncios (corre DENTRO da página do YouTube, antes dela).
// Como o TizenTube: o YouTube manda os anúncios dentro dos mesmos dados (JSON) que trazem o vídeo
// ("adPlacements", "playerAds", "adSlots"…). Apagamos essas partes antes de o leitor as ver: o leitor
// nem chega a saber que havia anúncio. Vale para o YouTube, o YouTube Music e o YouTube TV.
(() => {
    "use strict";
    if (window.__carinaeTube) return;
    window.__carinaeTube = true;

    let tirados = 0;      // respostas de onde tirámos anúncios (≈ anúncios evitados)
    let nesta = 0;        // partes tiradas na resposta que está a ser tratada
    const marcar = () => {
        try {
            if (document.documentElement) document.documentElement.dataset.carinaeAnuncios = String(tirados);
        } catch (e) { /* nada */ }
    };

    // chaves com anúncios dentro da resposta do leitor
    const CHAVES_LEITOR = ["adPlacements", "adSlots", "playerAds", "adBreakHeartbeatParams"];
    // "renderers" que são só anúncio/promoção (na página inicial, pesquisa, ao lado do vídeo, TV, Music)
    const ANUNCIO = new Set([
        "adSlotRenderer", "displayAdRenderer", "promotedSparklesWebRenderer", "promotedSparklesTextSearchRenderer",
        "promotedVideoRenderer", "compactPromotedVideoRenderer", "inFeedAdLayoutRenderer", "bannerPromoRenderer",
        "statementBannerRenderer", "brandVideoSingletonRenderer", "brandVideoShelfRenderer", "searchPyvRenderer",
        "adBreakServiceRenderer", "mealbarPromoRenderer", "primetimePromoRenderer", "movieOfferModuleRenderer",
        "playerLegacyDesktopWatchAdsRenderer", "actionCompanionAdRenderer", "companionAdRenderer",
        "videoMastheadAdV3Renderer", "tvMastheadRenderer", "adActionInterstitialRenderer",
        "enforcementMessageViewModel"       // a janela "os bloqueadores de anúncios não são permitidos"
    ]);
    // só vale a pena percorrer um JSON se ele falar de anúncios
    const SUSPEITO = /adPlacements|adSlots|playerAds|AdRenderer|AdLayoutRenderer|adSlotRenderer|PromoRenderer|[Pp]romoted|MastheadRenderer|PyvRenderer|enforcementMessage/;

    function eAnuncio(x) {
        if (!x || typeof x !== "object" || Array.isArray(x)) return false;
        const ks = Object.keys(x);
        if (ks.length && ks.every(k => ANUNCIO.has(k))) return true;
        // embrulhos: {richItemRenderer:{content:{adSlotRenderer}}}, {richSectionRenderer:{content:{statementBannerRenderer}}}
        for (const emb of ["richItemRenderer", "richSectionRenderer"]) {
            const c = x[emb] && x[emb].content;
            if (c && typeof c === "object" && Object.keys(c).some(k => ANUNCIO.has(k))) return true;
        }
        return false;
    }

    function limpar(o, prof) {
        if (!o || typeof o !== "object" || prof > 60) return;
        if (!Array.isArray(o)) {
            for (const k of CHAVES_LEITOR) {
                if (k in o) {
                    if (Array.isArray(o[k]) ? o[k].length : o[k]) nesta++;
                    delete o[k];
                }
            }
        }
        if (Array.isArray(o)) {
            for (let i = o.length - 1; i >= 0; i--) {
                const x = o[i];
                if (!x || typeof x !== "object") continue;
                if (eAnuncio(x)) { o.splice(i, 1); nesta++; continue; }
                limpar(x, prof + 1);
            }
        } else {
            for (const k of Object.keys(o)) {
                const v = o[k];
                if (!v || typeof v !== "object") continue;
                if (ANUNCIO.has(k)) { delete o[k]; nesta++; continue; }
                limpar(v, prof + 1);
            }
        }
    }

    function tratar(o) {
        try { nesta = 0; limpar(o, 0); if (nesta) { tirados++; marcar(); } } catch (e) { /* nunca estragar a página */ }
        return o;
    }

    // 1) tudo o que a página lê com JSON.parse
    const parseOriginal = JSON.parse;
    const novoParse = function (texto, reviver) {
        const r = parseOriginal.apply(this, arguments);
        if (typeof texto === "string" && texto.length > 40 && SUSPEITO.test(texto)) tratar(r);
        return r;
    };
    try {
        Object.defineProperty(novoParse, "toString", { value: () => parseOriginal.toString() });
    } catch (e) { /* nada */ }
    JSON.parse = novoParse;

    // 2) o que chega por fetch(...).json()  (/youtubei/v1/player, /next, /browse, /search…)
    const jsonOriginal = Response.prototype.json;
    Response.prototype.json = function () {
        return jsonOriginal.apply(this, arguments).then(tratar);
    };

    // 3) o que vem logo escrito na página (var ytInitialPlayerResponse = {...})
    for (const nome of ["ytInitialPlayerResponse", "ytInitialData", "ytInitialReelWatchSequenceResponse"]) {
        let valor;
        try {
            Object.defineProperty(window, nome, {
                configurable: true,
                get() { return valor; },
                set(v) { valor = (v && typeof v === "object") ? tratar(v) : v; }
            });
        } catch (e) { /* nada */ }
    }

    // 4) o leitor também pode receber a resposta como texto (XMLHttpRequest): JSON.parse já trata disso.
    window.addEventListener("DOMContentLoaded", marcar);
})();
