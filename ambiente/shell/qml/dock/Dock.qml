// Portado do Plasma pelo portar-do-plasma.py (CarinaeOS). Original: /home/claude/orig/plasmoids/org.carinaeos.dock/contents/ui/main.qml
/*
    CarinaeOS — Dock
    Como no macOS: os ícones crescem numa onda suave à volta do rato e sobem
    acima do fundo de vidro, o nome da app aparece por cima, as apps abertas
    têm um ponto, os ícones saltam ao abrir. A estrela (sempre em primeiro) abre o
    Launchpad (ecrã de aplicativos). Lixeira no fim.

    SPDX-License-Identifier: GPL-2.0-or-later
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects

import CarinaeOS.Base
import CarinaeOS.Compat as PlasmaCore
import CarinaeOS.Compat as Kirigami
import CarinaeOS.Compat as TaskManager
import CarinaeOS.Compat as P5Support
import "../barra" as Barra
import "../shell/areas.js" as Areas
import "file:///usr/local/share/carinaeos/comum/tema"

PlasmoidItem {
    id: dock

    preferredRepresentation: fullRepresentation

    // ---- medidas -----------------------------------------------------------
    // Windows 11: medidas fixas como no Windows (barra de 48 px, ícones de 24 px em quadrados de 40)
    readonly property bool win: e.win === true
    readonly property int base: win ? 40 : Plasmoid.configuration.iconSize
    readonly property real zoom: Plasmoid.configuration.zoom
    readonly property int espaco: Math.round(base * (e.espaco !== undefined ? e.espaco : 0.16))
    readonly property int margem: Math.round(base * (e.margem !== undefined ? e.margem : 0.16))        // dentro do vidro
    readonly property int baixo: win ? 0 : Math.round(base * 0.14)         // vidro -> fundo do ecrã
    readonly property real sigma: base * 1.35                    // largura da onda
    readonly property int separador: Math.round(base * 0.5)
    readonly property bool lixeira: !win && Plasmoid.configuration.showTrash
    readonly property int larguraPesquisa: win ? 188 : 0

    readonly property int fixadas: tasksModel.launcherList.length
    // separadores escolhidos pela pessoa (botão direito › Adicionar separador): ficam à direita destes lançadores
    readonly property var separadores: Plasmoid.configuration.separators
    readonly property int largSep: Math.round(base * 0.42)
    readonly property var slotsComSep: {
        const r = [];
        const l = tasksModel.launcherList;
        for (const u of separadores) {
            const i = l.indexOf(u);
            if (i !== -1) r.push(i < meio ? i : i + 1);
        }
        return r;
    }
    function sepAntes(slot: int): int {
        let n = 0;
        for (const s of slotsComSep) if (s < slot) n++;
        return n;
    }
    function temSeparador(lancador: string): bool {
        return lancador !== "" && separadores.indexOf(lancador) !== -1;
    }
    function alternarSeparador(lancador: string): void {
        if (lancador === "") return;
        const l = separadores.slice();
        const i = l.indexOf(lancador);
        if (i === -1) l.push(lancador); else l.splice(i, 1);
        Plasmoid.configuration.separators = l;
    }
    readonly property int meio: 0
    // apps + estrela + [Downloads + lixeira]
    readonly property int slots: tasksModel.count + 1 + (lixeira ? 2 : 0)
    readonly property real larguraRepouso: slots * (base + espaco) + espaco + (lixeira ? separador : 0) + slotsComSep.length * largSep
                                           + (win ? larguraPesquisa + espaco : 0)
    // ampliação: "dentro" (padrão) = só o ícone debaixo do rato cresce um pouco, sem sair da Dock;
    // "onda" = como no macOS, os ícones crescem numa onda e sobem acima do vidro
    // (a "onda" saiu: só existe a ampliação dentro da Dock, e só no modelo com efeito)
    readonly property string ampliacao: "dentro"
    readonly property bool dentro: true
    readonly property real zoomDentro: 1.2
    // espaço reservado para a ampliação (o painel não muda de tamanho)
    readonly property real folga: dentro ? base * (e.afastar || 0) * 2 : base * (zoom - 1) * 2.6
    // largura de cada lugar e altura do ícone (no modo "dentro" o lugar não muda: o ícone cresce no sítio)
    function larguraSlot(s: real): real {
        return base * (dentro ? 1 : s);
    }
    function yIcone(alturaFila: real, h: real, pulo: real): real {
        return dentro ? alturaFila - baixo - margem - base / 2 - h / 2 - pulo
                      : alturaFila - baixo - margem - h - pulo;
    }
    // Hexagonal: os ícones ficam encostados; ao passar o rato, os vizinhos afastam-se do ícone ampliado
    function desvio(slot: int): real {
        const a = e.afastar || 0;
        if (!a || forca < 0.01) {
            return 0;
        }
        const d = (centroRepouso(slot) - ratoX) / base;
        return base * a * forca * Math.tanh(d * 1.6) * Math.exp(-d * d / 40);
    }
    readonly property real alturaPulo: dentro ? margem * 0.7 : base * 0.55

    // a Dock pode ficar em baixo, em cima, à esquerda ou à direita: desenha-se sempre "deitada"
    // dentro de "palco", que roda para o lado certo (e os ícones rodam ao contrário)
    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property real angulo: Plasmoid.location === PlasmaCore.Types.LeftEdge ? 90
        : Plasmoid.location === PlasmaCore.Types.RightEdge ? -90
        : Plasmoid.location === PlasmaCore.Types.TopEdge ? 180 : 0
    readonly property real comprimento: larguraRepouso + folga
    readonly property Item palcoItem: palco
    readonly property int localizacao: Plasmoid.location
    // aparência do separador (Configurações › Dock)
    readonly property color corSeparador: Plasmoid.configuration.separatorColor
    readonly property int grossuraSeparador: Math.max(1, Plasmoid.configuration.separatorWidth)

    Layout.minimumWidth: vertical ? -1 : comprimento
    Layout.preferredWidth: vertical ? -1 : comprimento
    Layout.maximumWidth: vertical ? -1 : comprimento
    Layout.minimumHeight: vertical ? comprimento : -1
    Layout.preferredHeight: vertical ? comprimento : -1
    Layout.maximumHeight: vertical ? comprimento : -1
    Layout.fillHeight: !vertical
    Layout.fillWidth: vertical

    // ---- onda de ampliação -------------------------------------------------
    // calculada nas posições de repouso: o tamanho depende só do rato.
    readonly property real inicioRepouso: (palco.width - larguraRepouso) / 2
    property real ratoAlvo: -10000
    property real ratoX: -10000
    // o rato é seguido com um pequeno atraso: a onda desliza em vez de saltar
    Behavior on ratoX {
        enabled: dock.forca > 0.02
        NumberAnimation { duration: 45; easing.type: Easing.OutQuad }
    }
    // só amplia com o rato sobre a faixa da Dock (não no espaço vazio por cima)
    property bool sobre: false
    property real forca: sobre ? 1 : 0
    Behavior on forca { NumberAnimation { duration: dock.sobre ? 200 : 340; easing.type: Easing.OutCubic } }

    // ---- como no Mac: em repouso o painel tem só a altura do vidro (nada invisível por cima a
    // apanhar cliques, e as janelas maximizadas param na borda de cima dela); ao passar o rato
    // cresce para caber a ampliação, por cima das janelas, e volta a encolher quando o rato sai.
    // O espaço reservado para as janelas é de um painel-espaçador à parte (ver carinaeos-ambiente-inicio).
    readonly property int alturaVidro: baixo + base + margem * 2
    readonly property int alturaRepouso: alturaVidro
    readonly property int alturaAmpliada: Math.ceil(base * (0.62 + zoom)) + 2
    readonly property var painel: palco.Window.window
    // cresce logo que o rato entra; só encolhe quando o rato saiu de vez e a onda já desceu.
    // (sem isto o painel mudava de tamanho debaixo do rato, perdia-o e voltava a crescer: tremia)
    property bool ampliado: false
    onAmpliadoChanged: {
        ajustarPainel();
        enviarForma();
    }
    // no modo fixo a área por cima dos ícones é transparente: assim que o rato sai da zona dos
    // ícones (mesmo sem sair da janela) a Dock volta a aceitar cliques só no vidro.
    onSobreChanged: {
        if (!modoFixo) {
            return;
        }
        if (sobre) {
            ratoEntrou();
        } else {
            encolher.restart();
        }
    }
    Timer {
        id: encolher
        interval: 450
        onTriggered: {
            if ((dock.modoFixo ? dock.sobre : hover.hovered) || dock.forca > 0.03) {
                restart();
            } else {
                dock.ampliado = false;
            }
        }
    }
    function ratoEntrou(): void {
        encolher.stop();
        ampliado = true;
    }
    onAlturaRepousoChanged: ajustarPainel()
    onAlturaAmpliadaChanged: ajustarPainel()
    onDentroChanged: {
        ultimaForma = "";
        ajustarPainel();
    }
    // o painel-espaçador (reserva o espaço das janelas) lê esta altura ao entrar na sessão
    onAlturaVidroChanged: if (Plasmoid.configuration.glassHeight !== alturaVidro) Plasmoid.configuration.glassHeight = alturaVidro
    Component.onCompleted: if (Plasmoid.configuration.glassHeight !== alturaVidro) Plasmoid.configuration.glassHeight = alturaVidro
    onPainelChanged: ajustarPainel()
    function ajustarPainel(): void {
        if (!painel || painel.thickness === undefined) {
            return;
        }
        // modo fixo (X11): o painel fica sempre com a altura da lupa e não muda de tamanho
        // (era isso que engasgava ao entrar e sair); só o vidro aceita cliques em repouso.
        // "dentro": nada sai do vidro, o painel tem sempre só a altura dele
        const t = dentro ? alturaVidro : (modoFixo || ampliado) ? alturaAmpliada : alturaRepouso;
        if (painel.thickness !== t) {
            painel.thickness = t;
        }
        if (modoFixo) {
            formaCliques.restart();
        }
    }

    // ---- cliques só no vidro (X11) -------------------------------------------
    // carinaeos-dock-cliques põe a "forma de entrada" da janela da Dock: em repouso só o vidro
    // apanha o rato; a parte transparente por cima deixa os cliques passar para as janelas de trás.
    // Se não houver X11 (Wayland) ou o programa falhar, a Dock volta a encolher como antes.
    property bool modoFixo: false
    P5Support.DataSource {
        id: cliques
        engine: "executable"
        connectedSources: []
        onNewData: (fonte, dados) => {
            disconnectSource(fonte);
            const ok = (dados["exit code"] || 0) === 0;
            if (fonte.indexOf("--teste") !== -1) {
                dock.modoFixo = ok && (dados["stdout"] || "").trim() === "ok";
                dock.ajustarPainel();
            } else if (!ok && dock.modoFixo) {
                dock.modoFixo = false;      // falhou: volta ao modo antigo
                dock.ajustarPainel();
            }
        }
    }
    Timer {
        interval: 3000
        running: true
        onTriggered: {}    // CarinaeOS: a janela da Dock já é só o vidro
    }
    function pontoNaDock(): point {
        return vidro.mapToGlobal(vidro.width / 2, vidro.height / 2);
    }
    property string ultimaForma: ""
    function enviarForma(): void {
        if (!modoFixo || !painel) {
            return;
        }
        // "dentro": a janela é só o vidro e aceita cliques toda; basta dizê-lo uma vez
        // (antes lançava-se um processo a cada entrada e saída do rato)
        if (dentro && ultimaForma === "tudo") {
            return;
        }
        const c = pontoNaDock();
        let cmd;
        if (ampliado || dentro) {
            cmd = "carinaeos-dock-cliques tudo " + Math.round(c.x) + " " + Math.round(c.y);
        } else {
            const a = vidro.mapToGlobal(0, 0);
            const b = vidro.mapToGlobal(vidro.width, vidro.height);
            const x0 = Math.floor(Math.min(a.x, b.x)), y0 = Math.floor(Math.min(a.y, b.y));
            const x1 = Math.ceil(Math.max(a.x, b.x)), y1 = Math.ceil(Math.max(a.y, b.y));
            cmd = "carinaeos-dock-cliques " + x0 + " " + y0 + " " + (x1 - x0) + " " + (y1 - y0)
                + " " + Math.round(c.x) + " " + Math.round(c.y);
        }
        ultimaForma = (ampliado || dentro) ? "tudo" : "vidro";
        // o mesmo comando duas vezes seguidas seria ignorado pelo DataSource
        cliques.connectSource(cmd + " #" + Date.now());
    }
    Timer {
        // junta várias mudanças (apps a abrir, tamanho, ecrã) num único pedido
        id: formaCliques
        interval: 120
        onTriggered: dock.enviarForma()
    }
    onLarguraRepousoChanged: if (modoFixo) formaCliques.restart()
    onWidthChanged: if (modoFixo) formaCliques.restart()
    onHeightChanged: if (modoFixo) formaCliques.restart()

    function centroRepouso(slot: int): real {
        let x = espaco + slot * (base + espaco) + base / 2 + sepAntes(slot) * largSep;
        if (lixeira && slot >= slots - 2) {
            x += separador;
        }
        return x;
    }

    function escala(slot: int): real {
        return 1;       // a lupa saiu: cada modelo tem a sua animação (Efeito.qml)
        if (!e.efeito) {
            return 1;
        }
        if (dentro) {
            // "planalto": o ícone debaixo do rato cresce quase todo, os vizinhos não
            const q = (ratoX - centroRepouso(slot)) / (base * 0.75);
            if (Math.abs(q) > 2) {
                return 1;
            }
            return 1 + (zoomDentro - 1) * forca * Math.exp(-Math.pow(q, 6));
        }
        const d = (ratoX - centroRepouso(slot)) / sigma;
        if (Math.abs(d) > 3) {
            return 1;
        }
        return 1 + (zoom - 1) * forca * Math.exp(-d * d);
    }

    // ---- modelo de tarefas (o mesmo do gestor de tarefas do Plasma) ---------
    TaskManager.ActivityInfo { id: activityInfo }

    readonly property TaskManager.TasksModel modelo: tasksModel

    TaskManager.TasksModel {
        id: tasksModel

        screenGeometry: Plasmoid.containment.screenGeometry
        activity: activityInfo.currentActivity
        filterByActivity: true
        groupMode: TaskManager.TasksModel.GroupApplications
        sortMode: TaskManager.TasksModel.SortManual
        launchInPlace: true
        separateLaunchers: true
        hideActivatedLaunchers: true

        // os apps fixados: os da área de trabalho, se ela tiver os seus; senão os de sempre
        onLauncherListChanged: dock.guardarLancadores(launcherList)
        Component.onCompleted: launcherList = dock.lancadoresDaArea()
    }

    // Tudo pela área que a Aurora diz estar à vista AGORA (Sistema.area) e pelo que está no ficheiro AGORA: ao
    // mudar de área os bindings não se atualizam todos ao mesmo tempo, e a Dock de uma área chegou a ser
    // gravada por cima da de outra.
    readonly property bool areaComDockPropria: { Sistema.shell; return temDockPropria(areaAtual); }
    property bool aplicandoLancadores: false
    function temDockPropria(n) { return n > 0 && Array.isArray(Areas.da(Sistema, n).launchers); }
    function lancadoresDaArea() {
        const n = Sistema.area;
        return temDockPropria(n) ? Areas.da(Sistema, n).launchers : Plasmoid.configuration.launchers;
    }
    function guardarLancadores(l) {
        if (aplicandoLancadores) return;        // fomos nós a trocar a lista (mudança de área): não é para gravar
        const n = Sistema.area;
        if (n === 0) {                          // a área 1: a Dock das Configurações
            if (l.toString() !== Plasmoid.configuration.launchers.toString()) Plasmoid.configuration.launchers = l;
            return;
        }
        // as outras áreas: o que se fixa ou tira aqui fica só aqui (uma área que seguia a principal
        // passa a ter a sua lista, a partir deste momento)
        if (!temDockPropria(n) || l.toString() !== Areas.da(Sistema, n).launchers.toString()) {
            const copia = Array.from(l);
            Areas.mudar(Sistema, n, function (a) { a.launchers = copia; });
        }
    }
    // os apps fixados na Dock de uma área (para o "Enviar para a Dock" do Launchpad)
    function nomeArea(n) { return Areas.nome(Sistema, n); }
    function lancadoresDe(n) {
        return temDockPropria(n) ? Array.from(Areas.da(Sistema, n).launchers) : Array.from(Plasmoid.configuration.launchers);
    }
    // põe (ou tira) um app da Dock de uma área, só dessa
    function alternarNaArea(n, url, chaveDe) {
        if (n === Sistema.area) {               // a Dock que se está a ver: pelo modelo (como arrastar/fixar)
            const l = tasksModel.launcherList;
            for (let i = 0; i < l.length; ++i)
                if (chaveDe(l[i]) === chaveDe(url)) { tasksModel.requestRemoveLauncher(l[i]); return; }
            tasksModel.requestAddLauncher(url);
            return;
        }
        const l = lancadoresDe(n);
        const i = l.findIndex(function (x) { return chaveDe(x) === chaveDe(url); });
        if (i !== -1) l.splice(i, 1); else l.push(url);
        if (n === 0) Plasmoid.configuration.launchers = l;
        else Areas.mudar(Sistema, n, function (a) { a.launchers = l; });
    }
    function aplicarLancadores() {
        const l = lancadoresDaArea();
        if (tasksModel.launcherList.toString() === l.toString()) return;
        aplicandoLancadores = true;
        tasksModel.launcherList = l;
        aplicandoLancadores = false;
    }
    // depois (Qt.callLater): estes mudam a meio do cálculo da largura da Dock, e trocar a lista ali dentro
    // dava o aviso "Binding loop detected for property slots"
    onAreaAtualChanged: Qt.callLater(dock.aplicarLancadores)
    onAreaComDockPropriaChanged: Qt.callLater(dock.aplicarLancadores)
    onCfgAreaChanged: {
        Qt.callLater(dock.aplicarLancadores);
        Qt.callLater(() => console.log("Dock: área", areaAtual + 1, "modelo", estilo, areaComDockPropria ? "apps só desta área" : "apps de sempre"));
    }

    Connections {
        target: Plasmoid.configuration
        function onLaunchersChanged(): void {
            if (!dock.areaComDockPropria) dock.aplicarLancadores();
        }
    }

    // ---- estilos da Dock (escolhidos no Supernova) -----------------------------
    // inspirados nos temas do "Windows 11 Taskbar Styler" do Windhawk e no macOS
    property string estiloGeral: "lotus"      // padrão do CarinaeOS: o visual Lótus (os outros ficam no Supernova)
    // cada área de trabalho pode ter o seu modelo (Windows+↓ › janela da área)
    readonly property int areaAtual: Sistema.area
    // a área 1 é a principal: usa sempre a Dock das Configurações
    readonly property var cfgArea: { Sistema.shell; return areaAtual > 0 ? Areas.da(Sistema, areaAtual) : ({}); }
    readonly property string estilo: cfgArea.estilo ? cfgArea.estilo : estiloGeral
    property bool rodaVolume: true          // roda do rato sobre a Dock muda o volume
    property int passoVolume: 5
    property string cliqueMeio: "nova"      // "nova" janela ou "fechar"
    // três modelos (os antigos caem no "fluent"):
    //   fluent  — escura; o ícone cresce um pouco e salta ao abrir (com efeito)
    //   simples — igual, sem efeitos: só o quadrado que acende debaixo do mouse
    //   icones  — sem fundo, só os ícones, com o mesmo quadrado ao passar o mouse
    readonly property var estilos: ({
        // Padrão: escura; holofote que desliza de ícone em ícone e o ícone sobe
        fluent:  { c1: Tema.rgba(0.10, 0.10, 0.13, 0.84), c2: Tema.rgba(0.07, 0.07, 0.10, 0.88), borda: Tema.rgba(1, 1, 1, 0.10), raio: 0.26, sombra: 0.25,
                   item: "tile", ind: "barra", efeito: true, anim: "luz" },
        // Sem efeitos: só o quadrado que acende
        simples: { c1: Tema.rgba(0.10, 0.10, 0.13, 0.84), c2: Tema.rgba(0.07, 0.07, 0.10, 0.88), borda: Tema.rgba(1, 1, 1, 0.10), raio: 0.26, sombra: 0.25,
                   item: "tile", ind: "barra", efeito: false, anim: "nenhuma" },
        // Só ícones: sem fundo; ondas como um sonar
        icones:  { c1: "transparent", c2: "transparent", borda: "transparent", raio: 0, sombra: 0, fundo: "nenhum",
                   item: "tile", ind: "barra", margem: 0.2, efeito: true, anim: "onda" },
        // Órbita: escura com um toque azul-esverdeado (as cores do logo); anel a girar à volta do ícone
        orbita:  { c1: Tema.rgba(0.09, 0.08, 0.17, 0.86), c2: Tema.rgba(0.05, 0.05, 0.11, 0.90), borda: Tema.rgba(0.31, 0.78, 0.86, 0.22), raio: 0.5, sombra: 0.25,
                   item: "tile", ind: "ponto", efeito: true, anim: "orbita" },
        // Vidro: translúcido, com brilho em cima; o ícone inclina-se para o mouse
        glass:   { c1: Tema.rgba(1, 1, 1, 0.12), c2: Tema.rgba(1, 1, 1, 0.03), borda: Tema.rgba(1, 1, 1, 0.45),
                   raio: 0.42, sombra: 0.14, item: "tile", ind: "barra", efeito: true, brilho: true, anim: "inclinar" },
        // Windows 11: barra a toda a largura, ícones ao centro com o Iniciar e a Pesquisa, relógio à direita
        windows: { c1: Tema.rgba(0.125, 0.125, 0.125, 0.86), c2: Tema.rgba(0.11, 0.11, 0.11, 0.90), borda: "transparent",
                   raio: 0, sombra: 0, item: "tile", ind: "linha", efeito: true, total: true, win: true, anim: "windows",
                   espaco: 0.1, margem: 0.1, icone: 0.6 },
        // GNOME: pílula, mais transparente, ponto por baixo da app aberta
        gnome:   { c1: Tema.rgba(0.10, 0.10, 0.12, 0.52), c2: Tema.rgba(0.10, 0.10, 0.12, 0.60), borda: Tema.rgba(1, 1, 1, 0.08),
                   raio: 0.5, sombra: 0.10, item: "tile", ind: "ponto", efeito: true, anim: "onda" },
        // Lótus: vidro claro e leve (como a barra de cima), ponto lilás por baixo da app aberta
        lotus:   { c1: Qt.rgba(0.95, 0.95, 0.99, 0.72), c2: Qt.rgba(0.92, 0.92, 0.98, 0.78), borda: Qt.rgba(1, 1, 1, 0.9),  // tema:fixo
                   raio: 0.34, sombra: 0.08, item: "tile", ind: "ponto", efeito: true, anim: "luz",  // tema:fixo
                   corInd: "#7c4dff", corInd2: Qt.rgba(0.49, 0.30, 1, 0.45),  // tema:fixo
                   corLuz: Qt.rgba(0.62, 0.48, 1, 0.50), corLinha: "#9b7bff" },  // tema:fixo
        // Lótus no modo escuro: o mesmo desenho em vidro escuro
        lotusEscuro: { c1: Qt.rgba(0.10, 0.095, 0.14, 0.62), c2: Qt.rgba(0.07, 0.065, 0.11, 0.70), borda: Qt.rgba(1, 1, 1, 0.10),  // tema:fixo
                   raio: 0.34, sombra: 0.16, item: "tile", ind: "ponto", efeito: true, anim: "luz",  // tema:fixo
                   corInd: "#b39bff", corInd2: Qt.rgba(0.70, 0.60, 1, 0.45),  // tema:fixo
                   corLuz: Qt.rgba(0.62, 0.48, 1, 0.50), corLinha: "#9b7bff" }  // tema:fixo
    })
    property bool semEfeitos: false        // sem zoom, sem sombra, sem salto
    // modo claro / escuro (carinae-tema): o modelo Lótus troca sozinho para o vidro escuro
    property bool escuro: false
    Timer {
        interval: 2000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: {
            const t = /tema\s*=\s*escuro/.test(Sistema.lerTexto(Sistema.casa + "/.config/carinaeos/aparencia.conf"));
            if (t !== dock.escuro) dock.escuro = t;
        }
    }
    readonly property var e: {
        const base = estilos[estilo === "lotus" && escuro ? "lotusEscuro" : estilo] || estilos.fluent;
        return semEfeitos ? Object.assign({}, base, { efeito: false, sombra: 0 }) : base;
    }
    // a animação ao passar o mouse: a do modelo, ou a escolhida à parte nas Configurações
    property string animacaoEscolhida: ""
    readonly property var animacoesValidas: ["luz", "orbita", "onda", "inclinar", "nenhuma"]
    readonly property string animacao: semEfeitos ? (win ? "windows" : "nenhuma")
        : win ? "windows"
        : (animacoesValidas.indexOf(animacaoEscolhida) !== -1 ? animacaoEscolhida : (e.anim || "nenhuma"))

    // ---- holofote (animação "luz"): desliza para o ícone debaixo do mouse ------------------------
    property Item foco: null
    property real focoX: 0
    function focar(item: Item, sim: bool): void {
        if (sim) {
            largar.stop();
            foco = item;
            focoX = item.mapToItem(palco, item.width / 2, 0).x;
        } else if (foco === item) {
            largar.restart();
        }
    }
    Timer { id: largar; interval: 140; onTriggered: dock.foco = null }

    // ---- definições vindas do Supernova -------------------------------------
    // o Supernova escreve ~/.config/carinaeos-dock.json; a Dock lê-o e aplica.
    property string ultimaConfig: ""
    P5Support.DataSource {
        id: leitor
        engine: "executable"
        connectedSources: []
        onNewData: (fonte, dados) => {
            disconnectSource(fonte);
            const txt = (dados["stdout"] || "").trim();
            const partes = txt.split("\n===FILA===\n");
            const fila = (partes[1] || "").split("\n").filter(l => l.trim() !== "");
            for (const url of fila) {
                if (tasksModel.launcherPosition(url) === -1) tasksModel.requestAddLauncher(url);
            }
            const cfg = (partes[0] || "").replace("===FILA===", "").trim();
            if (!cfg || cfg === dock.ultimaConfig) return;
            dock.ultimaConfig = cfg;
            try {
                const c = JSON.parse(cfg);
                const conf = Plasmoid.configuration;
                if (c.iconSize !== undefined && conf.iconSize !== c.iconSize) conf.iconSize = c.iconSize;
                if (c.zoom !== undefined && Math.abs(conf.zoom - c.zoom) > 0.001) conf.zoom = c.zoom;
                if (c.bounce !== undefined && conf.bounce !== c.bounce) conf.bounce = c.bounce;
                if (c.showTrash !== undefined && conf.showTrash !== c.showTrash) conf.showTrash = c.showTrash;
                if (c.estilo !== undefined) dock.estiloGeral = c.estilo;
                if (c.semEfeitos !== undefined) dock.semEfeitos = c.semEfeitos;
                if (c.rodaVolume !== undefined) dock.rodaVolume = c.rodaVolume;
                if (c.passoVolume !== undefined) dock.passoVolume = c.passoVolume;
                if (c.cliqueMeio !== undefined) dock.cliqueMeio = c.cliqueMeio;
                dock.animacaoEscolhida = c.animacao || "";
                if (c.separatorWidth !== undefined && conf.separatorWidth !== c.separatorWidth) conf.separatorWidth = c.separatorWidth;
                if (c.separatorColor !== undefined && conf.separatorColor !== c.separatorColor) conf.separatorColor = c.separatorColor;
            } catch (e) {
                console.warn("carinaeos-dock.json inválido:", e);
            }
        }
    }
    // 1,5 s: só o ficheiro de configuração (é minúsculo) -> mudar de estilo é quase imediato
    Timer {
        interval: 1500
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: leitor.connectSource("cat \"$HOME/.config/carinaeos-dock.json\" 2>/dev/null; true")
    }
    // 30 s: a fila de "Adicionar à Dock" (mexe em ficheiros e arranca processos)
    Timer {
        interval: 30000
        running: !dock.ampliado
        repeat: true
        onTriggered: leitor.connectSource("echo; echo ===FILA===; "
            + "f=\"$HOME/.cache/carinaeos/dock-adicionar\"; [ -s \"$f\" ] && { cat \"$f\"; rm -f \"$f\"; }; true")
    }

    // ---- Launchpad: estrela da Dock e tecla Meta ----------------------------
    Lancador {
        id: lancador
        dock: dock
        visualParent: estrela
    }
    function abrirMenu(): void {
        lancador.toggle();
    }
    // a beira direita do ecrã (Configurações › Dock): só abre, nunca fecha
    function abrirFaixa(): void {
        if (!lancador.visible) lancador.toggle();
    }
    Connections {
        target: Plasmoid
        function onActivated(): void {
            lancador.toggle();
        }
    }

    // cadeado: aplicativos trancados com senha (carinaeos-cadeado)
    property var trancados: []
    P5Support.DataSource {
        id: lerTrancados
        engine: "executable"
        connectedSources: []
        onNewData: (f, d) => {
            disconnectSource(f);
            try { dock.trancados = JSON.parse((d["stdout"] || "").trim()).apps || []; } catch (e) {}
        }
    }
    P5Support.DataSource { id: cadeadoDock; engine: "executable"; connectedSources: []; onNewData: (f) => { disconnectSource(f); dock.lerCadeado(); } }
    function lerCadeado(): void {
        lerTrancados.connectSource("carinaeos-cadeado estado #" + Date.now());
    }
    // forçar o encerramento de um aplicativo travado (menu do botão direito)
    P5Support.DataSource {
        id: encerrador
        engine: "executable"
        connectedSources: []
        onNewData: (fonte, dados) => disconnectSource(fonte)
    }
    function forcarEncerramento(pid: int, appId: string): void {
        encerrador.connectSource("carinaeos-encerrar --pid " + Math.max(0, pid || 0) + " --app '" + String(appId || "").replace(/[^A-Za-z0-9._-]/g, "") + "' #" + Date.now());
    }

    function alternarTranca(appId: string): void {
        if (appId === "") return;
        const acao = trancados.indexOf(appId) !== -1 ? "destrancar-app" : "trancar-app";
        cadeadoDock.connectSource("carinaeos-cadeado " + acao + " '" + appId.replace(/'/g, "") + "' #" + Date.now());
    }

    Item {
    id: palco
    width: dock.vertical ? dock.height : dock.width
    height: dock.vertical ? dock.width : dock.height
    anchors.centerIn: parent
    rotation: dock.angulo

    HoverHandler {
        id: hover
        onHoveredChanged: {
            if (hovered) {
                dock.ratoEntrou();
            } else {
                dock.sobre = false;
                encolher.restart();
            }
        }
        onPointChanged: {
            if (hovered) {
                const topo = palco.height - dock.baixo - dock.margem * 2 - dock.base * (1 + (dock.zoom - 1) * dock.forca) - dock.margem;
                dock.sobre = point.position.y >= topo;
                const x = point.position.x - dock.inicioRepouso;
                if (dock.forca < 0.02) {
                    dock.ratoX = x;     // entrada: começa logo no sítio certo
                }
                dock.ratoAlvo = x;
                dock.ratoX = x;
            }
        }
    }

    // ---- halo difuso (Liquid Glass) -------------------------------------------
    Item {
        id: halo
        visible: false
        anchors.horizontalCenter: vidro.horizontalCenter
        anchors.verticalCenter: vidro.verticalCenter
        width: vidro.width + 28
        height: vidro.height + 28
        Rectangle {
            id: haloForma
            anchors.fill: parent
            radius: width / 2
            color: Tema.rgba(1, 1, 1, 0.16)
            layer.enabled: true
        }
        MultiEffect {
            anchors.fill: parent
            source: haloForma
            blurEnabled: true
            blur: 1.0
            blurMax: 48
            opacity: 0.85
        }
    }

    // ---- vidro por baixo dos ícones -------------------------------------------
    Rectangle {
        id: vidro
        visible: dock.e.fundo !== "nenhum"
        anchors.horizontalCenter: fila.horizontalCenter
        anchors.bottom: parent.bottom
        readonly property bool total: dock.e.total === true
        anchors.bottomMargin: total ? 0 : dock.baixo
        width: total ? parent.width : fila.width + dock.espaco
        height: dock.base + dock.margem * 2
        radius: total ? 0 : Math.round(height * dock.e.raio)
        gradient: Gradient {
            GradientStop { position: 0; color: dock.e.c1 }
            GradientStop { position: 1; color: dock.e.c2 }
        }
        border.color: dock.e.borda
        border.width: total ? 0 : 1
        Rectangle {     // a barra a toda a largura tem só uma linha fina em cima (como no Windows 11)
            visible: vidro.total
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
            height: 1
            color: Tema.rgba(1, 1, 1, 0.08)
        }
        Rectangle {     // sombra suave por baixo do vidro
            z: -1
            anchors.fill: parent
            anchors.topMargin: 2
            anchors.bottomMargin: -2
            radius: parent.radius
            color: Tema.rgba(0, 0, 0, dock.e.sombra)
        }
        Rectangle {     // brilho de vidro (só no estilo glass)
            visible: dock.e.brilho === true
            anchors.fill: parent
            anchors.margins: 1
            radius: parent.radius - 1
            gradient: Gradient {
                GradientStop { position: 0;    color: Tema.rgba(1, 1, 1, 0.16) }
                GradientStop { position: 0.45; color: Tema.rgba(1, 1, 1, 0.02) }
                GradientStop { position: 1;    color: Tema.rgba(1, 1, 1, 0.00) }
            }
        }
    }

    // ---- arrastar para a Dock: aplicativos (.desktop), pastas ou arquivos -------
    P5Support.DataSource {
        id: ajudante
        engine: "executable"
        connectedSources: []
        onNewData: (fonte, dados) => {
            disconnectSource(fonte);
            for (const l of (dados["stdout"] || "").split("\n")) {
                const url = l.trim();
                if (url !== "" && tasksModel.launcherPosition(url) === -1) tasksModel.requestAddLauncher(url);
            }
        }
    }
    function citar(t: string): string {
        return "'" + t.replace(/'/g, "'\\''") + "'";
    }
    DropArea {
        id: soltar
        anchors.fill: vidro
        anchors.topMargin: -dock.base
        keys: ["text/uri-list"]
        onDropped: (d) => {
            if (!d.hasUrls) return;
            const caminhos = [];
            for (const u of d.urls) {
                const s = u.toString();
                if (s.endsWith(".desktop")) {
                    tasksModel.requestAddLauncher(s);
                } else if (s.startsWith("file://")) {
                    caminhos.push(dock.citar(decodeURIComponent(s.substring(7))));
                }
            }
            if (caminhos.length) ajudante.connectSource("carinaeos-dock-adicionar --imprimir " + caminhos.join(" "));
            d.accept(Qt.CopyAction);
        }
    }
    Rectangle {
        anchors.fill: vidro
        radius: vidro.radius
        visible: soltar.containsDrag
        color: Tema.rgba(1, 0.7, 0.43, 0.18)
        border.color: Tema.c("#ffb46e"); border.width: 2
    }

    // roda do rato sobre a Dock: volume (como o mod "Taskbar Volume Control" do Windhawk)
    P5Support.DataSource { id: som; engine: "executable"; connectedSources: []; onNewData: (f) => disconnectSource(f) }
    WheelHandler {
        enabled: dock.rodaVolume
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: (ev) => {
            const sobe = ev.angleDelta.y > 0;
            som.connectSource("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ " + dock.passoVolume + "%" + (sobe ? "+" : "-") + " #" + Date.now());
        }
    }
    Item {
        id: _fimVidro
        visible: false
    }

    // ---- holofote: um brilho por baixo do ícone que desliza de um para o outro ------------------
    Item {
        id: holofote
        readonly property bool ligado: dock.animacao === "luz"
        visible: ligado && opacity > 0.01
        opacity: ligado && dock.foco ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 260 } }
        width: dock.base * 1.6; height: dock.base * 1.25
        y: palco.height - dock.baixo - dock.margem - dock.base / 2 - height / 2
        x: dock.focoX - width / 2
        Behavior on x { enabled: holofote.opacity > 0.05; SpringAnimation { spring: 3.2; damping: 0.28; epsilon: 0.3 } }
        Rectangle {
            id: brilhoHolofote
            anchors.centerIn: parent
            width: parent.width * 0.7; height: parent.height * 0.62
            radius: height / 2
            color: dock.e.corLuz !== undefined ? dock.e.corLuz : Tema.rgba(1, 0.71, 0.43, 0.55)
            visible: false
            layer.enabled: true
        }
        MultiEffect {
            anchors.fill: brilhoHolofote
            anchors.margins: -dock.base * 0.35
            source: brilhoHolofote
            blurEnabled: true; blur: 1.0; blurMax: 40
            opacity: 0.85
        }
        Rectangle {     // a linha de luz no fundo do vidro
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height / 2 + dock.base / 2 + dock.margem * 0.55
            width: dock.base * 0.62; height: Math.max(2, dock.base * 0.05); radius: height / 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Tema.rgba(1, 0.71, 0.43, 0) }
                GradientStop { position: 0.5; color: dock.e.corLinha !== undefined ? dock.e.corLinha : Tema.c("#ffd2a0") }
                GradientStop { position: 1; color: Tema.rgba(1, 0.71, 0.43, 0) }
            }
        }
    }

    Row {
        id: fila
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        height: parent.height
        spacing: dock.espaco
        leftPadding: dock.espaco / 2
        rightPadding: dock.espaco / 2

        // estrela do Launchpad, no meio
        Item {
            id: estrela
            readonly property real s: dock.escala(dock.meio)
            property real pulo: 0
            width: dock.larguraSlot(s)
            height: fila.height

            Item {      // os ícones desenham-se uma vez no tamanho máximo e só mudam de escala (sem redesenhar a cada movimento do rato)
                id: estrelaIcone
                rotation: -dock.angulo
                transform: estrelaEfeito.transformacoes
                width: dock.base * estrela.s
                height: width
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.horizontalCenterOffset: dock.desvio(dock.meio)
                y: dock.yIcone(parent.height, height, estrela.pulo)
                Kirigami.Icon {
                    source: "carinaeos-estrela"
                    active: estrelaRato.containsMouse
                    width: Math.round(dock.base * Math.max(1, dock.dentro ? dock.zoomDentro : dock.zoom))
                    height: width
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: parent.height * (1 - (dock.e.icone || 1)) / 2
                    transformOrigin: Item.Bottom
                    scale: parent.width / width * (dock.e.icone || 1)
                    smooth: true
                }
            }
            FundoIcone { dock: dock; alvo: estrelaIcone; ativo: estrelaRato.containsMouse; pressionado: estrelaRato.pressed }
            Efeito {
                id: estrelaEfeito
                ponto: estrelaRato.containsMouse ? estrelaRato.mapToItem(estrelaIcone, estrelaRato.mouseX, estrelaRato.mouseY) : Qt.point(-1, -1)
                dock: dock; alvo: estrelaIcone
                ativo: estrelaRato.containsMouse; pressionado: estrelaRato.pressed
                onAtivoChanged: dock.focar(estrelaIcone, ativo)
            }
            Rotulo {
                alvo: estrelaIcone
                texto: "Aplicativos"
                mostrar: estrelaRato.containsMouse
                dock: dock
            }
            MouseArea {
                id: estrelaRato
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: dock.baixo + dock.margem * 2 + estrelaIcone.height
                hoverEnabled: true
                onClicked: dock.abrirMenu()
            }
        }

        // Windows 11: a caixa "Pesquisar" logo a seguir ao Iniciar (abre o Comando, como o Ctrl+Espaço)
        Item {
            visible: dock.win
            width: visible ? dock.larguraPesquisa : 0
            height: fila.height
            Rectangle {
                anchors.verticalCenter: parent.bottom
                anchors.verticalCenterOffset: -(dock.margem + dock.base / 2)
                width: parent.width; height: 32; radius: 16
                color: pesquisaRato.pressed ? Tema.rgba(1, 1, 1, 0.05) : Tema.rgba(1, 1, 1, pesquisaRato.containsMouse ? 0.10 : 0.065)
                border.width: 1
                border.color: Tema.rgba(1, 1, 1, 0.07)
                IconeBranco {
                    id: lupa
                    nome: "search"
                    anchors.verticalCenter: parent.verticalCenter
                    x: 14
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: lupa.right; anchors.leftMargin: 10
                    text: "Pesquisar"
                    color: Tema.rgba(1, 1, 1, 0.72)
                    font.pixelSize: 13
                }
                // a mesma pesquisa do Ctrl+Espaço (o Comando); se não houver, abre o Launchpad
                MouseArea { id: pesquisaRato; anchors.fill: parent; hoverEnabled: true
                            onClicked: Sistema.executar("command -v carinaeos-comando >/dev/null && carinaeos-comando || aurora --enviar lancador") }
            }
        }

        // segunda metade das apps (e as abertas que não estão fixadas)
        Repeater {
            model: tasksModel
            delegate: Tarefa {
                dock: dock
                parte: 1
            }
        }

        // separador + lixeira
        Item {
            visible: dock.lixeira
            width: dock.separador - dock.espaco
            height: fila.height
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: dock.baixo + dock.margem * 1.3
                width: dock.grossuraSeparador
                height: dock.base * 0.8
                radius: width / 2
                color: dock.corSeparador
            }
        }
        Pilha {
            visible: dock.lixeira
            dock: dock
            slot: dock.slots - 2
        }
        Item {
            id: lixo
            visible: dock.lixeira
            readonly property real s: dock.escala(dock.slots - 1)
            width: dock.larguraSlot(s)
            height: fila.height
            Item {      // os ícones desenham-se uma vez no tamanho máximo e só mudam de escala (sem redesenhar a cada movimento do rato)
                id: lixoIcone
                rotation: -dock.angulo
                transform: lixoEfeito.transformacoes
                width: dock.base * lixo.s
                height: width
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.horizontalCenterOffset: dock.desvio(dock.slots - 1)
                y: dock.yIcone(parent.height, height, 0)
                Kirigami.Icon {
                    source: "user-trash"
                    active: lixoRato.containsMouse
                    width: Math.round(dock.base * Math.max(1, dock.dentro ? dock.zoomDentro : dock.zoom))
                    height: width
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: parent.height * (1 - (dock.e.icone || 1)) / 2
                    transformOrigin: Item.Bottom
                    scale: parent.width / width * (dock.e.icone || 1)
                    smooth: true
                }
            }
            FundoIcone { dock: dock; alvo: lixoIcone; ativo: lixoRato.containsMouse; pressionado: lixoRato.pressed }
            Efeito {
                id: lixoEfeito
                ponto: lixoRato.containsMouse ? lixoRato.mapToItem(lixoIcone, lixoRato.mouseX, lixoRato.mouseY) : Qt.point(-1, -1)
                dock: dock; alvo: lixoIcone
                ativo: lixoRato.containsMouse; pressionado: lixoRato.pressed
                onAtivoChanged: dock.focar(lixoIcone, ativo)
            }
            Rotulo {
                alvo: lixoIcone
                texto: "Lixeira"
                mostrar: lixoRato.containsMouse
                dock: dock
            }
            MouseArea {
                id: lixoRato
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: dock.baixo + dock.margem * 2 + lixoIcone.height
                hoverEnabled: true
                // a Lixeira abre nos Arquivos (o "trash:/" não tinha quem o abrisse sem o Dolphin)
                onClicked: Sistema.executar("mkdir -p \"$HOME/.local/share/Trash/files\"; exec carinaeos-arquivos \"$HOME/.local/share/Trash/files\"")
            }
        }
    }

    // ---- Windows 11 sem a barra de cima: em que área de trabalho se está, à esquerda ----
    Barra.IndicadorAreas {
        visible: dock.win && (Sistema.shell || {}).barraCima === false && Sistema.numAreas > 1
        anchors.left: parent.left
        anchors.leftMargin: 14
        anchors.bottom: parent.bottom
        altura: dock.alturaVidro
    }

    // ---- Windows 11: bandeja à direita (ícones, relógio, notificações, mostrar a área de trabalho) ----
    Row {
        id: bandeja
        visible: dock.win
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: dock.alturaVidro
        spacing: 2
        property date agora: new Date()
        Timer { interval: 5000; running: bandeja.visible; repeat: true; triggeredOnStart: true; onTriggered: bandeja.agora = new Date() }

        // ---- rede e volume (nmcli e wpctl, como a barra de cima) ----
        property string redeTipo: ""          // "cabo", "wifi" ou ""
        property string redeNome: ""
        property bool redeLigada: false
        readonly property string textoRede: !redeLigada ? "Sem ligação à internet"
                                          : redeTipo === "wifi" ? "Wi-Fi: " + redeNome : "Rede com cabo" + (redeNome ? ": " + redeNome : "")
        property real volume: 0.5
        property bool mudo: false
        function lerRede() {
            Sistema.correr("LC_ALL=C nmcli -t -f TYPE,STATE,CONNECTION device 2>/dev/null", function (s) {
                let tipo = "", nome = "";
                for (const l of String(s || "").split("\n")) {
                    const c = l.split(":");
                    if (c[1] !== "connected") continue;
                    if (c[0] === "ethernet" && tipo === "") { tipo = "cabo"; nome = c.slice(2).join(":"); }
                    else if (c[0] === "wifi" && tipo !== "cabo") { tipo = "wifi"; nome = c.slice(2).join(":"); }
                }
                bandeja.redeTipo = tipo; bandeja.redeNome = nome; bandeja.redeLigada = tipo !== "";
            });
        }
        function lerSom() {
            Sistema.correr("wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null", function (s) {
                const m = String(s || "").match(/Volume:\s*([\d.]+)/);
                if (m) bandeja.volume = parseFloat(m[1]);
                bandeja.mudo = String(s || "").indexOf("MUTED") !== -1;
            });
        }
        function mudarVolume(cima) {
            Sistema.correr("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ " + dock.passoVolume + "%" + (cima ? "+" : "-"), function () { bandeja.lerSom() });
        }
        Timer { interval: 3000; running: bandeja.visible; repeat: true; triggeredOnStart: true; onTriggered: bandeja.lerSom() }
        Timer { interval: 10000; running: bandeja.visible; repeat: true; triggeredOnStart: true; onTriggered: bandeja.lerRede() }

        function ha(hora) {
            const m = Math.floor((Date.now() - hora) / 60000);
            return m < 1 ? "agora" : m < 60 ? "há " + m + " min" : m < 1440 ? "há " + Math.floor(m / 60) + " h" : Qt.formatDate(new Date(hora), "d/M");
        }
        // ---- notificações: as que chegaram depois da última vez que se abriu o sino ----
        property real vistoAte: Date.now()
        readonly property int avisosNovos: Notificacoes.historico.filter(function (n) { return n.hora > bandeja.vistoAte }).length

        // sem a barra de cima (Configurações › Dock), o leitor de música passa para aqui
        readonly property bool semBarraCima: (Sistema.shell || {}).barraCima === false

        // a música a tocar (o Pulsar da barra de cima), só quando a barra de cima está desligada
        Item {
            visible: bandeja.semBarraCima && musica.ativo
            width: visible ? musica.Layout.minimumWidth : 0
            height: bandeja.height
            Barra.Pulsar {
                id: musica
                anchors.fill: parent
                anchors.topMargin: 6
                anchors.bottomMargin: 6
                localizacao: 4          // os controlos abrem para cima
            }
        }
        // ^ : os programas abertos e os que estão em segundo plano (Claude, Discord, KDE Connect…)
        BotaoBandeja {
            id: botaoOcultos
            largura: 32
            dica: "Programas abertos e em segundo plano"
            aceso: popOcultos.visible
            IconeBranco { anchors.centerIn: parent; nome: "go-up"; rotation: popOcultos.visible ? 180 : 0 }
            onClicado: popOcultos.visible = !popOcultos.visible
        }
        // rede + volume: o estado de verdade; clique = os ajustes rápidos (rede, Bluetooth, som, brilho…)
        BotaoBandeja {
            id: botaoAjustes
            largura: 70
            dica: bandeja.textoRede + "\n" + (bandeja.mudo ? "Som desligado" : "Volume " + Math.round(bandeja.volume * 100) + "%")
            aceso: ajustes.aberto
            Row {
                anchors.centerIn: parent
                spacing: 12
                IconeRede { anchors.verticalCenter: parent.verticalCenter; tipo: bandeja.redeTipo; ligado: bandeja.redeLigada }
                IconeBranco {
                    anchors.verticalCenter: parent.verticalCenter
                    nome: bandeja.mudo || bandeja.volume === 0 ? "audio-volume-muted"
                        : bandeja.volume < 0.34 ? "audio-volume-low" : bandeja.volume < 0.67 ? "audio-volume-medium" : "audio-volume-high"
                }
            }
            // o painel de ajustes rápidos é o mesmo da barra de cima (rede, Bluetooth, som, brilho, papel de parede)
            Barra.Central {
                id: ajustes
                comBotao: false
                localizacao: 4
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
            }
            onClicado: ajustes.abrir()
            onRoda: (cima) => bandeja.mudarVolume(cima)
        }
        BotaoBandeja {
            largura: horas.implicitWidth + 22
            dica: bandeja.agora.toLocaleDateString(Qt.locale(), "dddd, d 'de' MMMM 'de' yyyy")
            Column {
                id: horas
                anchors.centerIn: parent
                spacing: 1
                Text { anchors.right: parent.right; text: Qt.formatTime(bandeja.agora, "HH:mm"); color: Tema.c("#ffffff"); font.pixelSize: 12 }
                Text { anchors.right: parent.right; text: Qt.formatDate(bandeja.agora, "dd/MM/yyyy"); color: Tema.c("#ffffff"); font.pixelSize: 12 }
            }
            // o calendário (a janela); sem ele, as horas nas Configurações
            onClicado: Sistema.executar("carinaeos-calendario || carinaeos-configuracoes datahora")
        }
        // o sino: as notificações (com um ponto quando há novas desde a última vez que se abriu)
        BotaoBandeja {
            id: botaoSino
            largura: 32
            dica: Notificacoes.naoIncomodar ? "Notificações (não incomodar ligado)"
                : Notificacoes.historico.length ? Notificacoes.historico.length + " notificaç" + (Notificacoes.historico.length === 1 ? "ão" : "ões") : "Notificações"
            aceso: popAvisos.visible
            IconeBranco { anchors.centerIn: parent; nome: Notificacoes.naoIncomodar ? "notifications-disabled" : "notifications" }
            Rectangle {
                visible: bandeja.avisosNovos > 0 && !Notificacoes.naoIncomodar
                anchors.right: parent.right; anchors.rightMargin: 4; anchors.top: parent.top; anchors.topMargin: 9
                width: 8; height: 8; radius: 4; color: Tema.c("#ffb46e")
            }
            onClicado: { popAvisos.visible = !popAvisos.visible; if (popAvisos.visible) bandeja.vistoAte = Date.now(); }
        }
        Item {      // a faixa fina no canto: mostrar a área de trabalho
            width: 12
            height: parent.height
            Rectangle {
                anchors.left: parent.left; anchors.leftMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                width: 1; height: 16
                color: Tema.rgba(1, 1, 1, mesaRato.containsMouse ? 0.45 : 0.22)
            }
            MouseArea { id: mesaRato; anchors.fill: parent; hoverEnabled: true; onClicked: Sistema.alternarMesa() }
        }
    }
    }

    // ---- ^ : programas abertos e em segundo plano ---------------------------------------------------
    PlasmaCore.Dialog {
        id: popOcultos
        visualParent: botaoOcultos
        location: 4
        hideOnWindowDeactivate: true
        backgroundHints: 0
        mainItem: Rectangle {
            width: 300
            height: colOcultos.implicitHeight + 28
            radius: 14
            color: Tema.rgba(0.10, 0.09, 0.14, 0.97)
            border.color: Tema.rgba(1, 1, 1, 0.12)
            Column {
                id: colOcultos
                x: 14; y: 14; width: parent.width - 28; spacing: 8
                Text { text: "ABERTOS"; color: Tema.c("#b9b0cc"); font.pixelSize: 10; font.weight: Font.DemiBold; font.letterSpacing: 1 }
                Flow {
                    width: parent.width; spacing: 4
                    Repeater {
                        model: dock.modelo
                        delegate: Item {
                            id: ab
                            required property var model
                            required property int index
                            readonly property bool mostrar: !model.IsLauncher && !model.IsStartup
                            visible: mostrar
                            width: mostrar ? 40 : 0; height: mostrar ? 40 : 0
                            Rectangle { anchors.fill: parent; radius: 8
                                        color: Tema.rgba(1, 1, 1, abRato.containsMouse ? 0.12 : ab.model.IsActive ? 0.07 : 0) }
                            Kirigami.Icon { anchors.centerIn: parent; width: 24; height: 24; source: ab.model.decoration
                                            opacity: ab.model.IsMinimized ? 0.55 : 1 }
                            Rectangle { visible: ab.model.IsActive === true; anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.bottom: parent.bottom; anchors.bottomMargin: 3; width: 12; height: 2; radius: 1; color: Tema.c("#ffb46e") }
                            MouseArea {
                                id: abRato; anchors.fill: parent; hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                onClicked: (ev) => {
                                    const i = dock.modelo.makeModelIndex(ab.index);
                                    if (ev.button === Qt.MiddleButton) { dock.modelo.requestClose(i); return; }
                                    if (ab.model.IsMinimized) dock.modelo.requestToggleMinimized(i);
                                    dock.modelo.requestActivate(i);
                                    popOcultos.visible = false;
                                }
                            }
                            Rotulo { alvo: ab; texto: ab.model.AppName || ab.model.display || ""; mostrar: abRato.containsMouse; dock: dock }
                        }
                    }
                }
                Text { visible: Bandeja.itens.length > 0; text: "EM SEGUNDO PLANO"; color: Tema.c("#b9b0cc"); font.pixelSize: 10; font.weight: Font.DemiBold; font.letterSpacing: 1; topPadding: 4 }
                Flow {
                    width: parent.width; spacing: 4
                    Repeater {
                        model: Bandeja.itens
                        delegate: Item {
                            id: sp
                            required property var modelData
                            width: 40; height: 40
                            Rectangle { anchors.fill: parent; radius: 8; color: Tema.rgba(1, 1, 1, spRato.pressed ? 0.18 : spRato.containsMouse ? 0.12 : 0) }
                            Image { anchors.centerIn: parent; visible: sp.modelData.iconeUrl !== ""; source: sp.modelData.iconeUrl
                                    sourceSize: Qt.size(48, 48); width: 24; height: 24; smooth: true; fillMode: Image.PreserveAspectFit }
                            Kirigami.Icon { anchors.centerIn: parent; visible: sp.modelData.iconeUrl === ""; width: 24; height: 24
                                            source: sp.modelData.iconeNome || "application-x-executable" }
                            Rectangle { visible: sp.modelData.estado === "NeedsAttention"; width: 7; height: 7; radius: 3.5; color: Tema.c("#ffb46e")
                                        anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 4 }
                            MouseArea {
                                id: spRato; anchors.fill: parent; hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                onClicked: (ev) => {
                                    const p = sp.mapToGlobal(0, 0);
                                    popOcultos.visible = false;
                                    if (ev.button === Qt.RightButton) Bandeja.menu(sp.modelData.chave, p.x, p.y);
                                    else if (ev.button === Qt.MiddleButton) Bandeja.secundario(sp.modelData.chave, p.x, p.y);
                                    else Bandeja.ativar(sp.modelData.chave, p.x, p.y);
                                }
                                onWheel: (ev) => Bandeja.rodar(sp.modelData.chave, ev.angleDelta.y)
                            }
                            Rotulo { alvo: sp; texto: sp.modelData.dica || ""; mostrar: spRato.containsMouse && (sp.modelData.dica || "") !== ""; dock: dock }
                        }
                    }
                }
                Text { visible: Bandeja.itens.length === 0; text: "Nenhum programa em segundo plano."; color: Tema.c("#8f87a3"); font.pixelSize: 12 }
            }
        }
    }

    // ---- o sino: as notificações --------------------------------------------------------------------
    PlasmaCore.Dialog {
        id: popAvisos
        visualParent: botaoSino
        location: 4
        hideOnWindowDeactivate: true
        backgroundHints: 0
        mainItem: Rectangle {
            width: 380
            height: colAvisos.implicitHeight + 28
            radius: 14
            color: Tema.rgba(0.10, 0.09, 0.14, 0.97)
            border.color: Tema.rgba(1, 1, 1, 0.12)
            Column {
                id: colAvisos
                x: 14; y: 14; width: parent.width - 28; spacing: 10
                Item {
                    width: parent.width; height: 22
                    Text { anchors.verticalCenter: parent.verticalCenter; text: "Notificações"; color: Tema.c("#f6f2ff"); font.pixelSize: 15; font.weight: Font.DemiBold }
                    Text {
                        visible: Notificacoes.historico.length > 0
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        text: "Limpar tudo"; color: limparRato.containsMouse ? Tema.c("#f6f2ff") : Tema.c("#ffb46e"); font.pixelSize: 12
                        MouseArea { id: limparRato; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: Notificacoes.limparHistorico() }
                    }
                }
                // não incomodar
                Rectangle {
                    width: parent.width; height: 40; radius: 10
                    color: Tema.rgba(1, 1, 1, niRato.containsMouse ? 0.08 : 0.05)
                    Text { x: 12; anchors.verticalCenter: parent.verticalCenter; text: "Não incomodar"; color: Tema.c("#f6f2ff"); font.pixelSize: 13 }
                    Rectangle {      // o interruptor
                        anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                        width: 36; height: 20; radius: 10
                        color: Notificacoes.naoIncomodar ? Tema.c("#ffb46e") : Tema.rgba(1, 1, 1, 0.18)
                        Rectangle { width: 14; height: 14; radius: 7; y: 3; x: Notificacoes.naoIncomodar ? 19 : 3; color: Tema.c("#ffffff")
                                    Behavior on x { NumberAnimation { duration: 120 } } }
                    }
                    MouseArea { id: niRato; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: Notificacoes.naoIncomodar = !Notificacoes.naoIncomodar }
                }
                Text { visible: Notificacoes.historico.length === 0; text: "Sem notificações."; color: Tema.c("#8f87a3"); font.pixelSize: 12; topPadding: 6; bottomPadding: 6 }
                Flickable {
                    visible: Notificacoes.historico.length > 0
                    width: parent.width
                    height: Math.min(420, colLista.implicitHeight)
                    contentHeight: colLista.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Column {
                        id: colLista
                        width: parent.width; spacing: 6
                        Repeater {
                            model: Notificacoes.historico
                            delegate: Rectangle {
                                id: av
                                required property var modelData
                                width: colLista.width; height: Math.max(56, corpoAv.implicitHeight + 20); radius: 10
                                color: Tema.rgba(1, 1, 1, avRato.containsMouse ? 0.09 : 0.05)
                                MouseArea { id: avRato; anchors.fill: parent; hoverEnabled: true }
                                Kirigami.Icon { id: icAv; x: 10; y: 12; width: 28; height: 28; source: av.modelData.icone || "dialog-information" }
                                Column {
                                    id: corpoAv
                                    x: 48; y: 10; width: parent.width - 48 - 34; spacing: 2
                                    Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                                           text: (av.modelData.app || "Aviso").toUpperCase() + "  ·  " + bandeja.ha(av.modelData.hora)
                                           color: Tema.c("#ffb46e"); font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 0.8 }
                                    Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                                           text: av.modelData.titulo || av.modelData.app || ""; color: Tema.c("#f6f2ff"); font.pixelSize: 13; font.weight: Font.DemiBold }
                                    Text { width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight; textFormat: Text.PlainText
                                           visible: text !== ""; text: String(av.modelData.corpo || "").replace(/<[^>]*>/g, " ").trim()
                                           color: Tema.c("#b9b0cc"); font.pixelSize: 12 }
                                }
                                Text {      // apagar esta
                                    anchors.right: parent.right; anchors.rightMargin: 10; anchors.top: parent.top; anchors.topMargin: 8
                                    text: "✕"; color: xRato.containsMouse ? Tema.c("#f6f2ff") : Tema.c("#8f87a3"); font.pixelSize: 12
                                    visible: avRato.containsMouse || xRato.containsMouse
                                    MouseArea { id: xRato; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                onClicked: Notificacoes.apagarDoHistorico(av.modelData.id) }
                                }
                            }
                        }
                    }
                }
                Text {
                    text: "Configurações de notificações"; color: cfgRato.containsMouse ? Tema.c("#f6f2ff") : Tema.c("#b9b0cc"); font.pixelSize: 12
                    MouseArea { id: cfgRato; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { popAvisos.visible = false; Sistema.executar("carinaeos-configuracoes notificacoes"); } }
                }
            }
        }
    }

    // o ícone da rede desenhado (o tema de ícones não tem um "cabo" que se veja em branco: aparecia um quadrado)
    component IconeRede: Canvas {
        id: ir
        property string tipo: ""        // "cabo", "wifi" ou ""
        property bool ligado: false
        width: 18; height: 16
        onTipoChanged: requestPaint()
        onLigadoChanged: requestPaint()
        onPaint: {
            const c = getContext("2d");
            c.reset();
            c.strokeStyle = Tema.c("#ffffff"); c.fillStyle = Tema.c("#ffffff"); c.lineWidth = 1.6; c.lineCap = "round";
            if (ir.tipo === "wifi") {               // três arcos e um ponto
                const cx = width / 2, cy = height - 2;
                for (let r = 4; r <= 13; r += 4.5) { c.beginPath(); c.arc(cx, cy, r, Math.PI * 1.22, Math.PI * 1.78); c.stroke(); }
                c.beginPath(); c.arc(cx, cy, 1.6, 0, Math.PI * 2); c.fill();
            } else {                                 // um ecrã com o cabo por baixo (como no Windows)
                c.strokeRect(2.5, 1.5, 13, 9);
                c.beginPath(); c.moveTo(9, 10.5); c.lineTo(9, 14.5); c.moveTo(5, 14.5); c.lineTo(13, 14.5); c.stroke();
            }
            if (!ir.ligado) {                        // sem ligação: um traço por cima
                c.strokeStyle = Tema.c("#ff8a80"); c.lineWidth = 2;
                c.beginPath(); c.moveTo(2, 15); c.lineTo(16, 1); c.stroke();
            }
        }
    }

    component BotaoBandeja: Item {
        id: bb
        property int largura: 32
        property string dica: ""
        property bool aceso: false          // o painel deste botão está aberto
        default property alias conteudo: dentro.data
        signal clicado()
        signal roda(bool cima)
        width: largura
        height: parent ? parent.height : 48
        Rectangle {
            id: dentro
            anchors.centerIn: parent
            width: parent.width; height: 40; radius: 5
            color: bbRato.pressed ? Tema.rgba(1, 1, 1, 0.045) : Tema.rgba(1, 1, 1, bbRato.containsMouse || bb.aceso ? 0.075 : 0)
            border.width: bbRato.containsMouse || bb.aceso ? 1 : 0
            border.color: Tema.rgba(1, 1, 1, 0.06)
        }
        MouseArea { id: bbRato; anchors.fill: parent; hoverEnabled: true; onClicked: bb.clicado()
                    onWheel: (ev) => bb.roda(ev.angleDelta.y > 0) }
        Rotulo { alvo: dentro; texto: bb.dica; mostrar: bbRato.containsMouse; dock: dock }
    }
    component IconeBranco: Item {
        id: ib
        property string nome
        width: 16; height: 16
        Kirigami.Icon { id: ibFonte; anchors.fill: parent; source: ib.nome; visible: false; layer.enabled: true }
        MultiEffect {
            anchors.fill: parent
            source: ibFonte
            brightness: 1.0
            colorization: 1.0
            colorizationColor: Tema.c("#ffffff")
        }
    }
}
