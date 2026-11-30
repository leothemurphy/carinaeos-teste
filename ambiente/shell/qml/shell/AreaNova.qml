/*
    CarinaeOS — a janela de uma área de trabalho: aparece sozinha quando se cria uma área nova (a explicar a
    novidade) e com o botão direito no indicador das áreas. Aqui escolhe-se o nome, o papel de parede, o
    modelo da Dock e com que apps a Dock começa. Tudo fica em carinaeos-shell.json "areas" (areas.js).
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import QtQuick.Window
import CarinaeOS.Base
import "areas.js" as Areas
import "file:///usr/local/share/carinaeos/comum/tema"

Window {
    id: janela

    signal fechada()
    property int area: 0
    property bool nova: false
    // o que esta área tem (cópia local: muda logo ao clicar, sem esperar que a Aurora releia o ficheiro)
    property var cfg: ({})
    readonly property bool podeApagar: Sistema.numAreas > 1
    property bool confirmar: false      // o primeiro clique em "Apagar" pede confirmação
    readonly property color ambar: Tema.c("#ffb46e")
    readonly property color texto: Tema.c("#f6f2ff")
    readonly property color suave: Tema.c("#b9b0cc")

    readonly property var ecra: Qt.application.screens[Sistema.indicePrincipal]
    width: 620
    height: Math.min(coluna.implicitHeight + 48, ecra ? ecra.height - 120 : 760)
    x: ecra ? ecra.virtualX + Math.round((ecra.width - width) / 2) : 100
    y: ecra ? ecra.virtualY + Math.round((ecra.height - height) / 2.4) : 100
    // uma janela normal sem moldura (como o Terminal); um "Dialog" sem janela-mãe o Qt prende a uma janela invisível
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"
    title: "Área de trabalho"

    property var papeis: []

    function abrir(n, eNova) {
        area = n;
        nova = eNova;
        confirmar = false;
        cfg = Areas.daArquivo(Sistema, n);
        nomeCampo.text = cfg.nome || "";       // do ficheiro (antes vinha de uma cópia atrasada e apagava o nome)
        console.log("AreaNova: a mostrar a área", n + 1, nova ? "(nova)" : "", JSON.stringify(cfg));
        try {
            const l = JSON.parse(Sistema.lerTexto(Sistema.casa + "/.config/carinaeos/papeis.json") || "[]");
            papeis = Array.isArray(l) ? l : [];
        } catch (e) { papeis = []; }
        visible = true;
        raise();
        requestActivate();
        Sistema.focarTeclado(janela);
    }
    function focarNome() {
        nomeCampo.forceActiveFocus();
        nomeCampo.selectAll();
    }
    function fechar() {
        guardarNome();
        if (!cfg.vista) mudar("vista", true);       // já foi apresentada: não volta a abrir sozinha
        visible = false;
        fechada();
    }
    function guardarNome() {
        const t = nomeCampo.text.trim();
        if (t !== (cfg.nome || "")) mudar("nome", t);
    }
    function mudar(chave, valor) {
        Areas.mudar(Sistema, area, function (a) { if (valor === undefined || valor === "") delete a[chave]; else a[chave] = valor; });
        cfg = Areas.daArquivo(Sistema, area);
        console.log("AreaNova: área", area + 1, chave, "=", JSON.stringify(valor === undefined ? null : valor), "→ gravado:", JSON.stringify(cfg[chave] === undefined ? null : cfg[chave]));
    }
    function lancadoresGerais() {
        try {
            const c = JSON.parse(Sistema.lerTexto(Sistema.casa + "/.config/carinaeos/dock.json") || "{}");
            return Array.isArray(c.launchers) ? c.launchers.slice() : [];
        } catch (e) { return []; }
    }

    Shortcut { sequences: ["Escape"]; onActivated: janela.fechar() }
    onActiveChanged: if (!active && visible) guardarNome()

    Rectangle {
        anchors.fill: parent
        radius: 18
        color: Tema.rgba(0.10, 0.09, 0.14, 0.98)
        border.color: Tema.rgba(1, 1, 1, 0.12)

        // arrastar a janela pelo fundo
        MouseArea {
            anchors.fill: parent
            property point inicio
            onPressed: (r) => inicio = Qt.point(r.x, r.y)
            onPositionChanged: (r) => { janela.x += r.x - inicio.x; janela.y += r.y - inicio.y; }
        }

        Flickable {
            anchors.fill: parent
            anchors.margins: 24
            contentHeight: coluna.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: coluna
                width: parent.width
                spacing: 18

                // ---- cabeçalho ----
                Row {
                    spacing: 14
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        Repeater {
                            model: Sistema.numAreas
                            delegate: Rectangle {
                                required property int index
                                width: index === janela.area ? 24 : 8; height: 8; radius: 4
                                color: index === janela.area ? janela.ambar : Tema.rgba(1, 1, 1, 0.3)
                            }
                        }
                    }
                    Text {
                        text: janela.nova ? "Nova área de trabalho" : "Esta área de trabalho"
                        color: janela.texto; font.pixelSize: 22; font.weight: Font.DemiBold
                    }
                }
                Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    color: janela.suave; font.pixelSize: 13; lineHeight: 1.25
                    text: janela.nova
                        ? "Uma área nova, só para o que quiser fazer aqui. Cada área guarda as suas janelas abertas: "
                          + "ao voltar para outra, encontra-a como a deixou. E cada uma pode ter o seu nome, o seu papel "
                          + "de parede, o seu modelo de Dock e os seus aplicativos na Dock (por exemplo, uma área "
                          + "\"Escritório\" só com os apps do trabalho)."
                        : "O que esta área tem de seu. O que não escolher aqui é o mesmo das outras."
                }
                // os atalhos
                Rectangle {
                    width: parent.width; height: atalhos.implicitHeight + 20; radius: 10
                    color: Tema.rgba(1, 0.71, 0.43, 0.08); border.color: Tema.rgba(1, 0.71, 0.43, 0.25)
                    Column {
                        id: atalhos
                        x: 14; y: 10; width: parent.width - 28; spacing: 4
                        Text { text: "<b>Windows + ↓ / ↑</b>   descer / subir de área (descer da última cria outra, até 4)"; color: janela.texto; font.pixelSize: 12; textFormat: Text.StyledText }
                        Text { text: "<b>Windows + Shift + ↓ / ↑</b>   levar a janela ativa junto"; color: janela.texto; font.pixelSize: 12; textFormat: Text.StyledText }
                        Text { text: "A área em que está brilha a dourado na barra de cima (ou à esquerda da barra de baixo). Botão direito lá para voltar aqui."; color: janela.suave; font.pixelSize: 12; width: parent.width; wrapMode: Text.WordWrap }
                    }
                }

                // ---- nome ----
                Column {
                    width: parent.width; spacing: 6
                    Text { text: "Nome"; color: janela.suave; font.pixelSize: 12 }
                    Rectangle {
                        width: parent.width; height: 38; radius: 9
                        color: Tema.rgba(1, 1, 1, 0.06)
                        border.color: nomeCampo.activeFocus ? janela.ambar : Tema.rgba(1, 1, 1, 0.12)
                        TextInput {
                            id: nomeCampo
                            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                            verticalAlignment: TextInput.AlignVCenter
                            color: janela.texto; font.pixelSize: 14
                            selectionColor: Tema.rgba(1, 0.71, 0.43, 0.4)
                            maximumLength: 40
                            onAccepted: janela.guardarNome()
                            onEditingFinished: janela.guardarNome()
                        }
                        Text {
                            visible: nomeCampo.text === "" && !nomeCampo.activeFocus
                            anchors.verticalCenter: parent.verticalCenter; x: 12
                            text: "Área " + (janela.area + 1) + "  (por exemplo: Escritório, Estudos, Jogos)"
                            color: Tema.rgba(1, 1, 1, 0.35); font.pixelSize: 14
                        }
                    }
                }

                // ---- papel de parede ----
                Column {
                    width: parent.width; spacing: 8
                    Text { text: "Papel de parede"; color: janela.suave; font.pixelSize: 12 }
                    Flow {
                        width: parent.width; spacing: 8
                        Opcao { texto: "O de sempre"; escolhida: !janela.cfg.papel; onEscolher: janela.mudar("papel", "") }
                        Repeater {
                            model: janela.papeis
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool escolhida: janela.cfg.papel === modelData
                                width: 112; height: 63; radius: 8; clip: true
                                color: Tema.c("#000")
                                border.width: escolhida ? 2 : 1
                                border.color: escolhida ? janela.ambar : Tema.rgba(1, 1, 1, 0.15)
                                Image {
                                    anchors.fill: parent; anchors.margins: parent.border.width
                                    source: "file://" + modelData
                                    sourceSize: Qt.size(224, 126)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: janela.mudar("papel", modelData) }
                            }
                        }
                        Opcao {
                            texto: "Outra imagem…"
                            escolhida: !!janela.cfg.papel && janela.papeis.indexOf(janela.cfg.papel) === -1
                            onEscolher: Sistema.correr("zenity --file-selection --title='Papel de parede desta área' "
                                + "--file-filter='Imagens | *.jpg *.jpeg *.png *.webp *.JPG *.PNG' 2>/dev/null "
                                + "|| kdialog --getopenfilename \"$HOME\" 'image/jpeg image/png image/webp' 2>/dev/null",
                                function (saida) { const f = String(saida || "").trim().split("\n")[0]; if (f.startsWith("/")) janela.mudar("papel", f); })
                        }
                    }
                }

                // ---- Dock (a área 1 é a principal: a Dock dela muda-se nas Configurações) ----
                Text {
                    visible: janela.area === 0
                    width: parent.width; wrapMode: Text.WordWrap
                    color: janela.suave; font.pixelSize: 12
                    text: "Esta é a área principal: a Dock dela é a das Configurações › Dock. As outras áreas podem ter uma Dock só delas."
                }
                Column {
                    visible: janela.area > 0
                    width: parent.width; spacing: 8
                    Text { text: "Modelo da Dock"; color: janela.suave; font.pixelSize: 12 }
                    Flow {
                        width: parent.width; spacing: 8
                        Repeater {
                            model: [["", "O de sempre"], ["fluent", "Padrão"], ["simples", "Sem efeitos"], ["icones", "Só ícones"],
                                    ["orbita", "Órbita"], ["glass", "Vidro"], ["windows", "Windows 11"]]
                            delegate: Opcao {
                                required property var modelData
                                texto: modelData[1]
                                escolhida: (janela.cfg.estilo || "") === modelData[0]
                                onEscolher: janela.mudar("estilo", modelData[0])
                            }
                        }
                    }
                }
                Column {
                    visible: janela.area > 0
                    width: parent.width; spacing: 8
                    Text { text: "Aplicativos na Dock desta área"; color: janela.suave; font.pixelSize: 12 }
                    Flow {
                        width: parent.width; spacing: 8
                        Opcao {
                            texto: "Os da área 1 (até mudar algo aqui)"
                            escolhida: !Array.isArray(janela.cfg.launchers)
                            onEscolher: janela.mudar("launchers", undefined)
                        }
                        Opcao {
                            texto: "Só desta área (começar com uma cópia)"
                            escolhida: Array.isArray(janela.cfg.launchers) && janela.cfg.launchers.length > 0
                            onEscolher: janela.mudar("launchers", janela.lancadoresGerais())
                        }
                        Opcao {
                            texto: "Só desta área (começar vazia)"
                            escolhida: Array.isArray(janela.cfg.launchers) && janela.cfg.launchers.length === 0
                            onEscolher: janela.mudar("launchers", [])
                        }
                    }
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap
                        color: janela.suave; font.pixelSize: 12
                        text: "O que fixar ou tirar aqui fica só nesta área (as outras não mudam). No Launchpad, botão direito num app › Enviar para a Dock › escolha a área. "
                              + "A Dock mostra também só as janelas abertas nesta área."
                    }
                }

                // ---- botões ----
                Item {
                    width: parent.width; height: 40
                    Botao {
                        visible: janela.podeApagar
                        anchors.left: parent.left
                        texto: janela.confirmar ? "Sim, apagar esta área" : "Apagar esta área"
                        perigo: true
                        onEscolher: {
                            if (!janela.confirmar) { janela.confirmar = true; return; }
                            const n = janela.area, total = Sistema.numAreas;
                            janela.visible = false;
                            Sistema.apagarArea(n);
                            Areas.apagar(Sistema, n, total);
                            janela.fechada();
                        }
                    }
                    Text {
                        visible: janela.confirmar
                        anchors.left: parent.left; anchors.leftMargin: 200
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 200 - 110
                        wrapMode: Text.WordWrap
                        text: "As janelas abertas nesta área passam para a " + (janela.area > 0 ? "anterior" : "seguinte") + "; nada é fechado."
                        color: Tema.c("#ffb3b3"); font.pixelSize: 11
                    }
                    Botao {
                        anchors.right: parent.right
                        texto: "Pronto"
                        principal: true
                        onEscolher: janela.fechar()
                    }
                }
            }
        }
    }

    component Opcao: Rectangle {
        id: op
        property string texto
        property bool escolhida: false
        signal escolher()
        width: rotulo.implicitWidth + 26; height: 34; radius: 17
        color: escolhida ? Tema.rgba(1, 0.71, 0.43, 0.16) : Tema.rgba(1, 1, 1, ratoOp.containsMouse ? 0.10 : 0.05)
        border.width: 1
        border.color: escolhida ? janela.ambar : Tema.rgba(1, 1, 1, 0.12)
        Text { id: rotulo; anchors.centerIn: parent; text: op.texto; color: op.escolhida ? janela.ambar : janela.texto; font.pixelSize: 13 }
        MouseArea { id: ratoOp; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { console.log("AreaNova: clique em", op.texto); op.escolher(); } }
    }
    component Botao: Rectangle {
        id: bt
        property string texto
        property bool principal: false
        property bool perigo: false
        signal escolher()
        width: rb.implicitWidth + 36; height: 38; radius: 10
        color: principal ? (ratoBt.containsMouse ? Tema.c("#ffc58e") : janela.ambar)
                         : perigo ? Tema.rgba(1, 0.35, 0.35, ratoBt.containsMouse ? 0.25 : 0.14)
                                  : Tema.rgba(1, 1, 1, ratoBt.containsMouse ? 0.12 : 0.07)
        Text { id: rb; anchors.centerIn: parent; text: bt.texto; color: bt.principal ? Tema.c("#1a1424") : bt.perigo ? Tema.c("#ffb3b3") : janela.texto
               font.pixelSize: 14; font.weight: Font.DemiBold }
        MouseArea { id: ratoBt; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { console.log("AreaNova: clique em", bt.texto); bt.escolher(); } }
    }
}
