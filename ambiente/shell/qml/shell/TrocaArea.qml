/*
    CarinaeOS — trocar de área de trabalho (Windows+↑ / Windows+↓).
    A Gravidade só mostra/esconde as janelas; a animação é esta: o papel de parede da área de destino sobe
    (ou desce) por cima de tudo, a troca acontece por baixo dele e ele continua a andar, a revelar a área nova.
    É uma janela por ecrã, que só existe à vista durante meio segundo (e sem imagem carregada no resto do tempo).
    Descer da última área cria uma nova (até 8) e abre a janela de boas-vindas (AreaNova.qml).
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import QtQuick.Window
import QtQml.Models
import CarinaeOS.Base
import "areas.js" as Areas
import "file:///usr/local/share/carinaeos/comum/tema"

QtObject {
    id: troca

    // 0 → 1: a folha cobre o ecrã; 1 → 2: a folha sai e mostra a área nova
    property real fase: 0
    property int direcao: 1             // 1 = para baixo (a folha vem de baixo), -1 = para cima
    property int alvo: 0
    property bool animando: false
    property bool preparando: false     // a carregar o papel de destino antes de começar (senão a 1.ª imagem dava um solavanco)
    property int prontas: 0
    property bool novaArea: false
    property string pendente: ""        // um pedido que chegou a meio da animação
    property bool pronto: false         // já se acertou o número de áreas com a Gravidade

    // medições (aparecem no registo da Aurora como "[troca] …"): quanto tempo se esperou pela imagem
    // e a maior pausa entre dois quadros da animação, antes e depois de a Gravidade trocar as janelas
    property real t0: 0
    property real ultimoQuadro: 0
    property real pausaCobrir: 0
    property real pausaRevelar: 0
    onFaseChanged: {
        const a = Date.now();
        if (ultimoQuadro > 0 && fase > 0) {
            const d = a - ultimoQuadro;
            if (fase <= 1) pausaCobrir = Math.max(pausaCobrir, d); else pausaRevelar = Math.max(pausaRevelar, d);
        }
        ultimoQuadro = a;
    }

    // o papel de parede de uma área, num ecrã (a mesma ordem do Fundo.qml)
    function papelDe(n, principal) {
        const s = Sistema.shell || {};
        let p = Areas.papel(Sistema, n) || (principal ? (s.papel || "") : (s.papel2 || s.papel || ""));
        if (p === "") {
            try {
                const l = JSON.parse(Sistema.lerTexto(Sistema.casa + "/.config/carinaeos/papeis.json") || "[]");
                if (Array.isArray(l) && l.length) p = l[0];
            } catch (e) {}
        }
        return p === "" ? "" : (p.startsWith("/") ? "file://" + p : p);
    }

    // os apps da Dock "de sempre" (Configurações): uma área nova começa com uma cópia deles
    function lancadoresGerais() {
        try {
            const c = JSON.parse(Sistema.lerTexto(Sistema.casa + "/.config/carinaeos/dock.json") || "{}");
            return Array.isArray(c.launchers) ? c.launchers.slice() : [];
        } catch (e) { return []; }
    }

    function pedir(como) {
        // do botão direito (indicador das áreas, papel de parede): "personalizar N", "renomear N", "apagar N" (N a contar do 0)
        if (como.startsWith("personalizar") || como.startsWith("renomear") || como.startsWith("apagar")) {
            let n = parseInt(como.split(" ")[1]);
            if (isNaN(n)) n = Sistema.area;
            if (como.startsWith("apagar")) {
                const total = Sistema.numAreas;
                if (total <= 1 || n < 0 || n >= total) return;
                Sistema.apagarArea(n);
                Areas.apagar(Sistema, n, total);
                return;
            }
            abrirAjustes(n, false);
            if (como.startsWith("renomear") && janelaAjustes) janelaAjustes.focarNome();
            return;
        }
        if (animando) { pendente = como; return; }
        // a janela de uma área (aberta noutra área) fecha antes de mudar: se ficasse aberta, ao reabri-la
        // a Gravidade levava-nos de volta para a área onde ela estava
        if (janelaAjustes) janelaAjustes.fechar();
        const atual = Sistema.area, num = Sistema.numAreas;
        let destino = atual, levar = como.startsWith("levar-");
        if (como.endsWith("acima")) destino = atual - 1;
        else if (como.endsWith("abaixo")) destino = atual + 1;
        else if (como.startsWith("area ")) destino = parseInt(como.slice(5)) - 1;
        if (isNaN(destino) || destino < 0 || destino === atual) return;
        novaArea = false;
        if (destino >= num) {
            if (num >= Areas.MAX || destino > num) return;
            // descer da última: uma área nova, com a Dock copiada da principal e o resto igual
            Sistema.definirNumAreas(num + 1);
            Areas.mudar(Sistema, destino, function (a) {
                for (const k in a) delete a[k];
                a.launchers = troca.lancadoresGerais();
            });
            Areas.guardarNum(Sistema, num + 1);
            novaArea = true;
        }
        if (levar) Sistema.levarAtivaParaArea(destino);
        t0 = Date.now(); ultimoQuadro = 0; pausaCobrir = 0; pausaRevelar = 0;
        alvo = destino;
        direcao = destino > atual ? 1 : -1;
        fase = 0;
        prontas = 0;
        animando = true;
        preparando = true;
        limite.restart();
    }
    function imagemPronta() {
        prontas++;
        if (preparando && prontas >= Qt.application.screens.length) comecar();
    }
    function comecar() {
        if (!preparando) return;
        preparando = false;
        limite.stop();
        console.log("[troca] para a área", alvo + 1, "— a animação começa ao fim de", Date.now() - t0, "ms (imagens prontas:",
                    prontas + "/" + Qt.application.screens.length + ")");
        cobrir.start();
    }
    // se a imagem demorar, começa assim mesmo
    property var limiteT: Timer { id: limite; interval: 260; onTriggered: troca.comecar() }

    // a janela da área: criada só quando é precisa e destruída ao fechar (não fica a ocupar memória)
    property var janelaAjustes: null
    property var molde: Component { id: molde; AreaNova {} }
    function abrirAjustes(n, nova) {
        // sempre uma janela nova, na área em que se está agora
        if (janelaAjustes) janelaAjustes.fechar();
        if (!janelaAjustes) {
            janelaAjustes = molde.createObject(null);
            if (!janelaAjustes) { console.warn("TrocaArea: não consegui abrir a janela da área:", molde.errorString()); return; }
            janelaAjustes.fechada.connect(function () {
                const j = troca.janelaAjustes;
                troca.janelaAjustes = null;
                if (j) j.destroy();
            });
        }
        janelaAjustes.abrir(n, nova);
    }

    property var animCobrir: NumberAnimation {
        id: cobrir
        target: troca; property: "fase"; from: 0; to: 1; duration: 420; easing.type: Easing.OutQuart
        onFinished: {
            const a = Date.now();
            Sistema.irParaArea(troca.alvo);
            console.log("[troca] a folha cobriu aos", a - troca.t0, "ms; maior pausa entre quadros:", troca.pausaCobrir,
                        "ms; a troca das janelas levou", Date.now() - a, "ms");
            esperar.start();
        }
    }
    // um instante para a Gravidade trocar as janelas por baixo da folha
    property var esperaTroca: Timer { id: esperar; interval: 90; onTriggered: revelar.start() }
    property var animRevelar: NumberAnimation {
        id: revelar
        target: troca; property: "fase"; from: 1; to: 2; duration: 480; easing.type: Easing.InOutQuad
        onFinished: {
            console.log("[troca] fim aos", Date.now() - troca.t0, "ms; maior pausa entre quadros a revelar:", troca.pausaRevelar, "ms");
            troca.animando = false;
            troca.fase = 0;
            // uma área nova (ou que ainda não foi apresentada): a janela que explica e deixa configurar
            // a janela de configurar aparece sempre numa área nova ou que ainda não tem nome (Área 1, 2, 3…):
            // sem nome é sinal de que ainda não foi configurada
            if (troca.novaArea || !Areas.daArquivo(Sistema, troca.alvo).nome) troca.abrirAjustes(troca.alvo, true);
            if (troca.pendente !== "") { const p = troca.pendente; troca.pendente = ""; troca.pedir(p); }
        }
    }

    property var ligacao: Connections {
        target: Sistema
        function onAreaPedida(como) { troca.pedir(como); }
        function onAreasChanged() {
            // a Gravidade também cria áreas sozinha (Windows+Ctrl+Shift+→ …): fica guardado quantas há
            if (troca.pronto && Sistema.numAreas !== Areas.guardadas(Sistema)) Areas.guardarNum(Sistema, Sistema.numAreas);
        }
    }

    // ao arrancar a sessão: volta a haver as áreas que havia
    property var arranque: Timer {
        interval: 400; running: true
        onTriggered: {
            // a área 1 é a principal: a Dock dela é a das Configurações (tira o que lá tenha ficado por engano)
            const a0 = Areas.daArquivo(Sistema, 0);
            if (a0.launchers !== undefined || a0.estilo !== undefined)
                Areas.mudar(Sistema, 0, function (a) { delete a.launchers; delete a.estilo; });
            const g = Areas.guardadas(Sistema);
            if (g > Sistema.numAreas) Sistema.definirNumAreas(g);
            // havia mais do que o máximo (de antes do limite): as janelas das que sobram passam para a última
            if (Sistema.numAreas > Areas.MAX) { Sistema.definirNumAreas(Areas.MAX); Areas.guardarNum(Sistema, Areas.MAX); }
            acertado.start();
        }
    }
    property var acertadoT: Timer { id: acertado; interval: 2000; onTriggered: troca.pronto = true }


    // uma folha por ecrã
    property var folhas: Instantiator {
        model: Qt.application.screens
        delegate: Window {
            id: janela
            required property var modelData
            readonly property bool principal: modelData && modelData.name === Sistema.nomePrincipal
            screen: modelData
            x: modelData ? modelData.virtualX : 0
            y: modelData ? modelData.virtualY : 0
            width: modelData ? modelData.width : 800
            height: modelData ? modelData.height : 600
            flags: Qt.ToolTip | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
                   | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus
            color: "transparent"
            title: "CarinaeOS Troca de área"
            visible: troca.animando

            Item {
                id: folha
                width: janela.width
                height: janela.height
                // entra a deslizar e a acender; sai a subir só um terço enquanto se desvanece (mais suave
                // do que atravessar o ecrã inteiro duas vezes)
                y: troca.fase <= 1 ? troca.direcao * janela.height * (1 - troca.fase)
                                   : -troca.direcao * janela.height * 0.33 * (troca.fase - 1)
                opacity: troca.fase <= 1 ? 0.55 + 0.45 * troca.fase : 1 - (troca.fase - 1)
                scale: troca.fase <= 1 ? 1 : 1 + 0.04 * (troca.fase - 1)
                Rectangle {     // por baixo da imagem (e no lugar dela, se não houver papel)
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0; color: Tema.c("#1b1433") }
                        GradientStop { position: 1; color: Tema.c("#120f1c") }
                    }
                }
                Image {
                    anchors.fill: parent
                    // metade da resolução: está sempre em movimento, e assim carrega num instante
                    source: {
                        if (!troca.animando) return "";
                        const u = troca.papelDe(troca.alvo, janela.principal);
                        const r = janela.modelData ? (janela.modelData.devicePixelRatio || 1) : 1;
                        return Areas.reduzido(Sistema, u, Math.round(janela.width * r), Math.round(janela.height * r)) || u;
                    }
                    sourceSize: Qt.size(janela.width / 2, janela.height / 2)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    onStatusChanged: if (status === Image.Ready || status === Image.Error) troca.imagemPronta()
                    cache: true
                    smooth: true
                }
                // a sombra da borda que vai à frente (dá profundidade à folha)
                Rectangle {
                    width: parent.width; height: 90
                    y: troca.direcao > 0 ? -height : parent.height
                    opacity: troca.fase <= 1 ? 1 - troca.fase * 0.6 : 0
                    gradient: Gradient {
                        GradientStop { position: 0; color: troca.direcao > 0 ? "transparent" : Tema.rgba(0, 0, 0, 0.45) }
                        GradientStop { position: 1; color: troca.direcao > 0 ? Tema.rgba(0, 0, 0, 0.45) : "transparent" }
                    }
                }
                // o nome da área, com a luz dourada, no canto de cima à direita (abaixo da barra de cima)
                Column {
                    visible: janela.principal
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: 64
                    anchors.rightMargin: 48
                    spacing: 12
                    Row {
                        anchors.right: parent.right
                        spacing: 10
                        Repeater {
                            model: Sistema.numAreas
                            delegate: Rectangle {
                                required property int index
                                readonly property bool esta: index === troca.alvo
                                width: esta ? 30 : 10; height: 10; radius: 5
                                color: esta ? Tema.c("#ffb46e") : Tema.rgba(1, 1, 1, 0.35)
                                Rectangle {     // o brilho
                                    visible: parent.esta
                                    anchors.centerIn: parent
                                    width: parent.width + 18; height: parent.height + 18; radius: height / 2
                                    color: "transparent"
                                    border.width: 6; border.color: Tema.rgba(1, 0.71, 0.43, 0.22)
                                }
                            }
                        }
                    }
                    Text {
                        anchors.right: parent.right
                        text: { Sistema.shell; return Areas.nome(Sistema, troca.alvo); }
                        color: Tema.c("#ffffff")
                        font.pixelSize: 34
                        font.weight: Font.DemiBold
                        style: Text.Raised
                        styleColor: Tema.rgba(1, 0.6, 0.25, 0.55)
                    }
                }
            }
        }
    }
}
