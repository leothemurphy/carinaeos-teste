/*
    CarinaeOS — papel de parede de um ecrã (janela do tipo "desktop", fica atrás de tudo).
    O papel vem de ~/.config/carinaeos-shell.json: "papel" no ecrã principal, "papel2" nos outros.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import QtQuick.Window
import CarinaeOS.Base
import CarinaeOS.Compat as C
import "areas.js" as Areas

Window {
    id: fundo

    property var ecra
    readonly property bool principal: ecra && ecra.name === Sistema.nomePrincipal
    readonly property string papel: {
        const s = Sistema.shell || {};
        // a área de trabalho pode ter o seu (Windows+↓ › janela da área)
        let p = Areas.papel(Sistema, Sistema.area) || (principal ? (s.papel || "") : (s.papel2 || s.papel || ""));
        if (p === "") {     // sem papel escolhido: o primeiro da pasta dos papéis de parede (carinae-papeis)
            try {
                const l = JSON.parse(Sistema.lerTexto(Sistema.casa + "/.config/carinaeos/papeis.json") || "[]");
                if (Array.isArray(l) && l.length) p = l[0];
            } catch (e) {}
        }
        if (p === "") {     // nem isso: o padrão do CarinaeOS, no tamanho mais próximo do ecrã
            const w = ecra ? ecra.width * (ecra.devicePixelRatio || 1) : 1920;
            const t = w > 5120 ? "7680x4320" : w > 3840 ? "5120x2880" : w > 2560 ? "3840x2160"
                    : w > 1920 ? "2560x1440" : w > 1366 ? "1920x1080" : "1366x768";
            p = "/usr/share/wallpapers/CarinaeOS-Fusao/contents/images/" + t + ".jpg";
        }
        return p.startsWith("/") ? "file://" + p : p;
    }

    // a cópia no tamanho do ecrã (carinae-papel-reduzido): o original de 8K custava meio segundo a cada
    // troca de área. Feitas em segundo plano, uma de cada vez, para os papéis de todas as áreas.
    property int versaoReduzidos: 0
    readonly property int larguraPx: Math.round(width * (ecra ? (ecra.devicePixelRatio || 1) : 1))
    readonly property int alturaPx: Math.round(height * (ecra ? (ecra.devicePixelRatio || 1) : 1))
    readonly property string papelVisto: { versaoReduzidos; return Areas.reduzido(Sistema, papel, larguraPx, alturaPx) || papel; }
    property var filaReduzir: []
    property bool aReduzir: false
    function pedirReduzidos() {
        const lista = [papel];
        for (let n = 0; n < Sistema.numAreas; n++) {
            const p = Areas.papel(Sistema, n);
            if (p) lista.push(p.startsWith("/") ? "file://" + p : p);
        }
        for (let i = 0; i < lista.length; i++) {
            const u = lista[i];
            if (u && !Areas.reduzido(Sistema, u, larguraPx, alturaPx) && filaReduzir.indexOf(u) < 0) filaReduzir.push(u);
        }
        proximoReduzir();
    }
    function proximoReduzir() {
        if (aReduzir || !filaReduzir.length) return;
        const u = filaReduzir.shift();
        const p = u.startsWith("file://") ? u.substring(7) : u;
        if (!p.startsWith("/")) { proximoReduzir(); return; }
        aReduzir = true;
        Sistema.correr("command -v carinae-papel-reduzido >/dev/null && exec nice -n 10 carinae-papel-reduzido "
                       + larguraPx + " " + alturaPx + " " + Areas.aspas(p), function () {
            fundo.aReduzir = false;
            fundo.versaoReduzidos++;
            fundo.proximoReduzir();
        });
    }
    onPapelChanged: Qt.callLater(pedirReduzidos)
    Timer { interval: 4000; running: true; onTriggered: fundo.pedirReduzidos() }

    screen: ecra
    x: ecra ? ecra.virtualX : 0
    y: ecra ? ecra.virtualY : 0
    width: ecra ? ecra.width : 800
    height: ecra ? ecra.height : 600
    flags: Qt.FramelessWindowHint
    color: "#0e0d12"
    title: "Área de trabalho"

    // sem papel: um degradê escuro com as cores do CarinaeOS
    Rectangle {
        anchors.fill: parent
        visible: imagem.status !== Image.Ready
        gradient: Gradient {
            GradientStop { position: 0; color: "#1b1433" }
            GradientStop { position: 0.6; color: "#120f1c" }
            GradientStop { position: 1; color: "#2a1520" }
        }
    }
    Image {
        id: imagem
        anchors.fill: parent
        source: fundo.papelVisto
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        sourceSize: Qt.size(fundo.width, fundo.height)
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: (rato) => {
            if (rato.button === Qt.RightButton) menu.open(rato.x, rato.y)
            // Supernova › "Clicar no papel de parede": esconder (ou voltar a mostrar) as janelas
            else if ((Sistema.shell || {}).cliqueMesa === "esconder") Sistema.alternarMesa()
        }
    }
    C.Menu {
        id: menu
        visualParent: fundo.contentItem
        C.MenuItem { text: "Mudar o papel de parede…"; icon: "preferences-desktop-wallpaper"; onClicked: Sistema.executar("command -v carinaeos-supernova >/dev/null && exec carinaeos-supernova || exec carinaeos-configuracoes aparencia") }
        C.MenuItem { text: "Telas…"; icon: "preferences-desktop-display"; onClicked: Sistema.executar("carinae-telas") }
        C.MenuItem { text: "Zonas para organizar janelas…"; icon: "view-grid"; onClicked: Sistema.executar("carinaeos-zonas") }
        C.MenuItem { text: "Abrir o terminal aqui"; icon: "utilities-terminal"; onClicked: Sistema.executar("cd \"$HOME/Área de trabalho\" 2>/dev/null; x-terminal-emulator") }
        C.MenuItem { text: "Configurações…"; icon: "preferences-system"; onClicked: Sistema.executar("carinaeos-configuracoes") }
        C.MenuItem { separator: true }
        // a área de trabalho em que se está (Windows+↑/↓)
        C.MenuItem { section: true; text: { Sistema.shell; return "Área: " + Areas.nome(Sistema, Sistema.area); } }
        C.MenuItem { text: "Renomear esta área…"; icon: "edit-rename"; onClicked: Sistema.pedirArea("renomear " + Sistema.area) }
        C.MenuItem { text: "Papel de parede, Dock e apps desta área…"; icon: "configure"; onClicked: Sistema.pedirArea("personalizar " + Sistema.area) }
        C.MenuItem { text: "Nova área de trabalho"; icon: "list-add"; enabled: Sistema.numAreas < Areas.MAX
                     onClicked: Sistema.pedirArea("area " + (Sistema.numAreas + 1)) }
        C.MenuItem { text: "Apagar esta área (as janelas passam para outra)"; icon: "edit-delete"; visible: Sistema.numAreas > 1
                     onClicked: Sistema.pedirArea("apagar " + Sistema.area) }
        C.MenuItem { separator: true }
        C.MenuItem { text: "Recarregar o ambiente"; icon: "view-refresh"; onClicked: Sistema.executar("carinae-shell --enviar recarregar") }
    }

    Component.onCompleted: {
        Sistema.tornarFundo(fundo);
        visible = true;
    }
}
