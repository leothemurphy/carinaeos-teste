/*
    CarinaeOS — a barra de cima no visual Lótus: clara, em pílulas.
    Esquerda: o logo (menu do sistema), a data e a hora (calendário), as áreas de trabalho.
    Centro: a cápsula com a app ativa. Direita: monitores, bateria, rede, velocidade da rede, som e desligar.
    As janelinhas (calendário, central de ajustes, menu) são as de sempre: os mesmos componentes da barra antiga.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import CarinaeOS.Base
import CarinaeOS.Compat as C
import "../barra"
import "areas.js" as Areas

Window {
    id: barra

    readonly property var ecra: Qt.application.screens[Sistema.indicePrincipal]
    readonly property int altura: 44
    readonly property bool ligada: (Sistema.shell || {}).barraCima !== false
    onLigadaChanged: reservar.restart()

    // ---- modo claro / escuro (~/.config/carinaeos/aparencia.conf, escrito pelo carinae-tema) ---------
    property bool escuro: false
    function lerTema() {
        const t = Sistema.lerTexto(Sistema.casa + "/.config/carinaeos/aparencia.conf");
        const e = /tema\s*=\s*escuro/.test(t);
        if (e !== escuro) escuro = e;
    }
    Timer { interval: 2000; running: true; repeat: true; triggeredOnStart: true; onTriggered: barra.lerTema() }

    // ---- cores do Lótus ----------------------------------------------------------------------------
    readonly property color corTexto: escuro ? "#ecebf5" : "#2a2740"
    readonly property color corSuave: escuro ? "#a9a5bd" : "#6b6785"
    readonly property color corLilas: escuro ? "#b39bff" : "#7c4dff"
    readonly property color corLilasClaro: escuro ? "#5b45b0" : "#cbb8ff"
    readonly property color corPilula: escuro ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.58)
    readonly property color corPilulaSobre: escuro ? Qt.rgba(1, 1, 1, 0.17) : Qt.rgba(1, 1, 1, 0.92)
    readonly property color corBordaPilula: escuro ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.85)
    readonly property int alturaPilula: 30

    screen: ecra
    flags: Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus
    color: "transparent"
    title: "CarinaeOS Barra"
    x: ligada ? (ecra ? ecra.virtualX : 0) : -30000
    y: ligada ? (ecra ? ecra.virtualY : 0) : -30000
    width: ecra ? ecra.width : 800
    height: altura

    // ---- o vidro: o papel de parede muito reduzido (fica desfocado de graça) + um véu claro ---------
    readonly property string papel: {
        const s = Sistema.shell || {};
        let p = Areas.papel(Sistema, Sistema.area) || s.papel || "";
        if (p === "") p = "/usr/share/wallpapers/CarinaeOS-Lago/contents/images/1920x1080.jpg";
        return p.startsWith("/") ? "file://" + p : p;
    }
    Item {
        anchors.fill: parent
        clip: true
        Image {
            width: barra.width
            height: ecra ? ecra.height : 1080
            source: barra.papel
            sourceSize.width: 96          // de propósito: muito pequeno = desfocado e leve
            fillMode: Image.PreserveAspectCrop
            smooth: true
            asynchronous: true
            cache: false
        }
        Rectangle { anchors.fill: parent; color: barra.escuro ? Qt.rgba(0.06, 0.055, 0.10, 0.72) : Qt.rgba(0.93, 0.93, 0.985, 0.74) }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: barra.escuro ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.7) }
    }

    // ---- uma pílula ---------------------------------------------------------------------------------
    component Pilula: Rectangle {
        id: pil
        property bool realce: false
        readonly property bool sobre: hh.hovered
        implicitHeight: barra.alturaPilula
        radius: 10
        color: sobre || realce ? barra.corPilulaSobre : barra.corPilula
        border.width: 1
        border.color: barra.corBordaPilula
        Behavior on color { ColorAnimation { duration: 120 } }
        HoverHandler { id: hh; cursorShape: Qt.PointingHandCursor }
    }
    component Seta: Text {
        text: "▾"
        color: barra.corTexto
        font.pixelSize: 11
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    }
    component Icone: C.Icon {
        width: 16; height: 16
        isMask: true
        color: barra.corTexto
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    }

    // ================================ ESQUERDA =======================================================
    Row {
        id: esquerda
        anchors.left: parent.left
        anchors.leftMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        // o logo: o menu do sistema (o menu estrela de sempre, com o logo novo)
        Pilula {
            width: 52
            height: barra.altura - 6
            radius: 12
            C.Icon {
                anchors.centerIn: parent
                width: 28; height: 28
                source: "carinaeos-estrela"
            }
            MenuEstrela {
                anchors.fill: parent
                opacity: 0              // só o clique e o menu: o desenho é o da pílula
            }
        }

        // data e hora: o calendário de sempre
        Pilula {
            id: pilData
            width: textoData.implicitWidth + 24
            height: barra.alturaPilula
            property date agora: new Date()
            Timer { interval: 1000; running: true; repeat: true; onTriggered: pilData.agora = new Date() }
            Text {
                id: textoData
                anchors.centerIn: parent
                text: Qt.formatDateTime(pilData.agora, "yyyy-MM-dd  HH:mm")
                color: barra.corTexto
                font.pixelSize: 13
                font.weight: Font.Medium
            }
            Relogio {
                anchors.fill: parent
                opacity: 0
            }
        }

        // áreas de trabalho: 1 2 3…
        Pilula {
            id: pilAreas
            width: filaAreas.width + 10
            height: barra.alturaPilula
            Row {
                id: filaAreas
                anchors.centerIn: parent
                spacing: 4
                Repeater {
                    model: Math.max(1, Sistema.numAreas)
                    delegate: Rectangle {
                        id: ar
                        required property int index
                        readonly property bool esta: index === Sistema.area
                        width: 24; height: 22; radius: 7
                        color: esta ? barra.corLilasClaro : (ma.containsMouse ? Qt.rgba(0.49, 0.30, 1, 0.12) : "transparent")
                        border.width: esta ? 1 : 0
                        border.color: Qt.rgba(0.49, 0.30, 1, 0.35)
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Text {
                            anchors.centerIn: parent
                            text: ar.index + 1
                            color: ar.esta ? (barra.escuro ? "#ffffff" : "#3b1f9e") : barra.corTexto
                            font.pixelSize: 12
                            font.weight: ar.esta ? Font.Bold : Font.Medium
                        }
                        MouseArea {
                            id: ma
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: if (!ar.esta) Sistema.pedirArea("area " + (ar.index + 1))
                        }
                    }
                }
            }
            WheelHandler {
                onWheel: (ev) => Sistema.pedirArea(ev.angleDelta.y > 0 ? "area-acima" : "area-abaixo")
            }
        }
    }

    // ================================ CENTRO =========================================================
    Rectangle {
        id: capsula
        anchors.centerIn: parent
        // o nome da área de trabalho em que se está (o das Configurações › Áreas, ou "Área N")
        readonly property string nome: { Sistema.shell; return Areas.nome(Sistema, Sistema.area); }
        width: Math.max(72, Math.min(barra.width * 0.3, textoCapsula.implicitWidth + 36))
        height: 22
        radius: 11
        color: barra.escuro ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.35)
        border.width: 1.5
        border.color: Qt.rgba(0.49, 0.30, 1, 0.55)
        Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Text {
            id: textoCapsula
            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.width - 20)
            text: capsula.nome
            elide: Text.ElideRight
            color: barra.escuro ? "#cbbcff" : "#4a2fb8"
            font.pixelSize: 12
            font.weight: Font.DemiBold
            font.letterSpacing: 0.4
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: Sistema.alternarMesa()     // mostrar a área de trabalho / voltar
        }
    }

    // ================================ DIREITA ========================================================
    Row {
        id: direita
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        // a música a tocar: Pulsar (MPD), Carinae Tube, YouTube Music… (só quando há alguma)
        Item {
            visible: musica.ativo
            width: visible ? musica.Layout.minimumWidth : 0
            height: barra.alturaPilula + 4
            Pulsar {
                id: musica
                anchors.fill: parent
            }
        }

        // as apps em segundo plano (bandeja), só quando há alguma
        Pilula {
            visible: bandeja.implicitWidth > 4
            width: bandeja.implicitWidth + 12
            height: barra.alturaPilula
            IconesBandeja { id: bandeja; anchors.centerIn: parent; height: parent.height }
        }

        // monitores
        Pilula {
            width: linhaTela.width + 22
            height: barra.alturaPilula
            Row { id: linhaTela; anchors.centerIn: parent; spacing: 6
                Icone { source: "video-display" }
                Seta {}
            }
            MouseArea { anchors.fill: parent; onClicked: Sistema.executar("carinae-telas") }
        }

        // bateria (só nos portáteis)
        Pilula {
            id: pilBateria
            property int carga: -1
            property bool aCarregar: false
            visible: carga >= 0
            width: linhaBat.width + 22
            height: barra.alturaPilula
            function ler() {
                for (const n of ["BAT0", "BAT1", "BAT2"]) {
                    const c = Sistema.lerTexto("/sys/class/power_supply/" + n + "/capacity").trim();
                    if (c !== "") {
                        carga = parseInt(c);
                        aCarregar = Sistema.lerTexto("/sys/class/power_supply/" + n + "/status").trim() === "Charging";
                        return;
                    }
                }
                carga = -1;
            }
            Timer { interval: 30000; running: true; repeat: true; triggeredOnStart: true; onTriggered: pilBateria.ler() }
            Row { id: linhaBat; anchors.centerIn: parent; spacing: 6
                Text { text: pilBateria.carga + "%"; color: barra.corTexto; font.pixelSize: 12; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                Icone {
                    source: {
                        const n = Math.max(0, Math.min(100, Math.round(pilBateria.carga / 10) * 10));
                        return "battery-" + String(n).padStart(3, "0") + (pilBateria.aCarregar ? "-charging" : "");
                    }
                }
            }
        }

        // rede (Wi-Fi ou cabo): a central de ajustes de sempre
        Pilula {
            id: pilRede
            property string tipo: ""          // "wifi", "cabo" ou ""
            width: linhaRede.width + 22
            height: barra.alturaPilula
            function ler() {
                Sistema.correr("LC_ALL=C nmcli -t -f TYPE,STATE device 2>/dev/null", function (s) {
                    let t = "";
                    for (const l of s.split("\n")) {
                        const c = l.split(":");
                        if (c[1] === "connected") {
                            if (c[0] === "wifi") { t = "wifi"; break; }
                            if (c[0] === "ethernet") t = "cabo";
                        }
                    }
                    pilRede.tipo = t;
                });
            }
            Timer { interval: 10000; running: true; repeat: true; triggeredOnStart: true; onTriggered: pilRede.ler() }
            Row { id: linhaRede; anchors.centerIn: parent; spacing: 6
                Icone { source: pilRede.tipo === "wifi" ? "network-wireless" : pilRede.tipo === "cabo" ? "network-wired" : "network-offline" }
                Seta {}
            }
            Central {
                id: central
                comBotao: false
                anchors.fill: parent
                opacity: 0
            }
            MouseArea { anchors.fill: parent; onClicked: central.abrir() }
        }

        // velocidade da rede (MB/s, a soma de receber e enviar)
        Pilula {
            id: pilVel
            property real ultimo: -1
            property real quando: 0
            property real mbs: 0
            width: linhaVel.width + 22
            height: barra.alturaPilula
            function ler() {
                const t = Sistema.lerTexto("/proc/net/dev");
                let total = 0;
                for (const l of t.split("\n")) {
                    const m = l.match(/^\s*([^:\s]+):\s*(\d+)\s+(?:\d+\s+){7}(\d+)/);
                    if (m && m[1] !== "lo") total += Number(m[2]) + Number(m[3]);
                }
                const agora = Date.now();
                if (ultimo >= 0 && agora > quando) mbs = Math.max(0, (total - ultimo) / ((agora - quando) / 1000) / 1048576);
                ultimo = total; quando = agora;
            }
            Timer { interval: 2000; running: true; repeat: true; triggeredOnStart: true; onTriggered: pilVel.ler() }
            Row { id: linhaVel; anchors.centerIn: parent; spacing: 5
                Text { text: "⇅"; color: barra.corTexto; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
                Text {
                    text: pilVel.mbs.toFixed(1).replace(".", ",")
                    color: barra.corTexto; font.pixelSize: 12; font.weight: Font.Medium
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
            MouseArea { anchors.fill: parent; onClicked: Sistema.executar("carinaeos-monitor") }
        }

        // som: clique = central de ajustes (volume e saída), roda = mais/menos, botão do meio = silenciar
        Pilula {
            id: pilSom
            property real nivel: -1
            property bool mudo: false
            width: linhaSom.width + 22
            height: barra.alturaPilula
            function ler() {
                Sistema.correr("wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null", function (s) {
                    const m = s.match(/Volume:\s*([\d.]+)/);
                    pilSom.nivel = m ? parseFloat(m[1]) : -1;
                    pilSom.mudo = s.indexOf("MUTED") !== -1;
                });
            }
            Timer { interval: 3000; running: true; repeat: true; triggeredOnStart: true; onTriggered: pilSom.ler() }
            Row { id: linhaSom; anchors.centerIn: parent; spacing: 6
                Icone {
                    source: pilSom.mudo || pilSom.nivel <= 0 ? "audio-volume-muted"
                          : pilSom.nivel < 0.34 ? "audio-volume-low"
                          : pilSom.nivel < 0.67 ? "audio-volume-medium" : "audio-volume-high"
                }
                Seta {}
            }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                onClicked: (ev) => {
                    if (ev.button === Qt.MiddleButton)
                        Sistema.correr("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle", function () { pilSom.ler(); });
                    else central.abrir();
                }
                onWheel: (ev) => Sistema.correr("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%" + (ev.angleDelta.y > 0 ? "+" : "-"),
                                                function () { pilSom.ler(); })
            }
        }

        // desligar
        Pilula {
            width: 38
            height: barra.altura - 6
            radius: 12
            C.Icon {
                anchors.centerIn: parent
                width: 18; height: 18
                source: "system-shutdown"
                isMask: true
                color: barra.corLilas
            }
            MouseArea { anchors.fill: parent; onClicked: Sistema.executar("aurora --enviar desligar") }
        }
    }

    Timer { id: reservar; interval: 60; onTriggered: Sistema.reservar(barra, 1, barra.ligada ? barra.height : 0) }
    onWidthChanged: reservar.restart()
    onXChanged: reservar.restart()
    onYChanged: reservar.restart()

    Component.onCompleted: {
        Sistema.tornarPainel(barra, 1, ligada ? altura : 0);
        visible = true;
    }
}
