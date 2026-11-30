/*
    CarinaeOS — as zonas, enquanto se arrasta uma janela com Shift (a Gravidade diz em _CARINAE_ZONAS em que
    monitor e qual está debaixo do rato; ao largar, a janela fica nessa zona).
    As zonas vêm de ~/.config/carinaeos/zonas.conf (o editor: carinaeos-zonas). Uma janela só existe à vista
    enquanto se arrasta.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import QtQuick.Window
import CarinaeOS.Base
import "file:///usr/local/share/carinaeos/comum/tema"

Window {
    id: janela

    readonly property var info: Sistema.zonas            // [realce, x, y, l, a] ou []
    readonly property bool ativo: info.length >= 5
    readonly property int realce: ativo ? info[0] : -1
    property var lista: []

    function lerZonas() {
        const r = [];
        const txt = Sistema.lerTexto(Sistema.casa + "/.config/carinaeos/zonas.conf") || "";
        for (const l of txt.split("\n")) {
            const m = l.match(/^\s*zona\s*=\s*([\d.]+)\s+([\d.]+)\s+([\d.]+)\s+([\d.]+)/);
            if (!m) continue;
            const z = { x: parseFloat(m[1]), y: parseFloat(m[2]), w: parseFloat(m[3]), h: parseFloat(m[4]) };
            if (z.w > 0.01 && z.h > 0.01 && z.x >= 0 && z.y >= 0 && z.x + z.w <= 1.001 && z.y + z.h <= 1.001) r.push(z);
        }
        lista = r.length ? r : [{ x: 0, y: 0, w: 0.25, h: 1 }, { x: 0.25, y: 0, w: 0.5, h: 1 }, { x: 0.75, y: 0, w: 0.25, h: 1 }];
    }
    onAtivoChanged: if (ativo) lerZonas()

    x: ativo ? info[1] : 0
    y: ativo ? info[2] : 0
    width: ativo ? Math.max(1, info[3]) : 1
    height: ativo ? Math.max(1, info[4]) : 1
    visible: ativo
    flags: Qt.ToolTip | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
           | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus
    color: "transparent"
    title: "CarinaeOS Zonas"

    Rectangle { anchors.fill: parent; color: Tema.rgba(0.04, 0.03, 0.08, 0.25) }

    Repeater {
        model: janela.lista
        delegate: Rectangle {
            required property var modelData
            required property int index
            readonly property bool aceso: index === janela.realce
            x: Math.round(modelData.x * janela.width) + 6
            y: Math.round(modelData.y * janela.height) + 6
            width: Math.round(modelData.w * janela.width) - 12
            height: Math.round(modelData.h * janela.height) - 12
            radius: 14
            color: aceso ? Tema.rgba(1, 0.71, 0.43, 0.30) : Tema.rgba(1, 1, 1, 0.07)
            border.width: aceso ? 3 : 2
            border.color: aceso ? Tema.c("#ffb46e") : Tema.rgba(1, 1, 1, 0.35)
            Behavior on color { ColorAnimation { duration: 90 } }
            Text {
                anchors.centerIn: parent
                text: index + 1
                color: parent.aceso ? Tema.c("#ffd29e") : Tema.rgba(1, 1, 1, 0.55)
                font.pixelSize: Math.min(64, parent.height / 4)
                font.weight: Font.DemiBold
            }
        }
    }
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: 18
        text: "Largue a janela numa zona  ·  solte o Shift para a pousar à vontade"
        color: Tema.rgba(1, 1, 1, 0.7); font.pixelSize: 13
        style: Text.Outline; styleColor: Tema.rgba(0, 0, 0, 0.5)
    }
}
