// CarinaeOS — Zonas: o editor. Ocupa a área útil do ecrã principal (sem as barras) e desenha-se lá mesmo
// onde as janelas vão ficar: arrastar no vazio cria uma zona, arrastar uma zona move-a, o canto
// redimensiona, o × apaga. Em cima, os modelos prontos.
import QtQuick
import QtQuick.Window
import "file:///usr/local/share/carinaeos/comum/tema"

Window {
    id: janela
    // a área útil (sem a barra de cima nem a Dock) vem do Python: é aí que as zonas contam
    readonly property var area: zonas.area
    x: area[0]; y: area[1]; width: area[2]; height: area[3]
    visible: true
    flags: Qt.Window | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    color: "transparent"
    title: "Zonas"

    readonly property color ambar: Tema.c("#ffb46e")
    readonly property real passo: 0.025          // as zonas encaixam numa grelha de 2,5 %
    property var zs: []                            // [{x, y, w, h}] em frações
    property int escolhida: -1

    function arred(v) { return Math.max(0, Math.min(1, Math.round(v / passo) * passo)); }
    function copiar() { return zs.map(z => ({ x: z.x, y: z.y, w: z.w, h: z.h })); }
    function carregar(l) { zs = l.map(z => ({ x: z[0], y: z[1], w: z[2], h: z[3] })); escolhida = -1; }
    function guardar() {
        if (zonas.gravar(zs.map(z => [z.x, z.y, z.w, z.h]))) Qt.quit();
    }

    readonly property var modelos: [
        { nome: "Metades", z: [[0, 0, 0.5, 1], [0.5, 0, 0.5, 1]] },
        { nome: "Três colunas", z: [[0, 0, 1/3, 1], [1/3, 0, 1/3, 1], [2/3, 0, 1/3, 1]] },
        { nome: "25 / 50 / 25", z: [[0, 0, 0.25, 1], [0.25, 0, 0.5, 1], [0.75, 0, 0.25, 1]] },
        { nome: "Grelha 2 × 2", z: [[0, 0, 0.5, 0.5], [0.5, 0, 0.5, 0.5], [0, 0.5, 0.5, 0.5], [0.5, 0.5, 0.5, 0.5]] },
        { nome: "Grande + 2", z: [[0, 0, 0.6, 1], [0.6, 0, 0.4, 0.5], [0.6, 0.5, 0.4, 0.5]] },
        { nome: "Grelha 3 × 2", z: [[0, 0, 1/3, 0.5], [1/3, 0, 1/3, 0.5], [2/3, 0, 1/3, 0.5], [0, 0.5, 1/3, 0.5], [1/3, 0.5, 1/3, 0.5], [2/3, 0.5, 1/3, 0.5]] },
        { nome: "Duas linhas", z: [[0, 0, 1, 0.5], [0, 0.5, 1, 0.5]] }
    ]

    Component.onCompleted: { carregar(zonas.guardadas); requestActivate(); }
    // o arranque comum das apps encolhe as janelas maiores do que o ecrã: este editor ocupa-o de propósito
    Timer {
        interval: 60; running: true
        onTriggered: { janela.x = janela.area[0]; janela.y = janela.area[1]; janela.width = janela.area[2]; janela.height = janela.area[3]; janela.requestActivate(); }
    }

    Shortcut { sequences: ["Escape"]; onActivated: Qt.quit() }
    Shortcut { sequences: ["Return", "Enter"]; onActivated: janela.guardar() }
    Shortcut { sequences: ["Delete", "Backspace"]; onActivated: if (janela.escolhida >= 0) { const l = janela.copiar(); l.splice(janela.escolhida, 1); janela.zs = l; janela.escolhida = -1; } }

    // o fundo: escurece o ecrã e mostra a grelha (de 10 em 10 %)
    Rectangle { anchors.fill: parent; color: Tema.rgba(0.05, 0.04, 0.09, 0.62) }
    Repeater {
        model: 9
        delegate: Rectangle { required property int index; x: (index + 1) * janela.width / 10; width: 1; height: janela.height; color: Tema.rgba(1, 1, 1, 0.05) }
    }
    Repeater {
        model: 9
        delegate: Rectangle { required property int index; y: (index + 1) * janela.height / 10; height: 1; width: janela.width; color: Tema.rgba(1, 1, 1, 0.05) }
    }

    // desenhar uma zona nova: arrastar no vazio
    MouseArea {
        id: desenho
        anchors.fill: parent
        property real x0: 0
        property real y0: 0
        property bool aDesenhar: false
        onPressed: (r) => { x0 = r.x; y0 = r.y; aDesenhar = true; janela.escolhida = -1; }
        onPositionChanged: (r) => {
            if (!aDesenhar) return;
            novo.x = Math.min(x0, r.x); novo.y = Math.min(y0, r.y);
            novo.width = Math.abs(r.x - x0); novo.height = Math.abs(r.y - y0);
        }
        onReleased: (r) => {
            aDesenhar = false;
            const W = janela.width, H = janela.height;
            let x1 = janela.arred(Math.min(x0, r.x) / W), y1 = janela.arred(Math.min(y0, r.y) / H);
            let x2 = janela.arred(Math.max(x0, r.x) / W), y2 = janela.arred(Math.max(y0, r.y) / H);
            novo.width = 0; novo.height = 0;
            if (x2 - x1 < 0.05 || y2 - y1 < 0.05 || janela.zs.length >= 16) return;
            const l = janela.copiar();
            l.push({ x: x1, y: y1, w: x2 - x1, h: y2 - y1 });
            janela.zs = l;
            janela.escolhida = l.length - 1;
        }
    }
    Rectangle {
        id: novo
        visible: desenho.aDesenhar && width > 4
        radius: 12; color: Tema.rgba(1, 0.71, 0.43, 0.18); border.color: janela.ambar; border.width: 2
    }

    // as zonas
    Repeater {
        model: janela.zs
        delegate: Rectangle {
            id: zona
            required property var modelData
            required property int index
            readonly property bool esta: index === janela.escolhida
            x: modelData.x * janela.width + 5
            y: modelData.y * janela.height + 5
            width: modelData.w * janela.width - 10
            height: modelData.h * janela.height - 10
            radius: 14
            color: esta ? Tema.rgba(1, 0.71, 0.43, 0.24) : Tema.rgba(1, 1, 1, 0.08)
            border.width: esta ? 3 : 2
            border.color: esta ? janela.ambar : Tema.rgba(1, 1, 1, 0.4)

            Column {
                anchors.centerIn: parent
                spacing: 2
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: zona.index + 1
                       color: zona.esta ? Tema.c("#ffd29e") : Tema.rgba(1, 1, 1, 0.75); font.pixelSize: Math.min(56, zona.height / 4); font.weight: Font.DemiBold }
                Text { anchors.horizontalCenter: parent.horizontalCenter
                       text: Math.round(zona.modelData.w * 100) + " % × " + Math.round(zona.modelData.h * 100) + " %"
                       color: Tema.rgba(1, 1, 1, 0.5); font.pixelSize: 12 }
            }
            // mover
            MouseArea {
                anchors.fill: parent
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                property real px: 0
                property real py: 0
                property var antes: null
                onPressed: (r) => { janela.escolhida = zona.index; const p = mapToItem(null, r.x, r.y); px = p.x; py = p.y; antes = Object.assign({}, zona.modelData); }
                onPositionChanged: (r) => {
                    if (!antes) return;
                    const p = mapToItem(null, r.x, r.y);
                    const l = janela.copiar(), z = l[zona.index];
                    z.x = Math.max(0, Math.min(1 - z.w, janela.arred(antes.x + (p.x - px) / janela.width)));
                    z.y = Math.max(0, Math.min(1 - z.h, janela.arred(antes.y + (p.y - py) / janela.height)));
                    janela.zs = l;
                }
                onReleased: antes = null
            }
            // redimensionar (o canto de baixo, à direita)
            Rectangle {
                anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 4
                width: 22; height: 22; radius: 6
                color: canto.containsMouse || canto.pressed ? janela.ambar : Tema.rgba(1, 1, 1, 0.25)
                Text { anchors.centerIn: parent; text: "⤡"; color: Tema.c("#1a1424"); font.pixelSize: 14 }
                MouseArea {
                    id: canto
                    anchors.fill: parent; anchors.margins: -6
                    hoverEnabled: true
                    cursorShape: Qt.SizeFDiagCursor
                    property real px: 0
                    property real py: 0
                    property var antes: null
                    onPressed: (r) => { janela.escolhida = zona.index; const p = mapToItem(null, r.x, r.y); px = p.x; py = p.y; antes = Object.assign({}, zona.modelData); }
                    onPositionChanged: (r) => {
                        if (!antes) return;
                        const p = mapToItem(null, r.x, r.y);
                        const l = janela.copiar(), z = l[zona.index];
                        z.w = Math.max(0.05, Math.min(1 - z.x, janela.arred(antes.x + antes.w + (p.x - px) / janela.width) - z.x));
                        z.h = Math.max(0.05, Math.min(1 - z.y, janela.arred(antes.y + antes.h + (p.y - py) / janela.height) - z.y));
                        janela.zs = l;
                    }
                    onReleased: antes = null
                }
            }
            // apagar
            Rectangle {
                anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 6
                width: 26; height: 26; radius: 13
                color: apagar.containsMouse ? Tema.c("#e0565b") : Tema.rgba(0, 0, 0, 0.35)
                Text { anchors.centerIn: parent; text: "✕"; color: Tema.c("#ffffff"); font.pixelSize: 13 }
                MouseArea {
                    id: apagar
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: { const l = janela.copiar(); l.splice(zona.index, 1); janela.zs = l; janela.escolhida = -1; }
                }
            }
        }
    }

    // a barra de cima: modelos prontos, ajuda e os botões
    Rectangle {
        id: barra
        anchors.horizontalCenter: parent.horizontalCenter
        y: 18
        width: Math.min(janela.width - 40, conteudo.implicitWidth + 32)
        height: conteudo.implicitHeight + 24
        radius: 16
        color: Tema.rgba(0.10, 0.09, 0.14, 0.96)
        border.color: Tema.rgba(1, 1, 1, 0.14)
        MouseArea { anchors.fill: parent }          // os cliques na barra não desenham zonas
        Column {
            id: conteudo
            x: 16; y: 12
            width: barra.width - 32
            spacing: 10
            Row {
                spacing: 12
                Text { text: "Zonas"; color: Tema.c("#f6f2ff"); font.pixelSize: 18; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
                Text { text: "arraste no vazio para desenhar  ·  arraste uma zona para a mover  ·  ⤡ muda o tamanho  ·  ✕ apaga"
                       color: Tema.c("#b9b0cc"); font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
            }
            Flow {
                width: parent.width
                spacing: 8
                Repeater {
                    model: janela.modelos
                    delegate: Rectangle {
                        required property var modelData
                        width: tm.implicitWidth + 26; height: 32; radius: 16
                        color: rm.containsMouse ? Tema.rgba(1, 1, 1, 0.12) : Tema.rgba(1, 1, 1, 0.06)
                        border.color: Tema.rgba(1, 1, 1, 0.14)
                        Text { id: tm; anchors.centerIn: parent; text: modelData.nome; color: Tema.c("#f6f2ff"); font.pixelSize: 13 }
                        MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: janela.carregar(modelData.z) }
                    }
                }
                Rectangle {
                    width: tl.implicitWidth + 26; height: 32; radius: 16
                    color: rl.containsMouse ? Tema.rgba(1, 0.35, 0.35, 0.22) : Tema.rgba(1, 1, 1, 0.06)
                    border.color: Tema.rgba(1, 1, 1, 0.14)
                    Text { id: tl; anchors.centerIn: parent; text: "Limpar"; color: Tema.c("#ffb3b3"); font.pixelSize: 13 }
                    MouseArea { id: rl; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { janela.zs = []; janela.escolhida = -1; } }
                }
            }
            Item {
                width: parent.width; height: 36
                Text {
                    anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 260
                    text: zonas.mensagem !== "" ? zonas.mensagem
                          : "Para usar: arraste uma janela com <b>Shift</b> e largue-a numa zona, ou <b>Windows + Alt + 1…9</b>."
                    textFormat: Text.StyledText
                    color: zonas.mensagem !== "" ? Tema.c("#ffb3b3") : Tema.c("#b9b0cc"); font.pixelSize: 12; wrapMode: Text.WordWrap
                }
                Row {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Rectangle {
                        width: 100; height: 36; radius: 10
                        color: rc.containsMouse ? Tema.rgba(1, 1, 1, 0.12) : Tema.rgba(1, 1, 1, 0.07)
                        Text { anchors.centerIn: parent; text: "Cancelar"; color: Tema.c("#f6f2ff"); font.pixelSize: 14 }
                        MouseArea { id: rc; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Qt.quit() }
                    }
                    Rectangle {
                        width: 110; height: 36; radius: 10
                        color: rg.containsMouse ? Tema.c("#ffc58e") : janela.ambar
                        Text { anchors.centerIn: parent; text: "Guardar"; color: Tema.c("#1a1424"); font.pixelSize: 14; font.weight: Font.DemiBold }
                        MouseArea { id: rg; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: janela.guardar() }
                    }
                }
            }
        }
    }
}
