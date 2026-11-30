/*
    CarinaeOS — a faixa do lançador: um painel à direita do ecrã com
      · a pesquisa;
      · "Recentes": o último aplicativo instalado (com a marca "Novo", até ser aberto) e os usados há pouco;
      · todos os aplicativos numa grelha de ícones grandes, pela ordem que a pessoa escolher;
      · grupos (um ícone com vários dentro), que se abrem num cartão pequeno.
    Organizar: botão ao lado da pesquisa (ou carregar e segurar um ícone). Arrastar muda a ordem; largar um
    ícone em cima de outro cria um grupo (ou junta-o ao grupo); "−" tira o ícone da faixa (continua na
    pesquisa). Tudo fica em ~/.config/carinaeos/faixa.json, de cada pessoa.
    Usa os dados do Launchpad (Lancador.qml): lp.itens, lp.usados, lp.novos, lp.abrir().
    SPDX-License-Identifier: GPL-2.0-or-later
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import CarinaeOS.Compat as Kirigami
import CarinaeOS.Base as Base
import "file:///usr/local/share/carinaeos/comum/tema"

Item {
    id: fx

    required property var lp

    // para onde vão as teclas (o Launchpad entrega-as a este campo)
    readonly property Item alvoTeclado: fx.grupoAberto !== "" && fx.editarNome ? nomeGrupo : pesquisa

    property bool organizar: false
    property bool arrastando: false
    property string grupoAberto: ""
    property bool editarNome: false
    property string saudacao: "Olá"          // "Bom dia" / "Boa tarde" / "Boa noite", ao abrir          // o nome do grupo aberto está a ser mudado
    onGrupoAbertoChanged: fx.editarNome = false
    // levar um aplicativo para a Dock (arrastar até lá abaixo)
    property var levarApp: null
    property point levarPos: Qt.point(0, 0)
    readonly property bool levando: fx.levarApp !== null
    readonly property bool foraDoPainel: fx.levando && (fx.levarPos.x < painel.x || fx.levarPos.y > painel.y + painel.height)
    readonly property bool sobreDock: fx.levando && fx.levarPos.y > painel.y + painel.height + Math.round(6 * fx.u)
    // o nome por cima do ícone (ao passar o rato)
    property Item dicaDe: null
    property var cfg: ({ ordem: [], grupos: {}, ocultos: [], vistos: [] })
    readonly property string ficheiro: Base.Sistema.casa + "/.config/carinaeos/faixa.json"

    // ---- cores (claro / escuro) ------------------------------------------------------- tema:fixo
    readonly property bool claro: Tema.claro
    readonly property color corPainel: claro ? Qt.rgba(0.965, 0.957, 0.988, 0.94) : Qt.rgba(0.11, 0.10, 0.15, 0.93)   // tema:fixo
    readonly property color corBorda: claro ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(1, 1, 1, 0.10)                          // tema:fixo
    readonly property color corLinha: claro ? Qt.rgba(0.16, 0.15, 0.25, 0.10) : Qt.rgba(1, 1, 1, 0.10)                 // tema:fixo
    readonly property color corCampo: claro ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(1, 1, 1, 0.07)                          // tema:fixo
    readonly property color corTexto: claro ? "#2a2740" : "#efedf7"                                                     // tema:fixo
    readonly property color corTexto2: claro ? "#6b6785" : "#a7a3b8"                                                    // tema:fixo
    readonly property color corPasta: claro ? Qt.rgba(1, 1, 1, 0.75) : Qt.rgba(1, 1, 1, 0.08)                          // tema:fixo
    readonly property color corPorCima: claro ? Qt.rgba(0.16, 0.15, 0.25, 0.07) : Qt.rgba(1, 1, 1, 0.07)               // tema:fixo
    readonly property color corCartao: claro ? "#fbfaff" : "#24222f"                                                    // tema:fixo
    readonly property color corVeu: claro ? Qt.rgba(0.16, 0.15, 0.25, 0.18) : Qt.rgba(0.04, 0.03, 0.06, 0.5)           // tema:fixo
    readonly property color realce: "#7b62d9"                                                                           // tema:fixo

    // ---- medidas ----------------------------------------------------------------------
    readonly property real u: Math.max(0.85, Math.min(1.3, height / 900))
    readonly property int pad: Math.round(18 * u)
    readonly property int tam: Math.round(56 * u)
    readonly property int nGrupos: { let n = 0; for (const x of fx.grelha) if (x.tipo === "g") n++; return n; }
    property bool maximizado: false          // ao abrir volta sempre à faixa à direita
    readonly property int colunas: fx.maximizado ? Math.max(4, Math.floor((painel.width - 2 * pad - Math.round(12 * u)) / Math.round(112 * u))) : 4
    readonly property int celW: Math.max(40, Math.floor((painel.width - 2 * pad - Math.round(12 * u)) / fx.colunas))   // fica espaço para a barra de rolar
    readonly property int celH: Math.round(tam + 42 * u)

    // ---- dados ------------------------------------------------------------------------
    // Só se grava depois de ler o ficheiro. Antes, ao arrancar a sessão (ou ao recarregar a barra), os
    // aplicativos chegavam com a faixa "visível" mas ainda por ler: a configuração vazia parecia nova, fazia-se
    // o grupo CarinaeOS e gravava-se por cima, e as pastas da pessoa desapareciam.
    property bool lido: false
    Connections {   // os aplicativos chegam depois da primeira abertura: o grupo CarinaeOS faz-se então
        target: fx.lp
        function onItensChanged() { if (fx.lido && fx.lp.visible && !fx.cfg.semeado) fx.semear(); }
    }
    readonly property var porChave: {
        const m = {};
        for (const a of fx.lp.itens) if (a && a.chave) m[a.chave] = a;
        return m;
    }
    readonly property var emGrupo: {
        const m = {}, gs = fx.cfg.grupos || {};
        for (const g in gs) for (const k of (gs[g].apps || [])) m[k] = g;
        return m;
    }
    // o último aplicativo instalado, enquanto não for aberto
    readonly property var novo: {
        const l = fx.lp.novos || [];
        const n = l.length > 0 ? l[0] : "";
        if (n === "" || (fx.cfg.vistos || []).indexOf(n) !== -1) return null;
        return fx.porChave[n] || null;
    }
    readonly property var recentes: {
        const r = [];
        if (fx.novo) r.push({ tipo: "a", id: "a:" + fx.novo.chave, app: fx.novo, novo: true });
        for (const k of (fx.lp.usados || [])) {
            if (r.length >= fx.colunas) break;
            const a = fx.porChave[k];
            if (a && !(fx.novo && a.chave === fx.novo.chave)) r.push({ tipo: "a", id: "a:" + k, app: a, novo: false });
        }
        return r;
    }
    // a grelha: primeiro as pastas, depois os aplicativos; cada parte pela ordem guardada e o resto por ordem alfabética
    readonly property var grelha: {
        const r = [], rg = [], visto = {}, ocultos = fx.cfg.ocultos || [], gs = fx.cfg.grupos || {};
        const grupo = (gid) => {
            const g = gs[gid];
            if (!g) return null;
            const apps = (g.apps || []).map(k => fx.porChave[k]).filter(a => !!a);
            return apps.length > 0 ? { tipo: "g", id: "g:" + gid, gid: gid, nome: g.nome || "Grupo", apps: apps } : null;
        };
        for (const id of (fx.cfg.ordem || [])) {
            if (visto[id]) continue;
            if (id.startsWith("g:")) {
                const g = grupo(id.substring(2));
                if (g) { visto[id] = true; rg.push(g); }
            } else if (id.startsWith("a:")) {
                const k = id.substring(2), a = fx.porChave[k];
                if (a && !fx.emGrupo[k] && ocultos.indexOf(k) === -1) { visto[id] = true; r.push({ tipo: "a", id: id, app: a }); }
            }
        }
        for (const gid in gs) {
            if (visto["g:" + gid]) continue;
            const g = grupo(gid);
            if (g) { visto[g.id] = true; rg.push(g); }
        }
        const resto = fx.lp.itens.filter(a => a && a.chave && !visto["a:" + a.chave] && !fx.emGrupo[a.chave] && ocultos.indexOf(a.chave) === -1)
                                 .sort((a, b) => fx.chaveOrdem(a.nome) < fx.chaveOrdem(b.nome) ? -1 : 1);
        for (const a of resto) r.push({ tipo: "a", id: "a:" + a.chave, app: a });
        return rg.concat(r);          // as pastas (grupos) sempre primeiro, logo abaixo dos Recentes
    }
    // ordem alfabética sem acentos (Órbita junto do O)
    function chaveOrdem(n: string): string {
        let s = String(n || "").toLowerCase();
        try { s = s.normalize("NFD").replace(/[\u0300-\u036f]/g, ""); } catch (e) {}
        return s;
    }
    readonly property bool pesquisando: pesquisa.text.trim() !== ""
    readonly property var resultados: {
        const t = pesquisa.text.trim().toLowerCase();
        if (t === "") return [];
        const tira = s => { try { return s.normalize("NFD").replace(/[\u0300-\u036f]/g, ""); } catch (e) { return s; } };
        const q = tira(t);
        const l = fx.lp.itens.filter(a => a && tira(String(a.nome || "").toLowerCase()).indexOf(q) !== -1);
        l.sort((a, b) => {
            const ia = tira(a.nome.toLowerCase()).indexOf(q), ib = tira(b.nome.toLowerCase()).indexOf(q);
            return ia !== ib ? ia - ib : a.nome.localeCompare(b.nome);
        });
        return l.map(a => ({ tipo: "a", id: "a:" + a.chave, app: a }));
    }
    readonly property var grupoAtual: {
        if (fx.grupoAberto === "") return null;
        for (const x of fx.grelha) if (x.tipo === "g" && x.gid === fx.grupoAberto) return x;
        return null;
    }
    onGrupoAtualChanged: if (fx.grupoAberto !== "" && !fx.grupoAtual) fx.grupoAberto = ""

    // ---- ler e gravar -------------------------------------------------------------------
    function lerUm(caminho: string): var {      // null = existe mas não se leu (não se pode gravar por cima)
        const t = Base.Sistema.lerTexto(caminho) || "";
        if (t.trim() === "") return {};
        try { const c = JSON.parse(t); return (c && typeof c === "object") ? c : null; } catch (e) { return null; }
    }
    function ler(): void {
        let c = fx.lerUm(fx.ficheiro);
        if (c === null || (Object.keys(c).length === 0 && (Base.Sistema.lerTexto(fx.ficheiro + ".copia") || "").trim() !== ""))
            c = fx.lerUm(fx.ficheiro + ".copia");     // o ficheiro estragado ou vazio: a cópia de segurança
        if (c === null) { console.warn("Faixa: faixa.json não se lê; nada é gravado por cima"); fx.lido = false; return; }
        fx.lido = true;
        fx.cfg = { ordem: Array.isArray(c.ordem) ? c.ordem : [], grupos: (c.grupos && typeof c.grupos === "object") ? c.grupos : {},
                   ocultos: Array.isArray(c.ocultos) ? c.ocultos : [], vistos: Array.isArray(c.vistos) ? c.vistos : [],
                   semeado: c.semeado === true };
    }
    function copia(): var {
        const c = JSON.parse(JSON.stringify(fx.cfg));
        // a ordem passa a ser a que se vê (com os que entraram depois)
        c.ordem = fx.grelha.map(x => x.id);
        return c;
    }
    function maximizar(): void {
        fx.esconderDica(fx.dicaDe);
        fx.maximizado = !fx.maximizado;
    }
    function gravar(c: var): void {
        if (!fx.lido) return;          // nunca por cima de um ficheiro que não se leu
        fx.cfg = c;
        const t = JSON.stringify(c);
        // uma cópia de segurança antes de cada mudança (a versão anterior)
        const antes = Base.Sistema.lerTexto(fx.ficheiro) || "";
        if (antes.trim() !== "") Base.Sistema.gravarTexto(fx.ficheiro + ".copia", antes);
        Base.Sistema.gravarTexto(fx.ficheiro, t);
    }

    // ---- ações ---------------------------------------------------------------------------
    function abrir(): void {          // a faixa acabou de aparecer
        fx.ler();
        fx.semear();
        fx.maximizado = false;
        const h = new Date().getHours();
        fx.saudacao = h < 6 ? "Boa noite" : h < 13 ? "Bom dia" : h < 20 ? "Boa tarde" : "Boa noite";
        fx.levarApp = null;
        fx.esconderDica(fx.dicaDe);
        fx.organizar = false;
        fx.grupoAberto = "";
        pesquisa.text = "";
        pesquisa.forceActiveFocus();
        entrada.restart();
    }
    function esc(): void {
        if (fx.editarNome) fx.acabarNome(false);
        else if (pesquisa.text !== "") pesquisa.text = "";
        else if (fx.grupoAberto !== "") fx.grupoAberto = "";
        else if (fx.organizar) fx.organizar = false;
        else fx.lp.toggle();
    }
    function abrirApp(a: var): void {
        if (!a) return;
        if (fx.novo && a.chave === fx.novo.chave) {
            const c = JSON.parse(JSON.stringify(fx.cfg));
            c.vistos = (c.vistos || []).concat([a.chave]).slice(-50);
            fx.gravar(c);
        }
        fx.lp.abrir(a);
    }
    function mover(id: string, para: int): void {
        const c = fx.copia();
        const de = c.ordem.indexOf(id);
        if (de === -1) return;
        c.ordem.splice(de, 1);
        const n = fx.nGrupos;
        const lim = id.startsWith("g:") ? [0, n - 1] : [n, c.ordem.length];
        c.ordem.splice(Math.max(lim[0], Math.min(para, lim[1])), 0, id);
        fx.gravar(c);
    }
    function juntar(de: var, sobre: var): void {
        if (!de || de.tipo !== "a" || !sobre || de.id === sobre.id) return;
        const c = fx.copia();
        const k = de.app.chave;
        let novoGid = "";
        if (sobre.tipo === "g") {
            const g = c.grupos[sobre.gid];
            if (g.apps.indexOf(k) === -1) g.apps.push(k);
        } else {
            const gid = "g" + Date.now();
            c.grupos[gid] = { nome: "Grupo", apps: [sobre.app.chave, k] };
            c.ordem[c.ordem.indexOf(sobre.id)] = "g:" + gid;
            novoGid = gid;
        }
        const i = c.ordem.indexOf(de.id);
        if (i !== -1) c.ordem.splice(i, 1);
        fx.gravar(c);
        if (novoGid !== "") Qt.callLater(() => fx.mudarNome(novoGid));   // grupo novo: já a pedir o nome
    }
    function tirarDoGrupo(gid: string, k: string): void {
        const c = fx.copia();
        const g = c.grupos[gid];
        if (!g) return;
        g.apps = g.apps.filter(x => x !== k);
        const pos = c.ordem.indexOf("g:" + gid);
        if (g.apps.length <= 1) {           // um grupo com um só ícone desfaz-se
            const resto = g.apps.map(x => "a:" + x);
            delete c.grupos[gid];
            c.ordem.splice(pos, 1, ...resto, "a:" + k);
            fx.grupoAberto = "";
        } else {
            c.ordem.splice(pos + 1, 0, "a:" + k);
        }
        fx.gravar(c);
    }
    readonly property var listaGrupos: fx.grelha.filter(x => x.tipo === "g").map(x => ({ gid: x.gid, nome: x.nome }))
    function tirarDaPasta(k: string): void {
        const gid = fx.emGrupo[k];
        if (gid) fx.tirarDoGrupo(gid, k);
    }
    // pôr um aplicativo noutra pasta (sai da que estava; uma pasta que fique só com um desfaz-se)
    function moverParaPasta(k: string, gid: string): void {
        const de = fx.emGrupo[k];
        if (de === gid) return;
        const c = fx.copia();
        if (!c.grupos[gid]) return;
        if (de && c.grupos[de]) {
            const g = c.grupos[de];
            g.apps = g.apps.filter(x => x !== k);
            if (g.apps.length <= 1) {
                const pos = c.ordem.indexOf("g:" + de);
                const resto = g.apps.map(x => "a:" + x);
                delete c.grupos[de];
                if (pos !== -1) c.ordem.splice(pos, 1, ...resto); else c.ordem.push(...resto);
                if (fx.grupoAberto === de) fx.grupoAberto = "";
            }
        }
        const i = c.ordem.indexOf("a:" + k);
        if (i !== -1) c.ordem.splice(i, 1);
        c.grupos[gid].apps.push(k);
        fx.gravar(c);
    }
    function ocultar(k: string): void {
        const c = fx.copia();
        if (c.ocultos.indexOf(k) === -1) c.ocultos.push(k);
        const i = c.ordem.indexOf("a:" + k);
        if (i !== -1) c.ordem.splice(i, 1);
        fx.gravar(c);
    }
    // o grupo "CarinaeOS" com as nossas aplicações, feito uma vez (se for desfeito, não volta)
    function semear(): void {
        if (!fx.lido || fx.cfg.semeado || fx.lp.itens.length === 0) return;
        const nossos = fx.lp.itens.filter(a => a && a.chave && (a.chave.indexOf("carinaeos") === 0 || String(a.icone || "").indexOf("carinaeos-") === 0)
                                              && !fx.emGrupo[a.chave])
                                  .sort((a, b) => fx.chaveOrdem(a.nome) < fx.chaveOrdem(b.nome) ? -1 : 1)
                                  .map(a => a.chave);
        const c = fx.copia();
        c.semeado = true;
        if (nossos.length >= 2) {
            c.grupos["gcarinaeos"] = { nome: "CarinaeOS", apps: nossos };
            c.ordem = ["g:gcarinaeos"].concat(c.ordem.filter(x => nossos.indexOf(x.substring(2)) === -1));
        }
        fx.gravar(c);
    }
    function desfazerGrupo(gid: string): void {
        const c = fx.copia();
        const g = c.grupos[gid];
        if (!g) return;
        const pos = c.ordem.indexOf("g:" + gid);
        delete c.grupos[gid];
        c.ordem.splice(pos === -1 ? c.ordem.length : pos, pos === -1 ? 0 : 1, ...g.apps.map(x => "a:" + x));
        fx.grupoAberto = "";
        fx.gravar(c);
    }
    function mudarNome(gid: string): void {
        fx.grupoAberto = gid;
        fx.editarNome = true;
        nomeGrupo.text = fx.grupoAtual ? fx.grupoAtual.nome : "";
        nomeGrupo.selectAll();
        nomeGrupo.forceActiveFocus();
    }
    function acabarNome(guardar: bool): void {
        if (guardar && fx.grupoAtual) fx.renomear(fx.grupoAtual.gid, nomeGrupo.text);
        fx.editarNome = false;
        nomeGrupo.text = Qt.binding(() => fx.grupoAtual ? fx.grupoAtual.nome : "");
    }
    // Dock
    property string aviso: ""
    function fixarNaDock(app: var): void {
        if (!app || !app.chave) return;
        if (fx.lp.naDock(app)) fx.aviso = "“" + app.nome + "” já está na Dock";
        else { fx.lp.alternarDock(app); fx.aviso = "“" + app.nome + "” ficou na Dock"; }
        tempoAviso.restart();
    }
    Timer { id: tempoAviso; interval: 2200; onTriggered: fx.aviso = "" }
    // nome por cima do ícone
    function mostrarDica(m: Item): void { fx.dicaDe = m; esperaDica.restart(); }
    function esconderDica(m: Item): void { if (fx.dicaDe === m) { fx.dicaDe = null; esperaDica.stop(); balao.visible = false; } }
    Timer {
        id: esperaDica
        interval: 450
        onTriggered: {
            const m = fx.dicaDe;
            if (!m || !m.item || fx.levando || fx.arrastando) return;
            const p = m.mapToItem(fx, m.width / 2, Math.round(6 * fx.u));
            balao.titulo = m.eGrupo ? m.item.nome : m.item.app.nome;
            const d = m.eGrupo ? (m.item.apps.length + " aplicativos") : String(m.item.app.desc || "");
            balao.texto = d !== balao.titulo ? d : "";
            balao.cx = p.x;
            balao.base = p.y;
            balao.visible = true;
        }
    }
    function renomear(gid: string, nome: string): void {
        const n = nome.trim();
        if (!fx.cfg.grupos[gid] || n === "" || n === fx.cfg.grupos[gid].nome) return;
        const c = fx.copia();
        c.grupos[gid].nome = n.substring(0, 40);
        fx.gravar(c);
    }
    function largar(m: var, vis: var): void {
        const p = vis.mapToItem(grelhaArea, vis.width / 2, vis.height / 2);
        vis.x = 0; vis.y = 0;
        const lista = fx.grelha;
        if (lista.length === 0) return;
        const col = Math.max(0, Math.min(fx.colunas - 1, Math.floor(p.x / fx.celW)));
        const lin = Math.max(0, Math.floor(p.y / fx.celH));
        let alvo = Math.min(lista.length - 1, lin * fx.colunas + col);
        if (alvo === m.indice) return;
        const fxIn = (p.x - col * fx.celW) / fx.celW, fyIn = (p.y - lin * fx.celH) / fx.celH;
        const centro = fxIn > 0.22 && fxIn < 0.78 && fyIn > 0.05 && fyIn < 0.7 && lin * fx.colunas + col < lista.length;
        if (centro && m.item.tipo === "a") fx.juntar(m.item, lista[alvo]);
        else fx.mover(m.item.id, alvo);
    }

    // ---- um ícone (aplicativo ou grupo) ---------------------------------------------------
    component Mosaico: Item {
        id: mo
        property var item: null
        property int indice: -1
        property bool podeArrastar: false
        property bool podeTirar: false
        property bool naPasta: false          // dentro do cartão da pasta: o "−" tira-o da pasta
        property bool naGrelha: false
        property bool marcaNovo: !!(mo.item && mo.item.novo)
        signal tirar()
        readonly property bool eGrupo: !!(mo.item && mo.item.tipo === "g")
        width: fx.celW
        height: fx.celH
        z: rato.drag.active ? 50 : 0
        property bool levou: false
        property point inicio: Qt.point(0, 0)
        readonly property bool aLevar: fx.levando && fx.levarApp === (mo.item ? mo.item.app : null) && !fx.organizar

        MouseArea {
            id: rato
            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: fx.organizar && mo.podeArrastar ? Qt.OpenHandCursor : (mo.aLevar ? Qt.ClosedHandCursor : Qt.PointingHandCursor)
            drag.target: mo.podeArrastar ? vis : null
            drag.threshold: 6
            pressAndHoldInterval: 600
            onContainsMouseChanged: {
                if (containsMouse && !fx.organizar && !pressed) { fx.mostrarDica(mo); salto.restart(); }
                else fx.esconderDica(mo);
            }
            onPressed: (ev) => { mo.inicio = Qt.point(ev.x, ev.y); mo.levou = false; fx.esconderDica(mo); }
            onPositionChanged: (ev) => {
                if (!pressed || !(pressedButtons & Qt.LeftButton) || !mo.item || mo.eGrupo) return;
                const p = mo.mapToItem(fx, ev.x, ev.y);
                if (fx.organizar) {
                    if (drag.active) { fx.levarApp = mo.item.app; fx.levarPos = p; }
                } else if (fx.levando || Math.abs(ev.x - mo.inicio.x) + Math.abs(ev.y - mo.inicio.y) > 10) {
                    fx.levarApp = mo.item.app;
                    fx.levarPos = p;
                }
            }
            onPressAndHold: if (mo.naGrelha && !fx.organizar && !fx.pesquisando && !fx.levando) fx.organizar = true
            onClicked: (ev) => {
                if (mo.levou) { mo.levou = false; return; }
                if (!mo.item) return;
                if (ev.button === Qt.RightButton) {
                    if (mo.eGrupo) { menuGrupo.gid = mo.item.gid; menuGrupo.popup(); }
                    else fx.lp.menuNaFaixa(mo.item.app);
                    return;
                }
                if (mo.eGrupo) fx.grupoAberto = mo.item.gid;
                else if (!fx.organizar) fx.abrirApp(mo.item.app);
            }
            onReleased: {
                const levado = fx.levarApp, naDock = fx.sobreDock;
                if (fx.levando) { mo.levou = true; fx.levarApp = null; }
                if (levado && naDock && mo.item && mo.item.tipo === "a") {
                    vis.x = 0; vis.y = 0;
                    fx.fixarNaDock(levado);
                } else if (vis.x !== 0 || vis.y !== 0) fx.largar(mo, vis);
            }
            onCanceled: { fx.levarApp = null; vis.x = 0; vis.y = 0; }
            onWheel: (w) => { w.accepted = false; }   // a roda é da grelha
            drag.onActiveChanged: fx.arrastando = drag.active
        }
        Item {
            id: vis
            width: mo.width
            height: mo.height
            rotation: fx.organizar && mo.podeArrastar ? (mo.indice % 2 ? 1.6 : -1.6) * tremor.f : 0
            QtObject { id: tremor; property real f: 1 }
            SequentialAnimation {
                running: fx.organizar && mo.podeArrastar && fx.visible
                loops: Animation.Infinite
                NumberAnimation { target: tremor; property: "f"; from: 1; to: -1; duration: 240; easing.type: Easing.InOutSine }
                NumberAnimation { target: tremor; property: "f"; from: -1; to: 1; duration: 240; easing.type: Easing.InOutSine }
            }
            Rectangle {   // realce ao passar o rato
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round(4 * fx.u)
                width: fx.tam + Math.round(16 * fx.u)
                height: fx.tam + Math.round(16 * fx.u)
                radius: Math.round(16 * fx.u)
                color: rato.containsMouse && !rato.drag.active ? fx.corPorCima : "transparent"
            }
            Item {
                id: caixa
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round(12 * fx.u)
                width: fx.tam
                height: fx.tam
                opacity: mo.aLevar ? 0.35 : (fx.organizar && rato.drag.active && fx.foraDoPainel ? 0 : 1)
                scale: rato.pressed && !fx.organizar && !mo.aLevar ? 0.92 : (rato.drag.active ? 1.1 : (rato.containsMouse && !fx.organizar ? 1.06 : 1))
                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                transform: Translate { id: subida; y: 0 }
                SequentialAnimation {
                    id: salto
                    NumberAnimation { target: subida; property: "y"; to: -Math.round(9 * fx.u); duration: 150; easing.type: Easing.OutQuad }
                    NumberAnimation { target: subida; property: "y"; to: 0; duration: 420; easing.type: Easing.OutBounce }
                }
                Kirigami.Icon {
                    anchors.fill: parent
                    visible: !mo.eGrupo
                    source: (mo.item && mo.item.app && mo.item.app.icone) || "application-x-executable"
                    fallback: "application-x-executable"   // ícone que já não existe: nunca fica em branco
                }
                Rectangle {   // grupo: até 4 ícones pequenos
                    anchors.fill: parent
                    visible: mo.eGrupo
                    radius: Math.round(14 * fx.u)
                    color: fx.corPasta
                    border.width: 1
                    border.color: fx.corLinha
                    Grid {
                        anchors.centerIn: parent
                        columns: 2
                        spacing: Math.round(4 * fx.u)
                        Repeater {
                            model: mo.eGrupo ? mo.item.apps.slice(0, 4) : []
                            delegate: Kirigami.Icon {
                                required property var modelData
                                source: modelData.icone || "application-x-executable"
                                fallback: "application-x-executable"
                                width: Math.round((fx.tam - 16 * fx.u) / 2)
                                height: width
                            }
                        }
                    }
                }
                Rectangle {   // o recém-instalado: contorno e etiqueta "Novo"
                    visible: mo.marcaNovo
                    anchors.fill: parent
                    anchors.margins: -Math.round(3 * fx.u)
                    radius: Math.round(16 * fx.u)
                    color: "transparent"
                    border.width: 2
                    border.color: fx.realce
                }
                Rectangle {
                    visible: mo.marcaNovo
                    anchors.right: parent.right
                    anchors.rightMargin: -Math.round(10 * fx.u)
                    y: -Math.round(8 * fx.u)
                    width: novoTxt.implicitWidth + Math.round(12 * fx.u)
                    height: Math.round(17 * fx.u)
                    radius: height / 2
                    color: fx.realce
                    Text {
                        id: novoTxt
                        anchors.centerIn: parent
                        text: "Novo"
                        color: "#ffffff"   // tema:fixo
                        font.pixelSize: Math.round(10 * fx.u)
                        font.weight: Font.DemiBold
                    }
                }
                Rectangle {   // "−": tirar da faixa (ou do grupo)
                    // na pasta só aparece com o rato por cima (como no Organizar, aparece em todos)
                    visible: (fx.organizar || (mo.naPasta && (rato.containsMouse || menosRato.containsMouse))) && mo.podeTirar && !rato.drag.active
                    x: -Math.round(6 * fx.u)
                    y: -Math.round(6 * fx.u)
                    width: Math.round(21 * fx.u)
                    height: width
                    radius: width / 2
                    color: fx.claro ? "#ffffff" : "#4a4758"   // tema:fixo
                    border.width: 1
                    border.color: fx.corLinha
                    Text {
                        anchors.centerIn: parent
                        text: "−"
                        color: fx.corTexto
                        font.pixelSize: Math.round(15 * fx.u)
                    }
                    MouseArea {
                        id: menosRato
                        anchors.fill: parent
                        anchors.margins: -Math.round(4 * fx.u)
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mo.tirar()
                    }
                }
            }
            Text {
                anchors.top: caixa.bottom
                anchors.topMargin: Math.round(7 * fx.u)
                anchors.horizontalCenter: parent.horizontalCenter
                width: mo.width - Math.round(4 * fx.u)
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: mo.item ? (mo.eGrupo ? mo.item.nome : mo.item.app.nome) : ""
                color: fx.corTexto
                font.pixelSize: Math.round(11.5 * fx.u)
                font.weight: Font.Medium
            }
        }
    }

    // ---- clique fora: fecha ------------------------------------------------------------------
    MouseArea {
        anchors.fill: parent
        onClicked: fx.lp.toggle()
    }

    // ---- o painel -------------------------------------------------------------------------
    Rectangle {
        id: painel
        anchors.right: parent.right
        anchors.rightMargin: Math.round(14 * fx.u)
        anchors.top: parent.top
        anchors.topMargin: Math.round(44 * fx.u)
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Math.round(96 * fx.u)
        width: fx.maximizado ? parent.width - 2 * Math.round(14 * fx.u) : Math.round(380 * fx.u)
        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        radius: Math.round(22 * fx.u)
        color: fx.corPainel
        border.width: 1
        border.color: fx.corBorda
        transform: Translate { id: desliza; x: 0 }
        ParallelAnimation {
            id: entrada
            NumberAnimation { target: desliza; property: "x"; from: Math.round(40 * fx.u); to: 0; duration: 220; easing.type: Easing.OutCubic }
            NumberAnimation { target: painel; property: "opacity"; from: 0; to: 1; duration: 180 }
        }

        MouseArea { anchors.fill: parent }   // cliques no painel não fecham

        Column {
            id: coluna
            anchors.fill: parent
            anchors.margins: fx.pad
            spacing: Math.round(12 * fx.u)

            // boas-vindas: a foto e o nome de quem está a usar, como no Launchpad
            Item {
              width: coluna.width
              height: Math.round(46 * fx.u)
              Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.round(12 * fx.u)
                Image {
                    id: fotoFaixa
                    width: Math.round(46 * fx.u)
                    height: width
                    source: Base.Sistema.fotoUtilizador || ""
                    visible: source != ""
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    asynchronous: true
                    sourceSize.width: width * 2
                    sourceSize.height: height * 2
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Math.round(1 * fx.u)
                    Text {
                        text: fx.saudacao + (Base.Sistema.nomeUtilizador ? "," : "")
                        color: fx.corTexto2
                        font.pixelSize: Math.round(12.5 * fx.u)
                        font.weight: Font.Medium
                    }
                    Text {
                        text: Base.Sistema.nomeUtilizador || ""
                        visible: text !== ""
                        color: fx.corTexto
                        font.pixelSize: Math.round(19 * fx.u)
                        font.weight: Font.DemiBold
                    }
                }
              }
              Rectangle {   // maximizar: a mesma faixa no ecrã inteiro (e voltar)
                id: botaoMax
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(36 * fx.u)
                height: width
                radius: Math.round(10 * fx.u)
                color: maxRato.containsMouse ? fx.corPorCima : "transparent"
                Kirigami.Icon {
                    anchors.centerIn: parent
                    source: fx.maximizado ? "view-restore" : "view-fullscreen"
                    width: Math.round(18 * fx.u)
                    height: width
                    color: fx.corTexto2
                    isMask: true
                }
                MouseArea {
                    id: maxRato
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: fx.maximizar()
                }
              }
            }

            Row {
                width: coluna.width
                spacing: Math.round(8 * fx.u)
                Rectangle {
                    width: coluna.width - botaoOrg.width - parent.spacing
                    height: Math.round(42 * fx.u)
                    radius: Math.round(12 * fx.u)
                    color: fx.corCampo
                    border.width: 1
                    border.color: fx.corLinha
                    Kirigami.Icon {
                        id: lupa
                        source: "search"
                        width: Math.round(17 * fx.u)
                        height: width
                        x: Math.round(13 * fx.u)
                        anchors.verticalCenter: parent.verticalCenter
                        color: fx.corTexto2
                        isMask: true
                    }
                    QQC2.TextField {
                        id: pesquisa
                        anchors.left: lupa.right
                        anchors.leftMargin: Math.round(8 * fx.u)
                        anchors.right: parent.right
                        anchors.rightMargin: Math.round(8 * fx.u)
                        anchors.verticalCenter: parent.verticalCenter
                        placeholderText: "Pesquisar aplicações"
                        placeholderTextColor: fx.corTexto2
                        color: fx.corTexto
                        font.pixelSize: Math.round(14 * fx.u)
                        background: Item {}
                        onAccepted: if (fx.resultados.length > 0) fx.abrirApp(fx.resultados[0].app)
                        onTextChanged: if (text !== "") fx.grupoAberto = ""
                    }
                }
                Rectangle {
                    id: botaoOrg
                    width: fx.organizar ? concluido.implicitWidth + Math.round(26 * fx.u) : Math.round(42 * fx.u)
                    height: Math.round(42 * fx.u)
                    radius: Math.round(12 * fx.u)
                    color: fx.organizar ? fx.realce : (orgRato.containsMouse ? fx.corPorCima : fx.corCampo)
                    border.width: fx.organizar ? 0 : 1
                    border.color: fx.corLinha
                    Kirigami.Icon {
                        visible: !fx.organizar
                        anchors.centerIn: parent
                        source: "view-grid"
                        width: Math.round(18 * fx.u)
                        height: width
                        color: fx.corTexto2
                        isMask: true
                    }
                    Text {
                        id: concluido
                        visible: fx.organizar
                        anchors.centerIn: parent
                        text: "Concluído"
                        color: "#ffffff"   // tema:fixo
                        font.pixelSize: Math.round(13 * fx.u)
                        font.weight: Font.DemiBold
                    }
                    MouseArea {
                        id: orgRato
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { fx.organizar = !fx.organizar; pesquisa.text = ""; }
                    }
                    QQC2.ToolTip.visible: orgRato.containsMouse && !fx.organizar
                    QQC2.ToolTip.text: "Organizar"
                }
            }

            Rectangle {
                visible: fx.organizar
                width: coluna.width
                height: dica.implicitHeight + Math.round(20 * fx.u)
                radius: Math.round(12 * fx.u)
                color: "transparent"
                border.width: 1.5
                border.color: fx.realce
                Text {
                    id: dica
                    anchors.centerIn: parent
                    width: parent.width - Math.round(24 * fx.u)
                    wrapMode: Text.WordWrap
                    text: "Arraste para mudar a ordem. Largue um ícone em cima de outro para criar um grupo."
                    color: fx.corTexto
                    font.pixelSize: Math.round(12 * fx.u)
                }
            }

            // recentes (o recém-instalado primeiro)
            Column {
                visible: !fx.pesquisando && fx.recentes.length > 0
                width: coluna.width
                spacing: Math.round(2 * fx.u)
                Text {
                    text: "Recentes"
                    leftPadding: Math.round(6 * fx.u)
                    color: fx.corTexto2
                    font.pixelSize: Math.round(12 * fx.u)
                    font.weight: Font.DemiBold
                }
                Row {
                    Repeater {
                        model: fx.recentes
                        delegate: Mosaico {
                            required property var modelData
                            required property int index
                            item: modelData
                            indice: index
                        }
                    }
                }
            }
            Rectangle {
                visible: !fx.pesquisando && fx.recentes.length > 0
                width: coluna.width
                height: 1
                color: fx.corLinha
            }
            Text {
                text: fx.pesquisando ? (fx.resultados.length > 0 ? "Resultados" : "Nada encontrado") : "Todas as aplicações"
                leftPadding: Math.round(6 * fx.u)
                color: fx.corTexto2
                font.pixelSize: Math.round(12 * fx.u)
                font.weight: Font.DemiBold
            }

            Flickable {
                id: rolo
                objectName: "faixaRolo"
                width: coluna.width
                height: Math.max(0, coluna.height - y)
                clip: true
                contentWidth: width
                contentHeight: grelhaArea.height
                interactive: !fx.arrastando
                boundsBehavior: Flickable.StopAtBounds
                QQC2.ScrollBar.vertical: QQC2.ScrollBar {
                    id: barraRolo
                    policy: rolo.contentHeight > rolo.height ? QQC2.ScrollBar.AlwaysOn : QQC2.ScrollBar.AlwaysOff
                    width: Math.round(10 * fx.u)
                    padding: Math.round(2 * fx.u)
                    minimumSize: 0.08
                    background: Rectangle { radius: width / 2; color: fx.corLinha; opacity: barraRolo.hovered || barraRolo.pressed ? 1 : 0.6 }
                    contentItem: Rectangle {
                        implicitWidth: Math.round(6 * fx.u)
                        radius: width / 2
                        color: barraRolo.pressed ? fx.realce : fx.corTexto2
                        opacity: barraRolo.pressed ? 1 : (barraRolo.hovered ? 0.85 : 0.55)
                    }
                }
                WheelHandler {   // a roda do rato (e o touchpad) rola a lista
                    target: null
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: (ev) => {
                        const d = ev.pixelDelta.y !== 0 ? ev.pixelDelta.y : ev.angleDelta.y / 120 * fx.celH * 0.9;
                        rolo.contentY = Math.max(0, Math.min(Math.max(0, rolo.contentHeight - rolo.height), rolo.contentY - d));
                        fx.esconderDica(fx.dicaDe);
                    }
                }
                Item {
                    id: grelhaArea
                    width: rolo.width
                    height: Math.ceil(lista.count / fx.colunas) * fx.celH + Math.round(8 * fx.u)
                    Repeater {
                        id: lista
                        model: fx.pesquisando ? fx.resultados : fx.grelha
                        delegate: Mosaico {
                            required property var modelData
                            required property int index
                            x: (index % fx.colunas) * fx.celW
                            y: Math.floor(index / fx.colunas) * fx.celH
                            item: modelData
                            indice: index
                            naGrelha: true
                            podeArrastar: fx.organizar && !fx.pesquisando
                            podeTirar: modelData.tipo === "a"
                            onTirar: fx.ocultar(modelData.app.chave)
                        }
                    }
                }
            }
        }

        // ---- um grupo aberto ------------------------------------------------------------------
        Rectangle {
            anchors.fill: parent
            radius: painel.radius
            visible: fx.grupoAtual !== null
            color: fx.corVeu
            MouseArea { anchors.fill: parent; onClicked: fx.grupoAberto = "" }
            Rectangle {
                anchors.centerIn: parent
                width: parent.width - Math.round(32 * fx.u)
                height: conteudoGrupo.implicitHeight + Math.round(36 * fx.u)
                radius: Math.round(20 * fx.u)
                color: fx.corCartao
                border.width: 1
                border.color: fx.corBorda
                MouseArea { anchors.fill: parent }
                Column {
                    id: conteudoGrupo
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Math.round(18 * fx.u)
                    spacing: Math.round(12 * fx.u)
                    Item {
                        width: parent.width
                        height: Math.round(40 * fx.u)
                        Rectangle {   // o campo do nome: com contorno quando se está a escrever
                            anchors.fill: parent
                            radius: Math.round(10 * fx.u)
                            color: fx.editarNome ? fx.corCampo : (nomeRato.containsMouse ? fx.corPorCima : "transparent")
                            border.width: fx.editarNome ? 2 : 0
                            border.color: fx.realce
                        }
                        TextInput {
                            id: nomeGrupo
                            anchors.left: parent.left
                            anchors.right: lapis.left
                            anchors.leftMargin: lapis.width + Math.round(10 * fx.u)
                            anchors.rightMargin: Math.round(4 * fx.u)
                            anchors.verticalCenter: parent.verticalCenter
                            horizontalAlignment: TextInput.AlignHCenter
                            text: fx.grupoAtual ? fx.grupoAtual.nome : ""
                            color: fx.corTexto
                            selectionColor: fx.realce
                            selectedTextColor: "#ffffff"   // tema:fixo
                            selectByMouse: fx.editarNome
                            readOnly: !fx.editarNome
                            clip: true
                            font.pixelSize: Math.round(18 * fx.u)
                            font.weight: Font.DemiBold
                            maximumLength: 40
                            onAccepted: fx.acabarNome(true)
                            Keys.onEscapePressed: fx.acabarNome(false)
                        }
                        MouseArea {
                            id: nomeRato
                            anchors.fill: parent
                            visible: !fx.editarNome
                            hoverEnabled: true
                            cursorShape: Qt.IBeamCursor
                            onClicked: if (fx.grupoAtual) fx.mudarNome(fx.grupoAtual.gid)
                        }
                        Rectangle {   // lápis (a escrever: visto para guardar)
                            id: lapis
                            anchors.right: parent.right
                            anchors.rightMargin: Math.round(5 * fx.u)
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.round(30 * fx.u)
                            height: width
                            radius: width / 2
                            color: fx.editarNome ? fx.realce : (lapisRato.containsMouse ? fx.corPorCima : "transparent")
                            Kirigami.Icon {
                                anchors.centerIn: parent
                                width: Math.round(16 * fx.u)
                                height: width
                                source: fx.editarNome ? "dialog-ok-apply" : "document-edit"
                                isMask: true
                                color: fx.editarNome ? "#ffffff" : fx.corTexto2   // tema:fixo
                            }
                            MouseArea {
                                id: lapisRato
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: fx.editarNome ? fx.acabarNome(true) : (fx.grupoAtual ? fx.mudarNome(fx.grupoAtual.gid) : null)
                            }
                        }
                    }
                    Flickable {
                      id: roloGrupo
                      width: parent.width
                      height: Math.min(grelhaGrupo.height, Math.round(painel.height * (fx.maximizado ? 0.75 : 0.6)))
                      contentWidth: width
                      contentHeight: grelhaGrupo.height
                      clip: true
                      interactive: contentHeight > height
                      boundsBehavior: Flickable.StopAtBounds
                      QQC2.ScrollBar.vertical: QQC2.ScrollBar {
                    id: barraGrupo
                    policy: roloGrupo.contentHeight > roloGrupo.height ? QQC2.ScrollBar.AlwaysOn : QQC2.ScrollBar.AlwaysOff
                    width: Math.round(10 * fx.u)
                    padding: Math.round(2 * fx.u)
                    minimumSize: 0.08
                    background: Rectangle { radius: width / 2; color: fx.corLinha; opacity: barraGrupo.hovered || barraGrupo.pressed ? 1 : 0.6 }
                    contentItem: Rectangle {
                        implicitWidth: Math.round(6 * fx.u)
                        radius: width / 2
                        color: barraGrupo.pressed ? fx.realce : fx.corTexto2
                        opacity: barraGrupo.pressed ? 1 : (barraGrupo.hovered ? 0.85 : 0.55)
                    }
                }
                WheelHandler {   // a roda do rato (e o touchpad) rola a lista
                    target: null
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: (ev) => {
                        const d = ev.pixelDelta.y !== 0 ? ev.pixelDelta.y : ev.angleDelta.y / 120 * fx.celH * 0.9;
                        roloGrupo.contentY = Math.max(0, Math.min(Math.max(0, roloGrupo.contentHeight - roloGrupo.height), roloGrupo.contentY - d));
                        fx.esconderDica(fx.dicaDe);
                    }
                }
                      Grid {
                        id: grelhaGrupo
                        anchors.horizontalCenter: parent.horizontalCenter
                        // maximizado: a pasta usa a largura toda (tantas colunas quantas couberem)
                        columns: fx.maximizado ? Math.max(3, Math.floor((roloGrupo.width - Math.round(12 * fx.u)) / fx.celW)) : 3
                        Repeater {
                            model: fx.grupoAtual ? fx.grupoAtual.apps : []
                            delegate: Mosaico {
                                required property var modelData
                                required property int index
                                item: ({ tipo: "a", id: "a:" + modelData.chave, app: modelData })
                                indice: index
                                podeTirar: true
                                naPasta: true
                                onTirar: if (fx.grupoAtual) fx.tirarDoGrupo(fx.grupoAtual.gid, modelData.chave)
                            }
                        }
                      }
                    }
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: fx.editarNome ? "Escreva o nome e carregue em Enter"
                            : "com o mouse em cima: − tira da pasta · botão direito: mudar de pasta"
                        color: fx.corTexto2
                        font.pixelSize: Math.round(11.5 * fx.u)
                    }
                }
            }
        }
    }

    // aviso curto (ex.: ficou na Dock)
    Rectangle {
        visible: fx.aviso !== ""
        anchors.horizontalCenter: painel.horizontalCenter
        y: painel.y + painel.height - height - Math.round(14 * fx.u)
        z: 300
        width: avisoTxt.implicitWidth + Math.round(28 * fx.u)
        height: Math.round(34 * fx.u)
        radius: height / 2
        color: fx.claro ? "#2b2838" : "#f1eff8"   // tema:fixo
        Text {
            id: avisoTxt
            anchors.centerIn: parent
            text: fx.aviso
            color: fx.claro ? "#ffffff" : "#24222f"   // tema:fixo
            font.pixelSize: Math.round(12.5 * fx.u)
            font.weight: Font.Medium
        }
    }

    // a zona por cima da Dock, enquanto se leva um aplicativo
    Rectangle {
        id: zonaDock
        visible: fx.levando
        z: 290
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Math.round(6 * fx.u)
        width: Math.min(parent.width - Math.round(40 * fx.u), Math.round(900 * fx.u))
        height: Math.max(Math.round(60 * fx.u), parent.height - painel.y - painel.height - Math.round(14 * fx.u))
        radius: Math.round(22 * fx.u)
        color: Qt.rgba(0.48, 0.38, 0.85, fx.sobreDock ? 0.24 : 0.10)   // tema:fixo
        border.width: 2
        border.color: Qt.rgba(0.48, 0.38, 0.85, fx.sobreDock ? 0.95 : 0.45)   // tema:fixo
        Behavior on color { ColorAnimation { duration: 120 } }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.top
            anchors.bottomMargin: Math.round(8 * fx.u)
            width: zonaTxt.implicitWidth + Math.round(26 * fx.u)
            height: Math.round(32 * fx.u)
            radius: height / 2
            color: fx.realce
            Text {
                id: zonaTxt
                anchors.centerIn: parent
                text: fx.levarApp && fx.lp.naDock(fx.levarApp) ? "Já está na Dock"
                    : fx.sobreDock ? "Largue para fixar na Dock" : "Arraste até à Dock para a fixar"
                color: "#ffffff"   // tema:fixo
                font.pixelSize: Math.round(12.5 * fx.u)
                font.weight: Font.DemiBold
            }
        }
    }

    // o ícone que vai na mão
    Kirigami.Icon {
        visible: fx.levando && (!fx.organizar || fx.foraDoPainel)
        z: 295
        width: fx.tam
        height: fx.tam
        x: fx.levarPos.x - width / 2
        y: fx.levarPos.y - height / 2
        scale: fx.sobreDock ? 1.15 : 1.05
        Behavior on scale { NumberAnimation { duration: 120 } }
        source: (fx.levarApp && fx.levarApp.icone) || "application-x-executable"
        fallback: "application-x-executable"
    }

    // o nome (e o que faz) por cima do ícone
    Rectangle {
        id: balao
        property string titulo: ""
        property string texto: ""
        property real cx: 0
        property real base: 0
        visible: false
        z: 280
        width: Math.min(Math.round(260 * fx.u), Math.max(tituloBalao.implicitWidth, textoBalao.implicitWidth) + Math.round(24 * fx.u))
        height: colBalao.implicitHeight + Math.round(16 * fx.u)
        x: Math.max(Math.round(6 * fx.u), Math.min(fx.width - width - Math.round(6 * fx.u), cx - width / 2))
        y: Math.max(Math.round(6 * fx.u), base - height - Math.round(4 * fx.u))
        radius: Math.round(10 * fx.u)
        color: fx.claro ? "#2b2838" : "#f1eff8"   // tema:fixo
        onVisibleChanged: if (visible) { opacity = 0; mostrarBalao.restart(); }
        NumberAnimation { id: mostrarBalao; target: balao; property: "opacity"; to: 1; duration: 120 }
        Column {
            id: colBalao
            anchors.centerIn: parent
            width: parent.width - Math.round(24 * fx.u)
            spacing: Math.round(2 * fx.u)
            Text {
                id: tituloBalao
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: balao.titulo
                color: fx.claro ? "#ffffff" : "#24222f"   // tema:fixo
                font.pixelSize: Math.round(12.5 * fx.u)
                font.weight: Font.DemiBold
            }
            Text {
                id: textoBalao
                visible: text !== ""
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                maximumLineCount: 3
                elide: Text.ElideRight
                text: balao.texto
                color: fx.claro ? Qt.rgba(1, 1, 1, 0.72) : Qt.rgba(0.14, 0.13, 0.18, 0.72)   // tema:fixo
                font.pixelSize: Math.round(11.5 * fx.u)
            }
        }
    }
    Connections {   // rolar a grelha tira o balão (ficava no sítio antigo)
        target: rolo
        function onContentYChanged() { fx.esconderDica(fx.dicaDe); }
    }

    // botão direito num grupo
    QQC2.Menu {
        id: menuGrupo
        property string gid: ""
        QQC2.MenuItem { text: "Abrir"; onTriggered: fx.grupoAberto = menuGrupo.gid }
        QQC2.MenuItem { text: "Mudar o nome…"; icon.name: "document-edit"; onTriggered: fx.mudarNome(menuGrupo.gid) }
        QQC2.MenuItem { text: "Organizar a faixa"; onTriggered: fx.organizar = true }
        QQC2.MenuSeparator {}
        QQC2.MenuItem { text: "Desfazer o grupo"; icon.name: "edit-ungroup"; onTriggered: fx.desfazerGrupo(menuGrupo.gid) }
    }
}
