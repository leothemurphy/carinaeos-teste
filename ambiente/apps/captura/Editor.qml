// CarinaeOS — Captura: o editor (riscar, marcar, setas, caixas, texto, ocultar detalhes; copiar e guardar)
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import "file:///usr/local/share/carinaeos/comum/tema"

ApplicationWindow {
    id: ed
    visible: true
    // abre grande (maximizada), para a imagem se ver bem
    visibility: Window.Maximized
    title: "Captura"
    color: Tema.c("#17161c")
    font.family: "Inter"; font.pixelSize: 13
    minimumWidth: 900; minimumHeight: 520
    width: Math.max(minimumWidth, Math.min(captura.largura + 48, Screen.desktopAvailableWidth - 80))
    height: Math.max(minimumHeight, Math.min(captura.altura + 140, Screen.desktopAvailableHeight - 120))

    readonly property color fundoBarra: Tema.c("#24232b")
    readonly property color texto: Tema.c("#f2f0f6")
    readonly property color suave: Tema.c("#a8a3b6")
    readonly property color ambar: Tema.c("#ffb347")
    readonly property var paleta: [Tema.c("#ff3b30"), Tema.c("#ff9500"), Tema.c("#ffcc00"), Tema.c("#34c759"), Tema.c("#0a84ff"), Tema.c("#bf5af2"), Tema.c("#ffffff"), Tema.c("#000000")]

    property string ferramenta: "lapis"
    property color cor: captura.cor
    property int esp: captura.espessura
    property var formas: []
    property var desfeitas: []
    property var atual: null
    readonly property real escala: Math.min(1, (vista.width - 32) / Math.max(1, captura.largura),
                                               (vista.height - 32) / Math.max(1, captura.altura))

    function json() { return JSON.stringify(formas); }
    function juntar(f) { formas = formas.concat([f]); desfeitas = []; tela.requestPaint(); }
    function desfazer() {
        if (formas.length === 0) return;
        desfeitas = desfeitas.concat([formas[formas.length - 1]]);
        formas = formas.slice(0, formas.length - 1);
        tela.requestPaint();
    }
    function refazerUm() {
        if (desfeitas.length === 0) return;
        formas = formas.concat([desfeitas[desfeitas.length - 1]]);
        desfeitas = desfeitas.slice(0, desfeitas.length - 1);
        tela.requestPaint();
    }
    function mudarCor(c) { cor = c; captura.lembrar(c.toString(), esp); }
    function mudarEsp(e) { esp = e; captura.lembrar(cor.toString(), e); }
    function avisar(t) { aviso.text = t; aviso.opacity = 1; someAviso.restart(); }

    Connections { target: captura; function onAviso(t) { ed.avisar(t); } }

    // ---- a barra das ferramentas ---------------------------------------------------------------------
    header: Rectangle {
        height: 58
        color: ed.fundoBarra
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
            spacing: 4

            Repeater {
                model: [
                    ["lapis", "✎", "Lápis (riscar à mão)"],
                    ["marcador", "▍", "Marcador (realçar texto)"],
                    ["seta", "➜", "Seta"],
                    ["retangulo", "▭", "Retângulo"],
                    ["elipse", "◯", "Círculo"],
                    ["texto", "T", "Texto"],
                    ["ocultar", "▦", "Ocultar (pixelar um detalhe)"],
                    ["tarja", "■", "Tapar (uma tarja com a cor escolhida)"]
                ]
                delegate: Botao {
                    required property var modelData
                    glifo: modelData[1]; dica: modelData[2]
                    ativo: ed.ferramenta === modelData[0]
                    onClicado: ed.ferramenta = modelData[0]
                }
            }

            Separador {}

            Repeater {
                model: ed.paleta
                delegate: Rectangle {
                    required property var modelData
                    width: 24; height: 24; radius: 12
                    color: modelData
                    border.width: Qt.colorEqual(ed.cor, modelData) ? 3 : 1
                    border.color: Qt.colorEqual(ed.cor, modelData) ? ed.ambar : Tema.rgba(1, 1, 1, 0.25)
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ed.mudarCor(modelData) }
                }
            }
            Botao { glifo: "＋"; dica: "Outra cor…"; onClicado: { carregaCor.active = true; carregaCor.item.selectedColor = ed.cor; carregaCor.item.open(); } }

            Separador {}

            Repeater {
                model: [2, 4, 8]
                delegate: Rectangle {
                    required property var modelData
                    width: 32; height: 32; radius: 8
                    color: ed.esp === modelData ? Tema.rgba(1, 0.7, 0.28, 0.22) : "transparent"
                    Rectangle { anchors.centerIn: parent; width: modelData + 4; height: width; radius: width / 2; color: ed.texto }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ed.mudarEsp(modelData) }
                    ToolTip.visible: false
                }
            }

            Separador {}
            Botao { glifo: "↶"; dica: "Desfazer (Ctrl+Z)"; enabled: ed.formas.length > 0; onClicado: ed.desfazer() }
            Botao { glifo: "↷"; dica: "Refazer (Ctrl+Y)"; enabled: ed.desfeitas.length > 0; onClicado: ed.refazerUm() }

            Item { Layout.fillWidth: true }

            Botao { glifo: "＋ Nova"; largo: true; dica: "Outra captura ou gravar o ecrã"; onClicado: menuNova.open() }
            Botao { glifo: "⧉ Copiar"; largo: true; dica: "Copiar a imagem (Ctrl+C)"; onClicado: captura.copiar(ed.json()) }
            Botao { glifo: "Guardar como…"; largo: true; dica: "Escolher onde guardar"; onClicado: captura.guardarComo(ed.json()) }
            Botao { glifo: "⇩ Guardar"; largo: true; destaque: true; dica: "Guardar em Imagens › Capturas de tela (Ctrl+S)"
                    onClicado: captura.guardar(ed.json()) }
        }
        Menu {
            id: menuNova
            y: parent.height
            x: parent.width - width - 200
            MenuItem { text: "Escolher uma região"; onTriggered: captura.nova("regiao", 0) }
            MenuItem { text: "O ecrã inteiro"; onTriggered: captura.nova("tela", 0) }
            MenuItem { text: "A janela ativa"; onTriggered: captura.nova("janela", 0) }
            MenuItem { text: "O ecrã daqui a 3 segundos"; onTriggered: captura.nova("tempo", 3) }
            MenuItem { text: "O ecrã daqui a 10 segundos"; onTriggered: captura.nova("tempo", 10) }
            MenuSeparator {}
            MenuItem { text: "● Gravar um vídeo do ecrã"; onTriggered: captura.nova("gravar", 0) }
            MenuSeparator {}
            MenuItem { text: "Abrir a pasta das capturas"; onTriggered: captura.abrirPasta() }
        }
    }

    footer: Rectangle {
        height: 30
        color: ed.fundoBarra
        Text {
            anchors.verticalCenter: parent.verticalCenter; x: 14
            text: captura.largura + " × " + captura.altura + " px"
                  + (ed.escala < 0.999 ? "  ·  a ver a " + Math.round(ed.escala * 100) + " %" : "")
                  + (captura.guardado !== "" ? "  ·  guardada: " + captura.guardado
                     : "  ·  a imagem já foi copiada (cole com Ctrl+V) · para a guardar em Imagens › Capturas de tela: ⇩ Guardar")
            color: ed.suave; font.pixelSize: 12
            elide: Text.ElideMiddle; width: parent.width - 28
        }
    }

    // ---- a imagem e o que se desenha por cima -------------------------------------------------------
    Item {
        id: vista
        anchors.fill: parent

        Item {
            id: folha
            anchors.centerIn: parent
            width: Math.round(captura.largura * ed.escala)
            height: Math.round(captura.altura * ed.escala)

            Rectangle { anchors.fill: parent; anchors.margins: -1; color: "transparent"; border.color: Tema.rgba(1, 1, 1, 0.15) }

            Image {
                anchors.fill: parent
                source: "image://captura/base/" + captura.versao
                cache: false
                smooth: true
                mipmap: true
            }

            // as zonas ocultas (pixeladas)
            Repeater {
                model: ed.formas.concat(ed.atual && ed.atual.t === "ocultar" ? [ed.atual] : [])
                delegate: Item {
                    required property var modelData
                    visible: modelData.t === "ocultar"
                    readonly property real rx: Math.min(modelData.x, modelData.x + (modelData.w || 0))
                    readonly property real ry: Math.min(modelData.y, modelData.y + (modelData.h || 0))
                    x: rx * ed.escala; y: ry * ed.escala
                    width: Math.abs(modelData.w || 0) * ed.escala; height: Math.abs(modelData.h || 0) * ed.escala
                    clip: true
                    Image {
                        x: -parent.x; y: -parent.y
                        width: folha.width; height: folha.height
                        source: parent.visible ? "image://captura/pixel/" + captura.versao : ""
                        cache: true
                        smooth: false
                    }
                }
            }

            Canvas {
                id: tela
                anchors.fill: parent
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    ctx.scale(ed.escala, ed.escala);
                    const lista = ed.formas.concat(ed.atual ? [ed.atual] : []);
                    for (const f of lista) desenhar(ctx, f);
                }
                function desenhar(ctx, f) {
                    ctx.save();
                    ctx.lineCap = "round"; ctx.lineJoin = "round";
                    ctx.strokeStyle = f.cor; ctx.fillStyle = f.cor;
                    if (f.t === "lapis" || f.t === "marcador") {
                        const p = f.pts;
                        if (p.length < 2) { ctx.restore(); return; }
                        ctx.globalAlpha = f.t === "marcador" ? 0.38 : 1;
                        ctx.lineWidth = f.t === "marcador" ? f.esp * 4 : f.esp;
                        ctx.beginPath();
                        ctx.moveTo(p[0], p[1]);
                        if (p.length === 2) ctx.lineTo(p[0] + 0.1, p[1]);
                        for (let i = 2; i + 1 < p.length; i += 2) ctx.lineTo(p[i], p[i + 1]);
                        ctx.stroke();
                    } else if (f.t === "seta") {
                        const a = Math.atan2(f.y2 - f.y1, f.x2 - f.x1);
                        const ponta = Math.max(12, f.esp * 4);
                        ctx.lineWidth = f.esp;
                        ctx.beginPath();
                        ctx.moveTo(f.x1, f.y1);
                        ctx.lineTo(f.x2 - ponta * 0.8 * Math.cos(a), f.y2 - ponta * 0.8 * Math.sin(a));
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.moveTo(f.x2, f.y2);
                        ctx.lineTo(f.x2 - ponta * Math.cos(a - 0.45), f.y2 - ponta * Math.sin(a - 0.45));
                        ctx.lineTo(f.x2 - ponta * Math.cos(a + 0.45), f.y2 - ponta * Math.sin(a + 0.45));
                        ctx.closePath();
                        ctx.fill();
                    } else if (f.t === "retangulo") {
                        ctx.lineWidth = f.esp;
                        ctx.strokeRect(Math.min(f.x, f.x + f.w), Math.min(f.y, f.y + f.h), Math.abs(f.w), Math.abs(f.h));
                    } else if (f.t === "elipse") {
                        ctx.lineWidth = f.esp;
                        ctx.beginPath();
                        ctx.ellipse(Math.min(f.x, f.x + f.w), Math.min(f.y, f.y + f.h), Math.abs(f.w), Math.abs(f.h));
                        ctx.stroke();
                    } else if (f.t === "tarja") {
                        ctx.fillRect(Math.min(f.x, f.x + f.w), Math.min(f.y, f.y + f.h), Math.abs(f.w), Math.abs(f.h));
                    } else if (f.t === "texto") {
                        ctx.font = "600 " + f.tam + "px Inter";
                        const linhas = String(f.texto).split("\n");
                        for (let i = 0; i < linhas.length; ++i)
                            ctx.fillText(linhas[i], f.x, f.y + f.tam * (i + 1) - f.tam * 0.2);
                    } else if (f.t === "ocultar" && f === ed.atual) {
                        ctx.lineWidth = 1 / ed.escala;
                        ctx.strokeStyle = Tema.c("#ffb347");
                        ctx.strokeRect(Math.min(f.x, f.x + f.w), Math.min(f.y, f.y + f.h), Math.abs(f.w), Math.abs(f.h));
                    }
                    ctx.restore();
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: !campoTexto.visible
                cursorShape: ed.ferramenta === "texto" ? Qt.IBeamCursor : Qt.CrossCursor
                function img(m) { return [m.x / ed.escala, m.y / ed.escala]; }
                onPressed: (m) => {
                    const [x, y] = img(m);
                    const t = ed.ferramenta;
                    if (t === "texto") {
                        campoTexto.x = m.x; campoTexto.y = m.y;
                        campoTexto.text = "";
                        campoTexto.visible = true;
                        campoTexto.forceActiveFocus();
                        return;
                    }
                    const base = { t: t, cor: ed.cor.toString(), esp: ed.esp };
                    if (t === "lapis" || t === "marcador") base.pts = [x, y];
                    else if (t === "seta") { base.x1 = x; base.y1 = y; base.x2 = x; base.y2 = y; }
                    else { base.x = x; base.y = y; base.w = 0; base.h = 0; }
                    ed.atual = base;
                    tela.requestPaint();
                }
                onPositionChanged: (m) => {
                    if (!ed.atual) return;
                    const [x, y] = img(m);
                    const f = ed.atual;
                    if (f.t === "lapis" || f.t === "marcador") f.pts.push(x, y);
                    else if (f.t === "seta") { f.x2 = x; f.y2 = y; }
                    else { f.w = x - f.x; f.h = y - f.y; }
                    // um objeto novo (menos no lápis, que é comprido) para as ligações do QML verem a mudança
                    ed.atual = (f.t === "lapis" || f.t === "marcador") ? f : Object.assign({}, f);
                    tela.requestPaint();
                }
                onReleased: {
                    const f = ed.atual;
                    ed.atual = null;
                    if (!f) return;
                    const pequeno = (f.t === "seta" && Math.hypot(f.x2 - f.x1, f.y2 - f.y1) < 4)
                                 || (f.w !== undefined && (Math.abs(f.w) < 3 || Math.abs(f.h) < 3));
                    if (!pequeno) ed.juntar(f);
                    else tela.requestPaint();
                }
            }

            // escrever um texto onde se clicou (Enter acaba; Shift+Enter muda de linha; Esc desiste)
            TextArea {
                id: campoTexto
                visible: false
                width: Math.max(160, contentWidth + 24)
                color: ed.cor
                font.pixelSize: (18 + ed.esp * 3) * ed.escala
                font.weight: Font.DemiBold
                background: Rectangle { color: Tema.rgba(0, 0, 0, 0.35); border.color: ed.ambar; radius: 4 }
                padding: 2
                placeholderText: "Escreva…"
                function acabar() {
                    if (text.trim() !== "")
                        ed.juntar({ t: "texto", cor: ed.cor.toString(), tam: 18 + ed.esp * 3,
                                    x: (x + 2) / ed.escala, y: (y + 2) / ed.escala, texto: text });
                    visible = false;
                }
                Keys.onPressed: (e) => {
                    if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && !(e.modifiers & Qt.ShiftModifier)) { acabar(); e.accepted = true; }
                    else if (e.key === Qt.Key_Escape) { visible = false; e.accepted = true; }
                }
                onActiveFocusChanged: if (!activeFocus && visible) acabar()
            }
        }
    }

    // o aviso que aparece e some
    Rectangle {
        id: caixaAviso
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: 18
        width: aviso.implicitWidth + 32; height: 38; radius: 19
        color: Tema.c("#f02b2a33"); border.color: Tema.rgba(1, 1, 1, 0.12)
        opacity: aviso.opacity
        visible: opacity > 0
        Text { id: aviso; anchors.centerIn: parent; color: ed.texto; font.pixelSize: 14; opacity: 0
               Behavior on opacity { NumberAnimation { duration: 250 } } }
        Timer { id: someAviso; interval: 2600; onTriggered: aviso.opacity = 0 }
    }

    // o diálogo das cores só se carrega quando é preciso (abre o editor mais depressa)
    Loader {
        id: carregaCor
        active: false
        source: "EscolherCor.qml"
        Connections { target: carregaCor.item; function onAccepted() { ed.mudarCor(carregaCor.item.selectedColor); } }
    }

    Shortcut { sequences: [StandardKey.Undo]; onActivated: ed.desfazer() }
    Shortcut { sequences: [StandardKey.Redo, "Ctrl+Y"]; onActivated: ed.refazerUm() }
    Shortcut { sequences: [StandardKey.Copy]; enabled: !campoTexto.visible; onActivated: captura.copiar(ed.json()) }
    Shortcut { sequences: [StandardKey.Save]; onActivated: captura.guardar(ed.json()) }
    Shortcut { sequences: ["Ctrl+Shift+S"]; onActivated: captura.guardarComo(ed.json()) }
    Shortcut { sequence: "Escape"; enabled: !campoTexto.visible; onActivated: captura.sair() }
    Shortcut { sequence: "P"; enabled: !campoTexto.visible; onActivated: ed.ferramenta = "lapis" }
    Shortcut { sequence: "M"; enabled: !campoTexto.visible; onActivated: ed.ferramenta = "marcador" }
    Shortcut { sequence: "A"; enabled: !campoTexto.visible; onActivated: ed.ferramenta = "seta" }
    Shortcut { sequence: "R"; enabled: !campoTexto.visible; onActivated: ed.ferramenta = "retangulo" }
    Shortcut { sequence: "E"; enabled: !campoTexto.visible; onActivated: ed.ferramenta = "elipse" }
    Shortcut { sequence: "T"; enabled: !campoTexto.visible; onActivated: ed.ferramenta = "texto" }
    Shortcut { sequence: "O"; enabled: !campoTexto.visible; onActivated: ed.ferramenta = "ocultar" }

    onClosing: captura.sair()

    // ---- peças -----------------------------------------------------------------------------------------
    component Botao: Rectangle {
        id: b
        property string glifo: ""
        property string dica: ""
        property bool ativo: false
        property bool largo: false
        property bool destaque: false
        signal clicado()
        implicitWidth: largo ? rot.implicitWidth + 24 : 36
        implicitHeight: 36
        radius: 8
        opacity: enabled ? 1 : 0.35
        color: destaque ? ed.ambar : ativo ? Tema.rgba(1, 0.7, 0.28, 0.22) : area.containsMouse ? Tema.rgba(1, 1, 1, 0.08) : "transparent"
        border.color: ativo ? ed.ambar : "transparent"
        Text {
            id: rot
            anchors.centerIn: parent
            text: b.glifo
            color: b.destaque ? Tema.c("#1b1030") : ed.texto
            font.pixelSize: b.largo ? 13 : 17
            font.weight: b.destaque ? Font.DemiBold : Font.Normal
        }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicado() }
        ToolTip.visible: area.containsMouse && b.dica !== ""
        ToolTip.text: b.dica
        ToolTip.delay: 500
    }
    component Separador: Rectangle { implicitWidth: 1; implicitHeight: 28; color: Tema.rgba(1, 1, 1, 0.12); Layout.leftMargin: 6; Layout.rightMargin: 6 }
}
