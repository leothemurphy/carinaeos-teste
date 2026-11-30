// CarinaeOS — Teclado no ecrã (disposição portuguesa). A janela não fica com o teclado: cada tecla vai para
// a janela que se estava a usar. Shift, Ctrl, Alt, AltGr e Windows valem para a tecla seguinte (carregar
// duas vezes no Shift prende-o).
import QtQuick
import QtQuick.Window
import "file:///usr/local/share/carinaeos/comum/tema"

Window {
    id: janela
    visible: true
    title: "Teclado no ecrã"
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.WindowDoesNotAcceptFocus
    color: "transparent"
    readonly property real u: Math.max(30, Math.min(58, (Screen.width * 0.72) / 15.2))   // a largura de uma tecla
    width: Math.round(u * 15.2 + 24)
    height: Math.round(u * 5 + 5 * 6 + 60)
    x: Screen.virtualX + (Screen.width - width) / 2
    y: Screen.virtualY + Screen.height - height - 8

    readonly property color ambar: Tema.c("#ffb347")
    property bool shift: false
    property bool shiftPreso: false
    property bool caps: false
    property bool ctrl: false
    property bool alt: false
    property bool altgr: false
    property bool superTecla: false

    // [rótulo, rótulo com Shift, tecla (nome X/xkb), largura em teclas]
    readonly property var linhas: [
        [["\\", "|", "backslash"], ["1", "!", "1"], ["2", "\"", "2"], ["3", "#", "3"], ["4", "$", "4"], ["5", "%", "5"],
         ["6", "&", "6"], ["7", "/", "7"], ["8", "(", "8"], ["9", ")", "9"], ["0", "=", "0"], ["'", "?", "apostrophe"],
         ["«", "»", "guillemotleft"], ["⌫", "⌫", "BackSpace", 2.2]],
        [["Tab ⇥", "Tab ⇥", "Tab", 1.5], ["q"], ["w"], ["e"], ["r"], ["t"], ["y"], ["u"], ["i"], ["o"], ["p"],
         ["+", "*", "plus"], ["´", "`", "dead_acute"], ["↵", "↵", "Return", 1.7]],
        [["Caps", "Caps", "Caps_Lock", 1.8], ["a"], ["s"], ["d"], ["f"], ["g"], ["h"], ["j"], ["k"], ["l"],
         ["ç", "Ç", "ccedilla"], ["º", "ª", "masculine"], ["~", "^", "dead_tilde"], ["↵", "↵", "Return", 1.4]],
        [["⇧ Shift", "⇧ Shift", "#shift", 1.4], ["<", ">", "less"], ["z"], ["x"], ["c"], ["v"], ["b"], ["n"], ["m"],
         [",", ";", "comma"], [".", ":", "period"], ["-", "_", "minus"], ["⇧ Shift", "⇧ Shift", "#shift", 1.6], ["↑", "↑", "Up"]],
        [["Ctrl", "Ctrl", "#ctrl", 1.4], ["⊞", "⊞", "#super", 1.2], ["Alt", "Alt", "#alt", 1.2], ["", "", "space", 5.6],
         ["AltGr", "AltGr", "#altgr", 1.3], ["Esc", "Esc", "Escape", 1.1], ["←", "←", "Left"], ["↓", "↓", "Down"],
         ["→", "→", "Right"], ["Del", "Del", "Delete", 1.0]]
    ]

    function rotulo(t) {
        const letra = t.length === 1;
        if (letra) return (shift !== caps) ? t[0].toUpperCase() : t[0];
        return shift ? t[1] : t[0];
    }

    function carregar(t) {
        const k = t.length === 1 ? t[0] : t[2];
        if (k === "#shift") { if (shift && !shiftPreso) shiftPreso = true; else { shift = !shift; shiftPreso = false; } return; }
        if (k === "#ctrl") { ctrl = !ctrl; return; }
        if (k === "#alt") { alt = !alt; return; }
        if (k === "#altgr") { altgr = !altgr; return; }
        if (k === "#super") { superTecla = !superTecla; return; }
        let m = [];
        if (ctrl) m.push("ctrl");
        if (alt) m.push("alt");
        if (superTecla) m.push("super");
        if (altgr) m.push("altgr");
        if (shift) m.push("shift");
        teclas.enviar(m.concat([k]).join("+"));
        if (k === "Caps_Lock") caps = !caps;
        // os modificadores valem só para esta tecla (o Shift preso fica)
        ctrl = false; alt = false; altgr = false; superTecla = false;
        if (!shiftPreso) shift = false;
    }

    function ativo(k) {
        return (k === "#shift" && shift) || (k === "#ctrl" && ctrl) || (k === "#alt" && alt)
            || (k === "#altgr" && altgr) || (k === "#super" && superTecla) || (k === "Caps_Lock" && caps);
    }

    Rectangle {
        anchors.fill: parent
        radius: 16
        color: Tema.rgba(0.08, 0.07, 0.12, 0.96)
        border.color: Tema.rgba(1, 1, 1, 0.12)

        // a pega: arrastar para mudar o teclado de sítio; × fecha
        Item {
            id: pega
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 30
            Rectangle { anchors.centerIn: parent; width: 60; height: 5; radius: 3; color: Tema.rgba(1, 1, 1, 0.25) }
            Text {
                anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                text: "Teclado no ecrã" + (janela.shiftPreso ? "  ·  Shift preso" : "")
                color: Tema.rgba(1, 1, 1, 0.55); font.pixelSize: 12
            }
            MouseArea {
                anchors.fill: parent
                onPressed: janela.startSystemMove()
                cursorShape: Qt.SizeAllCursor
            }
            Text {
                anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                text: "✕"; color: fechar.containsMouse ? janela.ambar : Tema.rgba(1, 1, 1, 0.7); font.pixelSize: 15
                MouseArea { id: fechar; anchors.fill: parent; anchors.margins: -8; hoverEnabled: true; onClicked: Qt.quit() }
            }
        }

        Column {
            anchors { left: parent.left; right: parent.right; top: pega.bottom; leftMargin: 12; rightMargin: 12 }
            spacing: 6
            Repeater {
                model: janela.linhas
                Row {
                    id: linha
                    required property var modelData
                    spacing: 6
                    Repeater {
                        model: linha.modelData
                        Rectangle {
                            id: tecla
                            required property var modelData
                            readonly property string nome: modelData.length === 1 ? modelData[0] : modelData[2]
                            readonly property bool aceso: janela.ativo(nome)
                            width: Math.round(janela.u * (modelData.length > 3 ? modelData[3] : 1) - 6)
                            height: janela.u
                            radius: 9
                            color: toque.pressed ? janela.ambar
                                 : aceso ? Tema.rgba(1, 0.70, 0.28, 0.35)
                                 : toque.containsMouse ? Tema.rgba(1, 1, 1, 0.16) : Tema.rgba(1, 1, 1, 0.09)
                            border.color: aceso ? janela.ambar : Tema.rgba(1, 1, 1, 0.08)
                            Text {
                                anchors.centerIn: parent
                                text: janela.rotulo(tecla.modelData)
                                color: toque.pressed ? Tema.c("#1b1030") : Tema.c("#ffffff")
                                font.pixelSize: tecla.modelData.length > 3 ? janela.u * 0.30 : janela.u * 0.40
                            }
                            MouseArea {
                                id: toque
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: janela.carregar(tecla.modelData)
                                // carregar e segurar nas teclas que se repetem (apagar, setas, espaço)
                                onPressAndHold: if (["BackSpace", "Delete", "Left", "Right", "Up", "Down", "space"].indexOf(tecla.nome) >= 0) repetir.start()
                                onReleased: repetir.stop()
                                Timer { id: repetir; interval: 90; repeat: true; onTriggered: janela.carregar(tecla.modelData) }
                            }
                        }
                    }
                }
            }
        }
    }
}
