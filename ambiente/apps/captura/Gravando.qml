// CarinaeOS — Captura: o pequeno controlo enquanto se grava o ecrã (● tempo · ■ Parar)
import QtQuick
import QtQuick.Window
import "file:///usr/local/share/carinaeos/comum/tema"

Window {
    id: g
    property var regiao: [0, 0, 0, 0]
    visible: true
    width: linha.implicitWidth + 24; height: 44
    color: "transparent"
    title: "A gravar o ecrã"
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool | Qt.WindowDoesNotAcceptFocus
    // no canto de cima à direita do ecrã (fora do caminho)
    x: Screen.virtualX + Screen.width - width - 24
    y: Screen.virtualY + 40

    function tempo(s) {
        const m = Math.floor(s / 60), r = s % 60;
        return (m < 10 ? "0" : "") + m + ":" + (r < 10 ? "0" : "") + r;
    }

    Rectangle {
        anchors.fill: parent
        radius: 22
        color: Tema.c("#f01b1a22")
        border.color: Tema.rgba(1, 1, 1, 0.14)
        Row {
            id: linha
            anchors.centerIn: parent
            spacing: 12
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 12; height: 12; radius: 6; color: Tema.c("#e5484d")
                SequentialAnimation on opacity { loops: Animation.Infinite; running: gravador.gravando
                    NumberAnimation { to: 0.25; duration: 600 } NumberAnimation { to: 1; duration: 600 } }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: gravador.gravando ? g.tempo(gravador.segundos) : (gravador.erro !== "" ? gravador.erro : "A preparar…")
                color: Tema.c("#ffffff"); font.pixelSize: 15; font.family: "Inter"; font.weight: Font.DemiBold
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: rot.implicitWidth + 22; height: 30; radius: 15
                color: area.containsMouse ? Tema.c("#ff5f63") : Tema.c("#e5484d")
                Text { id: rot; anchors.centerIn: parent; text: "■ Parar"; color: Tema.c("#ffffff"); font.pixelSize: 13; font.weight: Font.DemiBold }
                MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: gravador.parar() }
            }
        }
    }
}
