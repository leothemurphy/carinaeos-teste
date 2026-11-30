/*
    CarinaeOS — em que área de trabalho se está: um ponto por área, a atual acesa a dourado (com brilho).
    Clique: ir para essa área. Botão direito: a janela da área (nome, papel de parede, Dock).
    Na barra de cima; sem ela, à esquerda da barra de baixo (modelo Windows 11).
    Só aparece quando há mais de uma área (Windows+↓ na última cria outra).
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import CarinaeOS.Base
import CarinaeOS.Compat as C
import "../shell/areas.js" as Areas
import "file:///usr/local/share/carinaeos/comum/tema"

Item {
    id: ind
    property int altura: 30
    property bool comNome: true             // o nome da área atual ao lado dos pontos
    readonly property int num: Sistema.numAreas
    visible: num > 1
    implicitWidth: visible ? fila.width + 8 : 0
    implicitHeight: altura

    // botão direito numa área (ou no nome): renomear, personalizar, apagar
    property int areaDoMenu: 0
    function abrirMenu(n, item, x, y) {
        areaDoMenu = n;
        const p = item.mapToItem(ind, x, y);
        menu.open(Math.round(p.x), Math.round(p.y));
    }
    C.Menu {
        id: menu
        visualParent: ind
        C.MenuItem { section: true; text: { Sistema.shell; return Areas.nome(Sistema, ind.areaDoMenu); } }
        C.MenuItem { text: "Ir para esta área"; icon: "go-jump"; visible: ind.areaDoMenu !== Sistema.area
                     onClicked: Sistema.pedirArea("area " + (ind.areaDoMenu + 1)) }
        C.MenuItem { text: "Renomear…"; icon: "edit-rename"; onClicked: Sistema.pedirArea("renomear " + ind.areaDoMenu) }
        C.MenuItem { text: "Papel de parede, Dock e apps…"; icon: "configure"; onClicked: Sistema.pedirArea("personalizar " + ind.areaDoMenu) }
        C.MenuItem { separator: true }
        C.MenuItem { text: "Nova área de trabalho"; icon: "list-add"; enabled: Sistema.numAreas < Areas.MAX
                     onClicked: Sistema.pedirArea("area " + (Sistema.numAreas + 1)) }
        C.MenuItem { text: "Apagar esta área (as janelas passam para outra)"; icon: "edit-delete"; enabled: Sistema.numAreas > 1
                     onClicked: Sistema.pedirArea("apagar " + ind.areaDoMenu) }
    }

    Row {
        id: fila
        anchors.verticalCenter: parent.verticalCenter
        x: 4
        spacing: 7

        Repeater {
            model: ind.num
            delegate: Item {
                id: ponto
                required property int index
                readonly property bool esta: index === Sistema.area
                width: esta ? 26 : 10
                height: 18
                Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                // a luz dourada: um halo à volta da área atual (parado: uma animação contínua gastava CPU sempre)
                Rectangle {
                    anchors.centerIn: barrinha
                    width: barrinha.width + 12; height: barrinha.height + 12; radius: height / 2
                    color: Tema.rgba(1, 0.71, 0.43, 0.16)
                    visible: ponto.esta
                }
                Rectangle {
                    id: barrinha
                    anchors.centerIn: parent
                    width: parent.width; height: 8; radius: 4
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: ponto.esta ? Tema.c("#ffd29e") : Tema.rgba(1, 1, 1, rato.containsMouse ? 0.6 : 0.32) }
                        GradientStop { position: 1; color: ponto.esta ? Tema.c("#ff9f4a") : Tema.rgba(1, 1, 1, rato.containsMouse ? 0.6 : 0.32) }
                    }
                }
                MouseArea {
                    id: rato
                    anchors.fill: parent
                    anchors.margins: -3
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: (r) => {
                        if (r.button === Qt.RightButton) ind.abrirMenu(ponto.index, ponto, r.x, r.y);
                        else if (!ponto.esta) Sistema.pedirArea("area " + (ponto.index + 1));
                    }
                }
            }
        }
        Text {
            visible: ind.comNome
            anchors.verticalCenter: parent.verticalCenter
            text: { Sistema.shell; return Areas.nome(Sistema, Sistema.area); }
            color: Tema.c("#ffd29e")
            font.pixelSize: 12
            font.weight: Font.DemiBold
            leftPadding: 2
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: (r) => ind.abrirMenu(Sistema.area, parent, r.x, r.y)
            }
        }
    }
}
