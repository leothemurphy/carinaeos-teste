// CarinaeOS — Captura: a barra de comandos (Print). O ecrã fica parado; escolhe-se o que fazer:
// uma região, a janela ativa, o ecrã inteiro, daqui a uns segundos, ou gravar um vídeo.
import QtQuick
import QtQuick.Window
import "file:///usr/local/share/carinaeos/comum/tema"

Window {
    id: sel
    property string modo: "regiao"          // "regiao" ou "gravar"
    signal fotografar(int x, int y, int w, int h)
    signal gravar(int x, int y, int w, int h, string som)
    signal temporizar(int segundos)
    signal cancelado()

    visible: false
    color: Tema.c("#000000")
    title: "Captura"

    readonly property color ambar: Tema.c("#ffb347")
    readonly property color vermelho: Tema.c("#e5484d")
    // no Wayland a janela tapa só o ecrã principal: onde ele começa dentro da fotografia
    readonly property int dx: captura.wayland ? Math.max(0, Screen.virtualX - captura.origemX) : 0
    readonly property int dy: captura.wayland ? Math.max(0, Screen.virtualY - captura.origemY) : 0

    property real ax: 0; property real ay: 0
    property real bx: 0; property real by: 0
    property bool arrastando: false
    property bool temRegiao: false
    readonly property rect regiao: Qt.rect(Math.min(ax, bx), Math.min(ay, by), Math.abs(bx - ax), Math.abs(by - ay))
    property string som: captura.som

    // o ecrã inteiro (o que esta janela tapa), em coordenadas da fotografia
    function tudo() { return [dx, dy, Math.min(sel.width, captura.largura - dx), Math.min(sel.height, captura.altura - dy)]; }
    function escolhida() {
        if (temRegiao && regiao.width >= 4 && regiao.height >= 4)
            return [Math.round(regiao.x + dx), Math.round(regiao.y + dy), Math.round(regiao.width), Math.round(regiao.height)];
        return tudo();
    }
    function fotoRegiao() { const r = escolhida(); sel.fotografar(r[0], r[1], r[2], r[3]); }
    function fotoTudo() { const r = tudo(); sel.fotografar(r[0], r[1], r[2], r[3]); }
    function fotoJanela() {
        const j = captura.janelaAtiva();
        if (j.length === 4) sel.fotografar(j[0] - captura.origemX, j[1] - captura.origemY, j[2], j[3]);
        else fotoTudo();
    }
    function comecarGravacao() {
        if (!gravador.temFfmpeg) { gravador.instalarFfmpeg(); return; }
        const r = escolhida();
        sel.gravar(r[0], r[1], r[2], r[3], sel.som);
    }

    // a fotografia do ecrã, parada
    Image {
        x: -sel.dx; y: -sel.dy
        width: captura.largura; height: captura.altura
        source: "image://captura/base/" + captura.versao
        cache: false
        smooth: false
    }

    // escurece tudo menos a região escolhida
    Item {
        anchors.fill: parent
        readonly property rect r: sel.temRegiao ? sel.regiao : Qt.rect(0, 0, 0, 0)
        readonly property color sombra: Tema.rgba(0, 0, 0, 0.42)
        Rectangle { x: 0; y: 0; width: parent.width; height: parent.r.y; color: parent.sombra }
        Rectangle { x: 0; y: parent.r.y + parent.r.height; width: parent.width; height: parent.height - y; color: parent.sombra }
        Rectangle { x: 0; y: parent.r.y; width: parent.r.x; height: parent.r.height; color: parent.sombra }
        Rectangle { x: parent.r.x + parent.r.width; y: parent.r.y; width: parent.width - x; height: parent.r.height; color: parent.sombra }
    }
    Rectangle {
        visible: sel.temRegiao
        x: sel.regiao.x - 1; y: sel.regiao.y - 1
        width: sel.regiao.width + 2; height: sel.regiao.height + 2
        color: "transparent"
        border.color: sel.modo === "gravar" ? sel.vermelho : sel.ambar; border.width: 2
    }
    Rectangle {
        visible: sel.temRegiao
        x: Math.min(sel.regiao.x, sel.width - width - 8)
        y: sel.regiao.y > 36 ? sel.regiao.y - 32 : sel.regiao.y + sel.regiao.height + 6
        width: tamanho.implicitWidth + 16; height: 26; radius: 6
        color: Tema.c("#e01b1a22")
        Text { id: tamanho; anchors.centerIn: parent; color: Tema.c("#ffffff"); font.pixelSize: 13; font.family: "Inter"
               text: Math.round(sel.regiao.width) + " × " + Math.round(sel.regiao.height) }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.CrossCursor
        onPressed: (m) => { sel.ax = m.x; sel.ay = m.y; sel.bx = m.x; sel.by = m.y; sel.arrastando = true; sel.temRegiao = true; }
        onPositionChanged: (m) => { if (sel.arrastando) { sel.bx = m.x; sel.by = m.y; } }
        onReleased: {
            sel.arrastando = false;
            if (sel.regiao.width < 4 || sel.regiao.height < 4) { sel.temRegiao = false; return; }
            // fotografia: largar o botão já tira; vídeo: confirma-se no botão (para escolher o som)
            if (sel.modo === "regiao") sel.fotoRegiao();
        }
        onDoubleClicked: sel.modo === "regiao" ? sel.fotoTudo() : sel.comecarGravacao()
    }

    // ---- a barra de comandos (em cima, ao centro; some enquanto se arrasta) ------------------------------
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 28
        spacing: 8
        visible: !sel.arrastando

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: barra.implicitWidth + 16; height: 56; radius: 16
            color: Tema.c("#f21b1a22")
            border.color: Tema.rgba(1, 1, 1, 0.12)
            Row {
                id: barra
                anchors.centerIn: parent
                spacing: 4
                Botao { glifo: "⬚"; rotulo: "Região"; ativo: sel.modo === "regiao"; onClicado: sel.modo = "regiao" }
                Botao { glifo: "▢"; rotulo: "Janela"; onClicado: sel.fotoJanela() }
                Botao { glifo: "⛶"; rotulo: "Ecrã inteiro"; onClicado: sel.fotoTudo() }
                Separador {}
                Botao { glifo: "⏱"; rotulo: "3 s"; onClicado: sel.temporizar(3) }
                Botao { glifo: "⏱"; rotulo: "10 s"; onClicado: sel.temporizar(10) }
                Separador {}
                Botao { glifo: "●"; corGlifo: sel.vermelho; rotulo: "Gravar vídeo"; ativo: sel.modo === "gravar"; onClicado: sel.modo = "gravar" }
                Separador {}
                Botao { glifo: "✕"; rotulo: ""; onClicado: sel.cancelado() }
            }
        }

        // com "Gravar vídeo": o som e o botão de começar
        Rectangle {
            visible: sel.modo === "gravar"
            anchors.horizontalCenter: parent.horizontalCenter
            width: linhaGravar.implicitWidth + 24; height: 50; radius: 14
            color: Tema.c("#f21b1a22")
            border.color: Tema.rgba(1, 1, 1, 0.12)
            Row {
                id: linhaGravar
                anchors.centerIn: parent
                spacing: 6
                Text { anchors.verticalCenter: parent.verticalCenter; text: "Som:"; color: Tema.c("#a8a3b6"); font.pixelSize: 13; rightPadding: 4 }
                Repeater {
                    model: [["nenhum", "Sem som"], ["computador", "Do computador"], ["microfone", "Microfone"], ["ambos", "Os dois"]]
                    delegate: Rectangle {
                        required property var modelData
                        anchors.verticalCenter: parent.verticalCenter
                        width: rot.implicitWidth + 20; height: 30; radius: 15
                        color: sel.som === modelData[0] ? sel.ambar : Tema.rgba(1, 1, 1, 0.08)
                        Text { id: rot; anchors.centerIn: parent; text: modelData[1]; font.pixelSize: 13
                               color: sel.som === modelData[0] ? Tema.c("#1b1030") : Tema.c("#ffffff") }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sel.som = modelData[0] }
                    }
                }
                Item { width: 10; height: 1 }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: rotG.implicitWidth + 28; height: 34; radius: 17
                    color: gravador.temFfmpeg ? sel.vermelho : Tema.rgba(1, 1, 1, 0.15)
                    Text { id: rotG; anchors.centerIn: parent; color: Tema.c("#ffffff"); font.pixelSize: 14; font.weight: Font.DemiBold
                           text: !gravador.temFfmpeg ? "Instalar o ffmpeg (para gravar)"
                                 : sel.temRegiao ? "● Gravar esta região" : "● Gravar o ecrã todo" }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sel.comecarGravacao() }
                }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: gravador.erro !== "" ? gravador.erro
                  : sel.modo === "gravar" ? "Arraste para escolher a parte a gravar, ou grave o ecrã todo · Esc: cancelar"
                  : "Arraste para escolher a região · clique duplo: ecrã inteiro · Esc: cancelar"
            color: gravador.erro !== "" ? Tema.c("#ffb0b0") : Tema.c("#e8e2f4")
            font.pixelSize: 13; font.family: "Inter"
            style: Text.Outline; styleColor: Tema.c("#a0000000")
        }
    }

    Item {
        focus: true
        Keys.onEscapePressed: sel.cancelado()
        Keys.onReturnPressed: sel.modo === "regiao" ? sel.fotoRegiao() : sel.comecarGravacao()
        Keys.onEnterPressed: sel.modo === "regiao" ? sel.fotoRegiao() : sel.comecarGravacao()
    }

    component Botao: Rectangle {
        id: b
        property string glifo: ""
        property string rotulo: ""
        property color corGlifo: Tema.c("#ffffff")
        property bool ativo: false
        signal clicado()
        width: conteudo.implicitWidth + 22; height: 40; radius: 10
        color: ativo ? Tema.rgba(1, 0.7, 0.28, 0.22) : area.containsMouse ? Tema.rgba(1, 1, 1, 0.08) : "transparent"
        border.color: ativo ? sel.ambar : "transparent"
        Row {
            id: conteudo
            anchors.centerIn: parent
            spacing: 7
            Text { anchors.verticalCenter: parent.verticalCenter; text: b.glifo; color: b.corGlifo; font.pixelSize: 16 }
            Text { anchors.verticalCenter: parent.verticalCenter; text: b.rotulo; visible: b.rotulo !== ""
                   color: Tema.c("#ffffff"); font.pixelSize: 13; font.family: "Inter" }
        }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicado() }
    }
    component Separador: Rectangle { width: 1; height: 28; anchors.verticalCenter: parent.verticalCenter; color: Tema.rgba(1, 1, 1, 0.14) }
}
