// CarinaeOS — áreas de trabalho: o que cada uma tem de seu (nome, papel de parede, modelo e apps da Dock).
// Fica em ~/.config/carinaeos-shell.json, "areas": [ {nome, papel, estilo, launchers}, ... ] (pela ordem das
// áreas da Gravidade) e "numAreas". O que uma área não tiver é o das Configurações (igual em todas).
// Uso: import "../shell/areas.js" as Areas   →   Areas.da(Sistema, n), Areas.mudar(Sistema, n, f)
.pragma library

var MAX = 4;       // no máximo 4 áreas de trabalho

// lido do ficheiro e não de Sistema.shell: lá as listas chegam ao JavaScript como "sequências" do Qt, que
// não são Array (Array.isArray dava false e tudo o que a área tinha de seu parecia não existir).
// Quem usa isto num binding deve ler Sistema.shell antes, para voltar a correr quando o ficheiro muda.
function _ficheiro(sis) {
    try {
        var c = JSON.parse(sis.lerTexto(sis.casa + "/.config/carinaeos-shell.json") || "{}");
        return c && typeof c === "object" ? c : {};
    } catch (e) { return {}; }
}

function lista(sis) {
    var a = _ficheiro(sis).areas;
    return Array.isArray(a) ? a : [];
}

function da(sis, n) {
    var a = lista(sis)[n];
    return a && typeof a === "object" ? a : {};
}

function nome(sis, n) {
    var t = da(sis, n).nome;
    return t ? String(t) : "Área " + (n + 1);
}

function guardadas(sis) {
    var n = _ficheiro(sis).numAreas;
    return typeof n === "number" && n >= 1 ? Math.min(MAX, Math.floor(n)) : 1;
}

// lê o ficheiro agora (não o que a Aurora leu há pouco), muda e grava de uma vez
function _gravar(sis, f) {
    var caminho = sis.casa + "/.config/carinaeos-shell.json";
    var c = {};
    try { c = JSON.parse(sis.lerTexto(caminho) || "{}") || {}; } catch (e) { c = {}; }
    if (!Array.isArray(c.areas)) c.areas = [];
    f(c);
    sis.gravarTexto(caminho, JSON.stringify(c, null, 1));
}

function mudar(sis, n, f) {
    _gravar(sis, function (c) {
        while (c.areas.length <= n) c.areas.push({});
        if (!c.areas[n] || typeof c.areas[n] !== "object") c.areas[n] = {};
        f(c.areas[n]);
    });
}

function guardarNum(sis, n) {
    _gravar(sis, function (c) { c.numAreas = n; });
}

// a área n sai (qualquer uma): o que ela tinha de seu também, e as de baixo sobem uma
function apagar(sis, n, total) {
    _gravar(sis, function (c) {
        if (n < c.areas.length) c.areas.splice(n, 1);
        c.numAreas = Math.max(1, total - 1);
    });
}

// a última área sai: o que ela tinha de seu também
function apagarUltima(sis, n) {
    _gravar(sis, function (c) {
        c.areas = c.areas.slice(0, n);
        c.numAreas = Math.max(1, n);
    });
}

// o que a área tem, lido agora do ficheiro (não do que a Aurora leu há pouco)
function daArquivo(sis, n) {
    try {
        var c = JSON.parse(sis.lerTexto(sis.casa + "/.config/carinaeos-shell.json") || "{}") || {};
        var a = Array.isArray(c.areas) ? c.areas[n] : null;
        return a && typeof a === "object" ? a : {};
    } catch (e) { return {}; }
}

// o papel de parede próprio da área (ou "" se ela usa o de sempre)
function papel(sis, n) {
    var p = da(sis, n).papel;
    return p ? String(p) : "";
}

// a cópia do papel de parede já no tamanho do ecrã (feita pelo carinae-papel-reduzido), ou "" se ainda
// não há. Abrir o original (muitas vezes 5K/8K, 15 MB) a cada troca de área dava solavancos.
function reduzido(sis, url, w, h) {
    if (!url) return "";
    var p = String(url);
    if (p.indexOf("file://") === 0) p = p.substring(7);
    if (p.charAt(0) !== "/") return "";
    try {
        var d = JSON.parse(sis.lerTexto(sis.casa + "/.cache/carinaeos/papeis-reduzidos/indice.json") || "{}") || {};
        var r = d[p + "|" + Math.round(w) + "x" + Math.round(h)];
        return r ? "file://" + r : "";
    } catch (e) { return ""; }
}

// um texto entre aspas para o /bin/sh (os nomes dos papéis têm espaços, parênteses e acentos)
function aspas(t) {
    return "'" + String(t).replace(/'/g, "'\\''") + "'";
}
