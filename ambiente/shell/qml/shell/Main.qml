/*
    CarinaeOS — o ambiente: um papel de parede por ecrã, a barra de cima e a Dock no ecrã principal.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import QtQuick.Window
import QtQml.Models
import CarinaeOS.Base

QtObject {
    id: ambiente

    property var fundos: Instantiator {
        model: Qt.application.screens
        delegate: Fundo {
            required property var modelData
            ecra: modelData
        }
    }
    // visual Lótus (a barra antiga continua em Barra.qml)
    property var barra: BarraLotus {}
    property var dock: JanelaDock {}
    property var avisos: Avisos {}
    property var desligar: Desligar {}
    property var alternar: Alternar {}
    property var cursorGrande: CursorGrande {}
    // áreas de trabalho: a animação de Windows+↑/↓, a janela de boas-vindas de uma área nova
    property var trocaArea: TrocaArea {}
    // as zonas, enquanto se arrasta uma janela com Shift (editor: carinaeos-zonas)
    property var zonas: Zonas {}

    // o canto superior esquerdo (Supernova › Canto superior esquerdo)
    property var canto: Connections {
        target: Sistema
        function onCantoAtivado() {
            const a = (Sistema.shell || {}).canto || "";
            if (a === "visao" || a === "janelas") ambiente.alternar.abrirVisao();
            else if (a === "mesa") Sistema.alternarMesa();
            else if (a === "bloquear") Sistema.executar("carinae-sessao bloquear");
            else if (a === "lancador") Sistema.executar("aurora --enviar lancador");
        }
    }
}
