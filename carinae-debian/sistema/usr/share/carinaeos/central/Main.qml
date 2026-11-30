// CarinaeOS - Central: todas as ferramentas num só lugar
import QtQuick
import QtQuick.Controls
import "file:///usr/local/share/carinaeos/comum/tema"

ApplicationWindow {
    id: janela
    width: 1100; height: 740
    minimumWidth: 860; minimumHeight: 560
    visible: true
    title: "Central CarinaeOS"
    color: Tema.c("#0c0a14")
    font.family: "Inter"; font.pixelSize: 14

    readonly property color ambar: Tema.c("#ffb46e")
    readonly property color rosa: Tema.c("#ff6f91")
    readonly property color texto: Tema.c("#f6f2ff")
    readonly property color suave: Tema.c("#b9b0cc")
    // botão em pílula (página Celular)
    component Pilula: Rectangle {
        id: pil
        property string texto: ""
        property bool principal: false
        signal carregado()
        width: tPil.implicitWidth + 32; height: 36; radius: 18
        color: principal ? janela.ambar : Tema.rgba(1, 1, 1, mPil.containsMouse ? 0.13 : 0.08)
        opacity: central.ocupado ? 0.5 : 1
        Text { id: tPil; anchors.centerIn: parent; text: pil.texto; color: pil.principal ? Tema.c("#1a0f14") : janela.texto; font.weight: pil.principal ? Font.Bold : Font.Normal }
        MouseArea { id: mPil; anchors.fill: parent; hoverEnabled: true; enabled: !central.ocupado; cursorShape: Qt.PointingHandCursor; onClicked: pil.carregado() }
    }
    property string pagina: central.paginaInicial || "inicio"
    function carregar() {
        if (pagina === "calendarios") central.lerCalendarios()
        if (pagina === "drivers") central.lerHardware()
        if (pagina === "ssh" || pagina === "firewall") central.lerSSH()
        if (pagina === "jogos") central.lerJogos()
        if (pagina === "celular") central.lerCelular()
        if (pagina === "windows") central.lerWindows()
        if (pagina === "clipboard") central.lerHistorico()
        if (pagina === "entrada") central.lerPapeis()
    }
    onPaginaChanged: carregar()
    Component.onCompleted: carregar()

    function abrirFerramenta(f) {
        if (f.pagina) janela.pagina = f.pagina
        else central.abrir(f.cmd)
    }

    Image { anchors.fill: parent; source: "file:///usr/share/backgrounds/carinaeos/eta-carinae.jpg"; fillMode: Image.PreserveAspectCrop; asynchronous: true }
    Rectangle { anchors.fill: parent; color: Tema.c("#0c0a14"); opacity: 0.86 }

    // ---- barra lateral ------------------------------------------------------------------------------
    Rectangle {
        id: lado
        width: 250; height: parent.height
        color: Tema.rgba(1, 1, 1, 0.04)
        Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Tema.rgba(1, 1, 1, 0.07) }
        Column {
            x: 14; y: 20; width: parent.width - 28; spacing: 3
            Row {
                spacing: 12; leftPadding: 6; bottomPadding: 18
                Image { source: "image://icone/carinaeos"; width: 40; height: 40; sourceSize: Qt.size(80, 80) }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Text { text: "Central"; color: janela.texto; font.pixelSize: 19; font.weight: Font.Bold }
                    Text { text: "CarinaeOS"; color: janela.suave; font.pixelSize: 12 }
                }
            }
            Repeater {
                model: [{ id: "inicio", nome: "Todas as ferramentas", icone: "view-app-grid" }].concat(central.ferramentas.filter(f => f.pagina))
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool ativo: janela.pagina === (modelData.pagina || modelData.id)
                    width: parent.width; height: 38; radius: 10
                    color: ativo ? Tema.rgba(1, 0.62, 0.45, 0.24) : (lm.containsMouse ? Tema.rgba(1, 1, 1, 0.05) : "transparent")
                    Row {
                        x: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                        Image { source: "image://icone/" + modelData.icone; width: 20; height: 20; sourceSize: Qt.size(40, 40) }
                        Text { text: modelData.nome; color: janela.texto; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
                    }
                    MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: janela.pagina = modelData.pagina || modelData.id }
                }
            }
        }
    }

    // ---- aviso -----------------------------------------------------------------------------------
    Rectangle {
        id: aviso
        visible: central.mensagem !== ""
        z: 5
        anchors.bottom: parent.bottom; anchors.bottomMargin: 18
        x: lado.width + (parent.width - lado.width - width) / 2
        width: Math.min(620, avisoTxt.implicitWidth + 60); height: 44; radius: 22
        color: Tema.c("#2a2140"); border.color: Tema.rgba(1, 0.7, 0.45, 0.4)
        Row {
            anchors.centerIn: parent; spacing: 10
            BusyIndicator { running: central.ocupado; visible: central.ocupado; width: 22; height: 22 }
            Text { id: avisoTxt; text: central.mensagem; color: janela.texto; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter
                   width: Math.min(implicitWidth, 540); elide: Text.ElideRight }
        }
    }

    // ---- Secure Boot: o código para o ecrã azul (MOK) do próximo arranque --------------------------
    Rectangle {
        visible: central.codigoMok !== ""
        z: 20
        anchors.fill: parent
        color: Tema.rgba(0, 0, 0, 0.55)
        MouseArea { anchors.fill: parent }
        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width - 60, 560)
            height: colMok.implicitHeight + 48
            radius: 20
            color: Tema.c("#211a33")
            border.color: Tema.rgba(1, 0.7, 0.45, 0.4)
            Column {
                id: colMok
                x: 28; y: 24; width: parent.width - 56
                spacing: 12
                Text { text: "Falta um passo para o Secure Boot"; color: janela.texto; font.pixelSize: 20; font.weight: Font.DemiBold }
                Text {
                    width: parent.width; wrapMode: Text.Wrap; color: janela.suave; font.pixelSize: 13
                    text: "O controlador da placa de vídeo está assinado com uma chave deste computador. Para o firmware a aceitar, "
                        + "reinicie e, na tela azul que aparece (tem só 10 segundos, pressione uma tecla):"
                }
                Text {
                    width: parent.width; wrapMode: Text.Wrap; color: janela.texto; font.pixelSize: 14; textFormat: Text.StyledText
                    text: "1. <b>Enroll MOK</b> › <b>Continue</b> › <b>Yes</b><br>2. Escreva o código abaixo (não aparece nada enquanto escreve)<br>3. <b>Reboot</b>"
                }
                Rectangle {
                    width: parent.width; height: 74; radius: 14
                    color: Tema.rgba(1, 1, 1, 0.07)
                    Text {
                        anchors.centerIn: parent
                        text: central.codigoMok.replace(/(\d{4})(\d{4})/, "$1 $2")
                        color: Tema.c("#ffb46e"); font.pixelSize: 38; font.weight: Font.Bold; font.letterSpacing: 4
                    }
                }
                Text {
                    width: parent.width; wrapMode: Text.Wrap; color: janela.suave; font.pixelSize: 12
                    text: "Tire uma foto do código. Se a tela azul passar sem registrar, o pedido fica válido: volte à Central › Drivers e peça de novo."
                }
                Row {
                    anchors.right: parent.right
                    spacing: 10
                    Button { text: "Reiniciar agora"; onClicked: central.abrir("qdbus6 org.kde.LogoutPrompt /LogoutPrompt promptReboot") }
                    Button { text: "Entendi"; highlighted: true; onClicked: central.esquecerMok() }
                }
            }
        }
    }

    // ---- paginas ----------------------------------------------------------------------------------
    ScrollView {
        id: area
        x: lado.width; width: parent.width - lado.width; height: parent.height
        contentWidth: availableWidth; clip: true

        Column {
            id: conteudo
            width: area.availableWidth
            padding: 34; spacing: 18
            readonly property real largura: width - 68

            // ===== inicio =====
            Column {
                visible: janela.pagina === "inicio"
                width: conteudo.largura; spacing: 22
                Text { text: "Tudo o que o CarinaeOS tem"; color: janela.texto; font.pixelSize: 30; font.weight: Font.Bold }
                Flow {
                    width: parent.width; spacing: 14
                    Repeater {
                        model: central.ferramentas
                        delegate: Rectangle {
                            required property var modelData
                            width: Math.floor((conteudo.largura - 30) / 3); height: 104; radius: 20
                            color: fm.containsMouse ? Tema.rgba(1, 1, 1, 0.09) : Tema.rgba(1, 1, 1, 0.05)
                            border.color: fm.containsMouse ? Tema.rgba(1, 0.72, 0.45, 0.5) : Tema.rgba(1, 1, 1, 0.08)
                            Behavior on color { ColorAnimation { duration: 150 } }
                            Image { x: 18; anchors.verticalCenter: parent.verticalCenter; source: "image://icone/" + modelData.icone
                                    width: 52; height: 52; sourceSize: Qt.size(104, 104) }
                            Column {
                                x: 84; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 100; spacing: 3
                                Text { text: modelData.nome; color: janela.texto; font.pixelSize: 15; font.weight: Font.DemiBold; width: parent.width; elide: Text.ElideRight }
                                Text { text: modelData.desc; color: janela.suave; font.pixelSize: 12; width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
                            }
                            MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: janela.abrirFerramenta(modelData) }
                        }
                    }
                }
            }

            // ===== calendarios =====
            Column {
                visible: janela.pagina === "calendarios"
                width: conteudo.largura; spacing: 16
                Text { text: "Calendários"; color: janela.texto; font.pixelSize: 30; font.weight: Font.Bold }
                Text { width: parent.width; wrapMode: Text.WordWrap; color: janela.suave
                       text: central.carinae
                             ? "Os eventos dos calendários que adicionar aqui aparecem na agenda do relógio da barra de cima, com os lembretes que tinham no calendário original, e são atualizados de 30 em 30 minutos. São só para ver: para criar um evento, clique no relógio da barra."
                             : "Os eventos aparecem no Calendário e ao clicar no relógio da barra de cima." }
                Row {
                    visible: !central.carinae      // contas pelo Akonadi do KDE: só no Plasma
                    spacing: 14
                    Repeater {
                        model: [
                            { id: "google", t: "Conta Google", d: "Ler e criar eventos. Abre a página do Google para entrar e autorizar.", i: "google" },
                            { id: "caldav", t: "iCloud (Apple) e outros", d: "CalDAV: use o seu Apple ID e uma “senha específica de app” (appleid.apple.com › Segurança). Servidor: https://caldav.icloud.com", i: "preferences-web-browser-cookies" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            width: (conteudo.largura - 14) / 2; height: 150; radius: 20; color: Tema.rgba(1, 1, 1, 0.05); border.color: Tema.rgba(1, 1, 1, 0.08)
                            Column {
                                x: 18; y: 16; width: parent.width - 36; spacing: 6
                                Text { text: modelData.t; color: janela.texto; font.pixelSize: 17; font.weight: Font.DemiBold }
                                Text { text: modelData.d; color: janela.suave; font.pixelSize: 12; width: parent.width; wrapMode: Text.WordWrap }
                            }
                            Rectangle {
                                anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 14
                                width: 110; height: 34; radius: 17; color: janela.ambar
                                Text { anchors.centerIn: parent; text: "Ligar"; color: Tema.c("#1a0f14"); font.weight: Font.Bold }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: central.conta(modelData.id) }
                            }
                        }
                    }
                }
                Rectangle {
                    width: parent.width; height: icalCol.implicitHeight + 32; radius: 20; color: Tema.rgba(1, 1, 1, 0.05); border.color: Tema.rgba(1, 1, 1, 0.08)
                    Column {
                        id: icalCol
                        x: 18; y: 16; width: parent.width - 36; spacing: 10
                        Text { text: central.carinae ? "Adicionar um calendário (Google, iCloud, Outlook, escola, feriados…)" : "Pelo endereço do calendário (Google, iCloud, Outlook, escola, feriados…)"; color: janela.texto; font.pixelSize: 17; font.weight: Font.DemiBold }
                        Text { visible: !central.carinae; width: parent.width; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 12
                               text: "Google Calendar: Configurações › o seu calendário › “Endereço secreto em formato iCal”. iCloud: na app Calendário, compartilhe o calendário como “Calendário público” e copie o link webcal://. Outlook: Configurações › Calendários compartilhados › Publicar › ICS." }
                        Text { visible: central.carinae; width: parent.width; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 13; textFormat: Text.StyledText; lineHeight: 1.25
                               text: "Cada serviço dá um <b>endereço</b> do calendário; cole-o em baixo:<br>"
                                     + "• <b>Google</b>: calendar.google.com › ⚙ Configurações › clique no calendário (à esquerda) › “Integrar agenda” › copie o <b>Endereço secreto no formato iCal</b><br>"
                                     + "• <b>iCloud</b>: icloud.com/calendar › ícone de partilha ao lado do calendário › ligue “Calendário público” › copie o link (webcal://…)<br>"
                                     + "• <b>Outlook / Hotmail</b>: outlook.com › ⚙ › Calendário › Calendários compartilhados › Publicar um calendário › copie o link <b>ICS</b>" }
                        Row {
                            spacing: 10; width: parent.width
                            TextField { id: icalUrl; width: parent.width - icalNome.width - 140; placeholderText: "https://… ou webcal://…"
                                        onAccepted: if (text !== "" && !central.ocupado) { central.adicionarIcal(text, icalNome.text); text = ""; icalNome.text = "" } }
                            TextField { id: icalNome; width: 200; placeholderText: "Nome (ex.: Trabalho)" }
                            Rectangle {
                                width: 110; height: 38; radius: 19; opacity: icalUrl.text !== "" ? 1 : 0.4
                                gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: janela.rosa } GradientStop { position: 1; color: janela.ambar } }
                                Text { anchors.centerIn: parent; text: "Adicionar"; color: Tema.c("#1a0f14"); font.weight: Font.Bold }
                                MouseArea { anchors.fill: parent; enabled: icalUrl.text !== "" && !central.ocupado; cursorShape: Qt.PointingHandCursor
                                            onClicked: { central.adicionarIcal(icalUrl.text, icalNome.text); icalUrl.text = ""; icalNome.text = "" } }
                            }
                        }
                    }
                }
                Text { text: "Calendários ligados"; color: janela.suave; font.pixelSize: 12; font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; visible: central.calendarios.length > 0 }
                Repeater {
                    model: central.calendarios
                    delegate: Rectangle {
                        id: linhaCal
                        required property var modelData
                        width: conteudo.largura; height: 50; radius: 14
                        color: calRato.containsMouse ? Tema.rgba(1, 1, 1, 0.08) : Tema.rgba(1, 1, 1, 0.04)
                        // clicar na linha abre o calendário da barra (na CarinaeOS)
                        MouseArea { id: calRato; anchors.fill: parent; hoverEnabled: true; enabled: central.carinae
                                    cursorShape: Qt.PointingHandCursor; onClicked: central.abrirAgenda() }
                        Rectangle {      // a cor do calendário (o mesmo ícone/ponto que aparece no relógio)
                            id: bolaCal
                            x: 16; anchors.verticalCenter: parent.verticalCenter
                            width: 18; height: 18; radius: 9
                            color: linhaCal.modelData.cor || janela.ambar
                            border.color: Tema.rgba(1, 1, 1, 0.35)
                        }
                        Text { anchors.left: bolaCal.right; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter
                               width: parent.width - 470; elide: Text.ElideRight
                               text: "<b>" + linhaCal.modelData.nome + "</b>   ·   " + linhaCal.modelData.tipo; textFormat: Text.StyledText; color: janela.texto }
                        Row {            // escolher a cor
                            visible: central.carinae && (linhaCal.modelData.id || "").indexOf("barra:") === 0
                            anchors.right: remCal.left; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter
                            spacing: 6
                            Repeater {
                                model: central.coresCalendario
                                delegate: Rectangle {
                                    required property string modelData
                                    width: 18; height: 18; radius: 9; color: modelData
                                    border.width: linhaCal.modelData.cor === modelData ? 2 : 0; border.color: Tema.c("#ffffff")
                                    MouseArea { anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor
                                                onClicked: central.corCalendario(linhaCal.modelData.id, parent.modelData) }
                                }
                            }
                        }
                        Text { id: remCal; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: "Remover"; color: janela.rosa
                               MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: central.removerCalendario(linhaCal.modelData.id) } }
                    }
                }
                Row {
                    visible: central.carinae
                    spacing: 10
                    Pilula { texto: "Abrir o calendário"; principal: true; onCarregado: central.abrirAgenda() }
                    Pilula { visible: central.calendarios.length > 0; texto: "Atualizar agora"; onCarregado: central.sincronizarAgora() }
                }
                Rectangle {
                    visible: !central.carinae
                    width: 200; height: 38; radius: 19; color: Tema.rgba(1, 1, 1, 0.08)
                    Text { anchors.centerIn: parent; text: "Abrir o Calendário"; color: janela.texto }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: central.abrir("merkuro-calendar") }
                }
            }

            // ===== janelas em zonas: sessão CarinaeOS (Gravidade) =====
            Column {
                visible: janela.pagina === "janelas" && central.carinae
                width: conteudo.largura; spacing: 16
                Text { text: "Janelas em zonas"; color: janela.texto; font.pixelSize: 30; font.weight: Font.Bold }
                Text { width: parent.width; wrapMode: Text.WordWrap; color: janela.suave
                       text: central.wayland
                             ? "Clique numa janela e use o atalho. Com o mouse: arraste a janela com a tecla Shift carregada e solte-a numa zona (25% · 50% · 25%, ou as que desenhar). Duplo clique no título maximiza."
                             : "Clique numa janela e use o atalho. Com o mouse: arraste a janela até à borda esquerda ou direita da tela para a encostar na metade, ou até ao topo para maximizar. Duplo clique no título também maximiza." }
                Flow {
                    width: parent.width; spacing: 14
                    Repeater {
                        model: central.wayland ? [
                            { nome: "Metade esquerda", tecla: "Meta + ←", tiles: [[0, 0.5, 1]] },
                            { nome: "Metade direita", tecla: "Meta + →", tiles: [[0.5, 0.5, 1]] },
                            { nome: "Zonas 25 · 50 · 25", tecla: "Shift + arrastar", tiles: [[0, 0.25, 1], [0.25, 0.5, 1], [0.75, 0.25, 1]] },
                            { nome: "Maximizar / repor", tecla: "Meta + M  ou  Meta + PgUp", tiles: [[0, 1, 1]] },
                            { nome: "Ecrã inteiro", tecla: "Meta + F", tiles: [[0, 1, 1]] },
                            { nome: "Minimizar", tecla: "Meta + H  ou  Meta + PgDn", tiles: [] }
                        ] : [
                            { nome: "Metade esquerda", tecla: "Meta + ←", tiles: [[0, 0.5, 1]] },
                            { nome: "Metade direita", tecla: "Meta + →", tiles: [[0.5, 0.5, 1]] },
                            { nome: "Zona 25% à esquerda", tecla: "Meta + Alt + 1", tiles: [[0, 0.25, 1]] },
                            { nome: "Zona do meio (50%)", tecla: "Meta + Alt + 2", tiles: [[0.25, 0.5, 1]] },
                            { nome: "Zona 25% à direita", tecla: "Meta + Alt + 3", tiles: [[0.75, 0.25, 1]] },
                            { nome: "Maximizar", tecla: "Meta + ↑", tiles: [[0, 1, 1]] }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            width: 200; height: 168; radius: 18; color: Tema.rgba(1, 1, 1, 0.05)
                            border.color: Tema.rgba(1, 1, 1, 0.1)
                            Rectangle {
                                id: telaG
                                x: 20; y: 18; width: 160; height: 90; radius: 8
                                color: Tema.rgba(1, 1, 1, 0.04); border.color: Tema.rgba(1, 1, 1, 0.12)
                                Repeater {
                                    model: modelData.tiles
                                    delegate: Rectangle {
                                        required property var modelData
                                        x: modelData[0] * telaG.width + 3; y: 3
                                        width: modelData[1] * telaG.width - 6; height: telaG.height * modelData[2] - 6; radius: 6
                                        color: Tema.rgba(1, 0.7, 0.45, 0.25); border.color: Tema.rgba(1, 0.7, 0.45, 0.6)
                                    }
                                }
                            }
                            Text { x: 20; y: 116; text: modelData.nome; color: janela.texto; font.pixelSize: 13; font.weight: Font.DemiBold }
                            Text { x: 20; y: 136; text: modelData.tecla; color: janela.ambar; font.pixelSize: 12 }
                        }
                    }
                }
                Text { text: "Áreas de trabalho (como os Spaces do Mac)"; color: janela.texto; font.pixelSize: 18; font.weight: Font.DemiBold; topPadding: 12 }
                Text { width: parent.width; wrapMode: Text.WordWrap; color: janela.suave
                       text: central.wayland
                             ? "Meta+↑ / ↓ (ou Meta+Ctrl+← / →) muda de área; com Shift leva a janela ativa consigo. Meta+D mostra a área de trabalho. Os nomes, papéis de parede e apps de cada área mudam-se com o botão direito no indicador de áreas, na barra de cima."
                             : "O CarinaeOS tem 4 áreas de trabalho. Meta+Ctrl+← / → muda de área; Meta+Ctrl+Shift+← / → leva a janela ativa consigo. Meta+D mostra a área de trabalho; Meta+↓ repõe ou minimiza a janela." }
                Text { visible: !central.wayland; width: parent.width; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 12
                       text: "Os atalhos ficam em ~/.config/carinaeos/atalhos.conf (pode mudá-los aí)." }
                Rectangle {
                    visible: central.wayland
                    width: 250; height: 38; radius: 19; color: Tema.rgba(1, 1, 1, 0.08)
                    Text { anchors.centerIn: parent; text: "Desenhar as minhas zonas (Meta+Z)"; color: janela.texto }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: central.abrir("carinaeos-zonas") }
                }
            }

            // ===== janelas em zonas: Plasma (KWin) =====
            Column {
                visible: janela.pagina === "janelas" && !central.carinae
                width: conteudo.largura; spacing: 16
                Text { text: "Janelas em zonas"; color: janela.texto; font.pixelSize: 30; font.weight: Font.Bold }
                Text { width: parent.width; wrapMode: Text.WordWrap; color: janela.suave
                       text: "Escolha um esquema. Depois, arraste uma janela com a tecla Shift pressionada e solte-a numa zona: encaixa sozinha. Meta+← / → encostam a janela na metade da tela; Meta+↑ maximiza (maximizar de verdade)." }
                Flow {
                    width: parent.width; spacing: 14
                    Repeater {
                        model: central.zonas
                        delegate: Rectangle {
                            required property var modelData
                            width: 200; height: 160; radius: 18; color: zm.containsMouse ? Tema.rgba(1, 1, 1, 0.09) : Tema.rgba(1, 1, 1, 0.05)
                            border.color: Tema.rgba(1, 1, 1, 0.1)
                            Item {
                                id: mini
                                x: 20; y: 18; width: 160; height: 96
                                function desenhar(t, x, y, w, h, lista) {
                                    if (!t.tiles) { lista.push({ x: x, y: y, w: w, h: h }); return }
                                    let pos = 0
                                    for (const s of t.tiles) {
                                        if (t.layoutDirection === "horizontal") { desenhar(s, x + pos * w, y, w * s.width, h, lista); pos += s.width }
                                        else { desenhar(s, x, y + pos * h, w, h * s.height, lista); pos += s.height }
                                    }
                                }
                                Repeater {
                                    model: { const l = []; mini.desenhar(JSON.parse(modelData.tiles), 0, 0, 160, 96, l); return l }
                                    delegate: Rectangle {
                                        required property var modelData
                                        x: modelData.x + 2; y: modelData.y + 2; width: modelData.w - 4; height: modelData.h - 4; radius: 6
                                        color: Tema.rgba(1, 0.7, 0.45, 0.25); border.color: Tema.rgba(1, 0.7, 0.45, 0.6)
                                    }
                                }
                            }
                            Text { x: 20; y: 126; text: modelData.nome; color: janela.texto; font.pixelSize: 13; font.weight: Font.DemiBold }
                            MouseArea { id: zm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: central.aplicarZonas(modelData.id) }
                        }
                    }
                }
                Row {
                    spacing: 10
                    Rectangle { width: 230; height: 38; radius: 19; color: Tema.rgba(1, 1, 1, 0.08)
                        Text { anchors.centerIn: parent; text: "Desenhar as minhas zonas (Meta+T)"; color: janela.texto }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: central.editarZonas() } }
                }
                Text { text: "Áreas de trabalho (como os Spaces do Mac)"; color: janela.texto; font.pixelSize: 18; font.weight: Font.DemiBold; topPadding: 12 }
                Text { width: parent.width; wrapMode: Text.WordWrap; color: janela.suave
                       text: "Ctrl+Meta+← / → muda de área; Meta+W mostra todas as janelas e áreas; arraste janelas entre áreas na vista geral." }
                Row {
                    spacing: 8
                    Repeater {
                        model: [1, 2, 3, 4, 6, 8]
                        delegate: Rectangle {
                            required property int modelData
                            width: 52; height: 38; radius: 19; color: Tema.rgba(1, 1, 1, 0.08)
                            Text { anchors.centerIn: parent; text: modelData; color: janela.texto }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: central.areas(modelData) }
                        }
                    }
                    Rectangle { width: 170; height: 38; radius: 19; color: Tema.rgba(1, 1, 1, 0.08)
                        Text { anchors.centerIn: parent; text: "Ver todas (Meta+W)"; color: janela.texto }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: central.verAreas() } }
                }
            }

            // ===== cadeado =====
            Column {
                visible: janela.pagina === "cadeado"
                width: conteudo.largura; spacing: 16
                Text { text: "Cadeado"; color: janela.texto; font.pixelSize: 30; font.weight: Font.Bold }
                Repeater {
                    model: [
                        { t: "Pastas e arquivos", d: "Nos Arquivos, botão direito › “Trancar com senha”. A pasta fica no mesmo lugar, com um cadeado, e só abre com a senha (duplo clique). Por dentro fica cifrada (AES-256): sem a senha ninguém lê nada. Funciona também em pastas de rede.", b: "" },
                        { t: "Aplicativos", d: "Escolha aplicativos que pedem uma senha para abrir (por exemplo, o WhatsApp ou o navegador).", b: "carinaeos-cadeado aplicativos" },
                        { t: "Cofres", d: central.carinae ? "Pastas cifradas que abre e fecha no Cadeado." : "Pastas cifradas que abre e fecha pelo ícone de cadeado na barra de cima (Plasma Vault).", b: "kcmshell6 kcm_plasmavault 2>/dev/null || plasma-vault" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        width: conteudo.largura; height: cdCol.implicitHeight + 32; radius: 20; color: Tema.rgba(1, 1, 1, 0.05); border.color: Tema.rgba(1, 1, 1, 0.08)
                        Column {
                            id: cdCol
                            x: 18; y: 16; width: parent.width - 180; spacing: 6
                            Text { text: modelData.t; color: janela.texto; font.pixelSize: 17; font.weight: Font.DemiBold }
                            Text { text: modelData.d; color: janela.suave; font.pixelSize: 13; width: parent.width; wrapMode: Text.WordWrap }
                        }
                        Rectangle {
                            visible: modelData.b !== ""
                            anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter
                            width: 130; height: 36; radius: 18; color: janela.ambar
                            Text { anchors.centerIn: parent; text: "Abrir"; color: Tema.c("#1a0f14"); font.weight: Font.Bold }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: central.abrir(modelData.b) }
                        }
                    }
                }
            }

            // ===== area de transferencia =====
            Column {
                visible: janela.pagina === "clipboard"
                width: conteudo.largura; spacing: 16
                Text { text: "Histórico do Ctrl+C"; color: janela.texto; font.pixelSize: 30; font.weight: Font.Bold }
                Text { width: parent.width; wrapMode: Text.WordWrap; color: janela.suave
                       text: central.carinae
                             ? "O CarinaeOS guarda os últimos 40 textos que copiou. Clique num para o copiar de novo e cole com Ctrl+V. Também os encontra no Comando (Ctrl+Espaço)."
                             : "O CarinaeOS guarda o que copia (textos e imagens). Pressione Meta+V em qualquer lado para ver a lista e escolher o que colar. Também está no ícone da prancheta na barra de cima, onde pode fixar itens ou limpar o histórico." }
                Row {
                    visible: central.carinae
                    spacing: 10
                    Pilula { texto: "Atualizar"; onCarregado: central.lerHistorico() }
                    Pilula { visible: central.historicoClip.length > 0; texto: "Apagar o histórico"; onCarregado: central.limparHistorico() }
                    Pilula { visible: !central.atalhoHistorico; principal: true; texto: "Ligar o atalho Meta+V"; onCarregado: central.ativarAtalhoHistorico() }
                }
                Text { visible: central.carinae && central.historicoClip.length === 0; text: "Ainda não há nada: copie um texto com Ctrl+C."; color: janela.suave }
                Repeater {
                    model: central.carinae ? central.historicoClip : []
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        width: conteudo.largura; height: 48; radius: 14
                        color: hm.containsMouse ? Tema.rgba(1, 1, 1, 0.09) : Tema.rgba(1, 1, 1, 0.04)
                        Text { x: 16; width: parent.width - 120; anchors.verticalCenter: parent.verticalCenter
                               text: modelData.replace(/\s+/g, " ").trim(); color: janela.texto; font.pixelSize: 13; elide: Text.ElideRight }
                        Text { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                               text: "Copiar"; color: janela.ambar; font.pixelSize: 13; visible: hm.containsMouse }
                        MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true; enabled: !central.ocupado
                                    cursorShape: Qt.PointingHandCursor; onClicked: central.copiarHistorico(index) }
                    }
                }
                Rectangle {
                    visible: !central.carinae
                    width: 240; height: 40; radius: 20
                    gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: janela.rosa } GradientStop { position: 1; color: janela.ambar } }
                    Text { anchors.centerIn: parent; text: "Mostrar o histórico agora"; color: Tema.c("#1a0f14"); font.weight: Font.Bold }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: central.historico() }
                }
            }

            // ===== drivers =====
            Column {
                visible: janela.pagina === "drivers"
                width: conteudo.largura; spacing: 14
                Text { text: "Drivers e hardware"; color: janela.texto; font.pixelSize: 30; font.weight: Font.Bold }
                Text { width: parent.width; wrapMode: Text.WordWrap; color: janela.suave
                       text: "O que encontrei neste computador e o que falta para funcionar a 100%." }
                Repeater {
                    model: central.hardware
                    delegate: Rectangle {
                        required property var modelData
                        width: conteudo.largura; height: hwCol.implicitHeight + 30; radius: 18; color: Tema.rgba(1, 1, 1, 0.05); border.color: Tema.rgba(1, 1, 1, 0.08)
                        Image { x: 16; y: 16; source: "image://icone/" + modelData.icone; width: 40; height: 40; sourceSize: Qt.size(80, 80) }
                        Column {
                            id: hwCol
                            x: 72; y: 15; width: parent.width - 260; spacing: 4
                            Text { text: modelData.nome; color: janela.texto; font.pixelSize: 16; font.weight: Font.DemiBold }
                            Text { text: modelData.detalhe; color: janela.suave; font.pixelSize: 12; width: parent.width; wrapMode: Text.WordWrap }
                            Text { visible: modelData.nota !== ""; text: modelData.nota; color: janela.ambar; font.pixelSize: 12; width: parent.width; wrapMode: Text.WordWrap }
                        }
                        Rectangle {
                            anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                            width: 150; height: 36; radius: 18
                            color: modelData.falta.length ? janela.ambar : Tema.rgba(0.56, 0.89, 0.66, 0.15)
                            Text { anchors.centerIn: parent; text: modelData.falta.length ? "Instalar" : "✓ Pronto"; color: modelData.falta.length ? Tema.c("#1a0f14") : Tema.c("#8fe3a8"); font.weight: Font.Bold }
                            MouseArea { anchors.fill: parent; enabled: modelData.falta.length > 0 && !central.ocupado; cursorShape: Qt.PointingHandCursor
                                        onClicked: central.instalarDriver(modelData.id) }
                        }
                    }
                }
            }

            // ===== tela de entrada =====
            Column {
                visible: janela.pagina === "entrada"
                width: conteudo.largura; spacing: 18
                Text { text: "Tela de entrada"; color: janela.texto; font.pixelSize: 30; font.weight: Font.Bold }
                Row {
                    spacing: 22
                    Rectangle {
                        width: 132; height: 132; radius: 66; color: Tema.rgba(1, 1, 1, 0.08); clip: true
                        border.color: Tema.rgba(1, 0.72, 0.45, 0.6); border.width: 2
                        Image { anchors.fill: parent; anchors.margins: 2; source: central.fotoUsuario; fillMode: Image.PreserveAspectCrop; visible: source != ""; cache: false }
                        Text { anchors.centerIn: parent; text: "🙂"; font.pixelSize: 54; visible: central.fotoUsuario === "" }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter; spacing: 8
                        Text { text: "A sua foto"; color: janela.texto; font.pixelSize: 18; font.weight: Font.DemiBold }
                        Text { text: "Aparece na tela de entrada, na tela de bloqueio e no menu."; color: janela.suave }
                        Rectangle {
                            width: 170; height: 38; radius: 19; color: janela.ambar
                            Text { anchors.centerIn: parent; text: "Escolher foto…"; color: Tema.c("#1a0f14"); font.weight: Font.Bold }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: central.escolherImagem("foto") }
                        }
                    }
                }
                Rectangle { width: parent.width; height: 1; color: Tema.rgba(1, 1, 1, 0.08) }
                Text { text: "Imagem de fundo do login"; color: janela.texto; font.pixelSize: 18; font.weight: Font.DemiBold }
                Text { width: parent.width; wrapMode: Text.WordWrap; color: janela.suave
                       text: "Qualquer foto sua (fica desfocada atrás do relógio e da sua foto). Pede a senha de administrador." }
                Row {
                    spacing: 10
                    Rectangle {
                        width: 190; height: 38; radius: 19; color: janela.ambar
                        Text { anchors.centerIn: parent; text: "Escolher imagem…"; color: Tema.c("#1a0f14"); font.weight: Font.Bold }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: central.escolherImagem("fundo") }
                    }
                }
                // os papéis de parede do sistema: um clique e passa a ser o fundo do login
                Text { visible: central.papeisSistema.length > 0; text: "Os papéis de parede do sistema"; color: janela.suave; font.pixelSize: 12; topPadding: 4 }
                Flow {
                    width: parent.width; spacing: 12
                    Repeater {
                        model: central.papeisSistema
                        delegate: Rectangle {
                            required property string modelData
                            width: 200; height: 113; radius: 12; clip: true
                            color: Tema.rgba(1, 1, 1, 0.06)
                            border.width: mPapel.containsMouse ? 2 : 0; border.color: janela.ambar
                            Image { anchors.fill: parent; anchors.margins: 2; source: "file://" + modelData; fillMode: Image.PreserveAspectCrop
                                    sourceSize: Qt.size(400, 226); asynchronous: true }
                            MouseArea { id: mPapel; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        enabled: !central.ocupado; onClicked: central.definirFundoEntrada("file://" + modelData) }
                        }
                    }
                }
            }

            // ===== vindo do Windows =====
            Column {
                visible: janela.pagina === "windows"
                width: conteudo.largura; spacing: 16
                Text { text: "Vindo do Windows"; color: janela.texto; font.pixelSize: 30; font.weight: Font.Bold }
                Text {
                    width: parent.width; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 13
                    text: "Três coisas para se sentir em casa: trazer os seus arquivos, achar os programas equivalentes e os atalhos que mudam."
                }
                // 1. arquivos
                Rectangle {
                    width: parent.width; height: colW1.implicitHeight + 32; radius: 20; color: Tema.rgba(1, 1, 1, 0.05); border.color: Tema.rgba(1, 1, 1, 0.08)
                    Column {
                        id: colW1
                        x: 18; y: 16; width: parent.width - 36; spacing: 10
                        Text { text: "1. Trazer os seus arquivos"; color: janela.texto; font.pixelSize: 17; font.weight: Font.DemiBold }
                        Text { width: parent.width; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 13
                               text: "Do disco do Windows (se ele está neste computador) ou de um disco externo com a cópia. Copia a Área de Trabalho, Documentos, Imagens, Músicas, Vídeos e Downloads para as pastas daqui. O Windows só é lido: nada lá é apagado nem mudado, e o que já existe aqui fica como está." }
                        Pilula {
                            visible: !((central.windows || {}).contas || []).length
                            texto: (central.windows || {}).procurado ? "Procurar de novo" : "Procurar o Windows nos discos"
                            principal: true
                            onCarregado: central.procurarWindows()
                        }
                        Repeater {
                            model: (central.windows || {}).contas || []
                            delegate: Rectangle {
                                id: contaW
                                required property var modelData
                                width: colW1.width; height: 58; radius: 14
                                color: Tema.rgba(1, 1, 1, 0.05)
                                Image { x: 12; anchors.verticalCenter: parent.verticalCenter; width: 30; height: 30; source: "image://icone/user-identity"; sourceSize: Qt.size(60, 60) }
                                Column {
                                    x: 54; anchors.verticalCenter: parent.verticalCenter
                                    Text { text: contaW.modelData.nome; color: janela.texto; font.pixelSize: 15; font.weight: Font.DemiBold }
                                    Text { text: contaW.modelData.disco; color: janela.suave; font.pixelSize: 12 }
                                }
                                Pilula {
                                    anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                                    texto: "Trazer para aqui"; principal: true
                                    onCarregado: central.trazerWindows(contaW.modelData.caminho)
                                }
                            }
                        }
                    }
                }
                // 2. programas
                Rectangle {
                    width: parent.width; height: colW2.implicitHeight + 32; radius: 20; color: Tema.rgba(1, 1, 1, 0.05); border.color: Tema.rgba(1, 1, 1, 0.08)
                    Column {
                        id: colW2
                        x: 18; y: 16; width: parent.width - 36; spacing: 6
                        Text { text: "2. Os programas que você usava"; color: janela.texto; font.pixelSize: 17; font.weight: Font.DemiBold; bottomPadding: 6 }
                        Repeater {
                            model: (central.windows || {}).programas || []
                            delegate: Item {
                                id: progW
                                required property var modelData
                                width: colW2.width; height: 46
                                Text { width: parent.width * 0.3; anchors.verticalCenter: parent.verticalCenter; text: progW.modelData.windows; color: janela.suave; font.pixelSize: 13; elide: Text.ElideRight }
                                Text { x: parent.width * 0.3; anchors.verticalCenter: parent.verticalCenter; text: "→"; color: janela.ambar }
                                Column {
                                    x: parent.width * 0.3 + 22; anchors.verticalCenter: parent.verticalCenter; width: parent.width * 0.7 - 170
                                    Text { text: progW.modelData.nome; color: janela.texto; font.pixelSize: 14; font.weight: Font.DemiBold }
                                    Text { width: parent.width; text: progW.modelData.desc; color: janela.suave; font.pixelSize: 11; elide: Text.ElideRight }
                                }
                                Text {
                                    visible: progW.modelData.instalado
                                    anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
                                    text: "Instalado ✓"; color: janela.ambar; font.pixelSize: 13
                                }
                                Pilula {
                                    visible: !progW.modelData.instalado && progW.modelData.flatpak !== ""
                                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                    texto: "Instalar"
                                    onCarregado: central.instalarPrograma(progW.modelData.flatpak)
                                }
                            }
                        }
                        Text { width: parent.width; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 12; topPadding: 6
                               text: "Outros programas: procure na Órbita. Um .exe que não tenha versão para Linux: dois cliques nele e o CarinaeOS oferece o Bottles." }
                    }
                }
                // 3. atalhos
                Rectangle {
                    width: parent.width; height: colW3.implicitHeight + 32; radius: 20; color: Tema.rgba(1, 1, 1, 0.05); border.color: Tema.rgba(1, 1, 1, 0.08)
                    Column {
                        id: colW3
                        x: 18; y: 16; width: parent.width - 36; spacing: 8
                        Text { text: "3. Os atalhos que mudam"; color: janela.texto; font.pixelSize: 17; font.weight: Font.DemiBold; bottomPadding: 4 }
                        Repeater {
                            model: central.carinae ? [
                                ["Tecla Windows", "Abre o Launchpad (todos os aplicativos, como o menu Iniciar)"],
                                ["Ctrl + Espaço", "Comando: aplicativos, arquivos, contas e configurações"],
                                ["Alt + Tab", "Trocar de janela, como no Windows"],
                                ["Windows + ← / →", "Encostar a janela na metade da tela (como o Snap)"],
                                ["Windows + Alt + 1/2/3", "Zonas 25% · 50% · 25%"],
                                ["Windows + D", "Mostrar a área de trabalho"],
                                ["Windows + E", "Abrir os Arquivos"],
                                ["Print", "Captura de uma parte da tela (Shift + Print: a tela toda)"],
                                ["Windows + V", central.atalhoHistorico ? "Histórico do Ctrl+C" : "Histórico do Ctrl+C (ligue-o na Central › Histórico do Ctrl+C)"],
                                ["Windows + L", "Bloquear a tela"],
                                ["Windows + Ctrl + Esc", "Fechar à força uma janela que travou (clique nela)"]
                            ] : [
                                ["Tecla Windows", "Abre o Launchpad (todos os aplicativos, como o menu Iniciar)"],
                                ["Ctrl + Espaço", "Pesquisa: aplicativos, arquivos, contas e configurações"],
                                ["Alt + Tab", "Trocar de janela, como no Windows"],
                                ["Windows + W", "Ver todas as janelas e áreas de trabalho"],
                                ["Windows + T", "Encaixar as janelas em zonas (como o Snap Layouts)"],
                                ["Print", "Captura de tela"],
                                ["Windows + V", "Histórico do Ctrl+C"],
                                ["Windows + L", "Bloquear a tela"],
                                ["Ctrl + Alt + Esc", "Fechar à força uma janela que travou (clique nela)"]
                            ]
                            delegate: Row {
                                required property var modelData
                                spacing: 14
                                Rectangle {
                                    width: 180; height: 28; radius: 8; color: Tema.rgba(1, 1, 1, 0.08); border.color: Tema.rgba(1, 1, 1, 0.14)
                                    Text { anchors.centerIn: parent; text: modelData[0]; color: janela.texto; font.pixelSize: 12; font.weight: Font.DemiBold }
                                }
                                Text { anchors.verticalCenter: parent.verticalCenter; text: modelData[1]; color: janela.suave; font.pixelSize: 13 }
                            }
                        }
                    }
                }
            }

            // ===== celular (KDE Connect) =====
            Column {
                visible: janela.pagina === "celular"
                width: conteudo.largura; spacing: 16
                readonly property var c: central.celular || {}
                Row {
                    spacing: 12
                    Text { text: "Celular"; color: janela.texto; font.pixelSize: 30; font.weight: Font.Bold }
                    Pilula { anchors.verticalCenter: parent.verticalCenter; texto: "Atualizar"; onCarregado: central.lerCelular() }
                }
                Text {
                    width: parent.width; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 13
                    text: "Com o app KDE Connect no celular (App Store ou Google Play), na mesma rede Wi-Fi, envie arquivos e texto, faça o celular tocar para encontrá-lo e, no Android, veja os arquivos dele."
                }
                // aparelhos
                Repeater {
                    model: (central.celular || {}).aparelhos || []
                    delegate: Rectangle {
                        id: cartaoCel
                        required property var modelData
                        width: parent ? parent.width : 0
                        height: colCel.implicitHeight + 32; radius: 20
                        color: Tema.rgba(1, 1, 1, 0.05); border.color: modelData.ligado ? Tema.rgba(1, 0.7, 0.43, 0.35) : Tema.rgba(1, 1, 1, 0.08)
                        Column {
                            id: colCel
                            x: 18; y: 16; width: parent.width - 36; spacing: 12
                            Row {
                                spacing: 12
                                Image { width: 34; height: 34; source: "image://icone/" + (cartaoCel.modelData.tipo === "tablet" ? "tablet" : "smartphone"); sourceSize: Qt.size(68, 68); opacity: cartaoCel.modelData.ligado ? 1 : 0.5 }
                                Column {
                                    Text { text: cartaoCel.modelData.nome; color: janela.texto; font.pixelSize: 17; font.weight: Font.DemiBold }
                                    Text {
                                        color: cartaoCel.modelData.ligado ? janela.ambar : janela.suave; font.pixelSize: 13
                                        text: !cartaoCel.modelData.pareado ? "Não pareado"
                                            : !cartaoCel.modelData.ligado ? "Fora de alcance (abra o KDE Connect no celular, na mesma rede)"
                                            : "Ligado" + (cartaoCel.modelData.bateria >= 0 ? " · bateria " + cartaoCel.modelData.bateria + "%" : "")
                                    }
                                }
                            }
                            Flow {
                                width: parent.width; spacing: 8
                                visible: cartaoCel.modelData.ligado
                                Pilula { texto: "Enviar arquivo…"; principal: true; onCarregado: central.celularAcao(cartaoCel.modelData.id, "arquivo") }
                                Pilula { texto: "Enviar texto copiado"; onCarregado: central.celularAcao(cartaoCel.modelData.id, "texto") }
                                Pilula { texto: "Tocar (encontrar)"; onCarregado: central.celularAcao(cartaoCel.modelData.id, "tocar") }
                                Pilula { visible: cartaoCel.modelData.arquivos; texto: "Ver arquivos do celular"; onCarregado: central.celularAcao(cartaoCel.modelData.id, "ver") }
                            }
                            Pilula { visible: !cartaoCel.modelData.pareado; texto: "Parear…"; principal: true; onCarregado: central.celularAcao(cartaoCel.modelData.id, "parear") }
                        }
                    }
                }
                Rectangle {
                    visible: (((central.celular || {}).aparelhos) || []).length === 0
                    width: parent.width; height: colVazio.implicitHeight + 32; radius: 20; color: Tema.rgba(1, 1, 1, 0.05); border.color: Tema.rgba(1, 1, 1, 0.08)
                    Column {
                        id: colVazio
                        x: 18; y: 16; width: parent.width - 36; spacing: 10
                        Text { text: "Nenhum celular encontrado"; color: janela.texto; font.pixelSize: 17; font.weight: Font.DemiBold }
                        Text { width: parent.width; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 13
                               text: "1. Instale o KDE Connect no celular (App Store ou Google Play).\n2. Ligue o celular à mesma rede Wi-Fi deste computador e abra o app.\n3. Toque no nome deste computador e em Parear; aceite aqui o pedido que aparece." }
                        Pilula { texto: "Abrir o KDE Connect"; onCarregado: central.abrir("kdeconnect-app") }
                    }
                }
                // arquivos pelo app Arquivos do iPhone (Samba)
                Rectangle {
                    width: parent.width; height: colArq.implicitHeight + 32; radius: 20; color: Tema.rgba(1, 1, 1, 0.05); border.color: Tema.rgba(1, 1, 1, 0.08)
                    Column {
                        id: colArq
                        x: 18; y: 16; width: parent.width - 36; spacing: 10
                        Text { text: "Arquivos entre o iPhone e este computador"; color: janela.texto; font.pixelSize: 17; font.weight: Font.DemiBold }
                        Text { width: parent.width; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 13
                               text: (central.celular || {}).samba
                                     ? "No iPhone, abra o app Arquivos › ··· (em cima) › Conectar ao servidor e escreva o endereço abaixo. Entre com o seu usuário (" + central.usuario + ") e a senha da rede. Vê e copia as pastas que compartilhou, nos dois sentidos, sem o KDE Connect aberto."
                                     : "O app Arquivos do iPhone abre as pastas compartilhadas deste computador (também serve no Android, com um gerenciador de arquivos que abra SMB). Ligue primeiro o compartilhamento de pastas." }
                        Text {
                            visible: !!(central.celular || {}).samba && !!(central.celular || {}).ip
                            text: "smb://" + ((central.celular || {}).ip || "")
                            color: janela.ambar; font.pixelSize: 26; font.weight: Font.Bold; font.family: "monospace"
                        }
                        Pilula {
                            texto: (central.celular || {}).samba ? "Escolher as pastas…" : "Ligar o compartilhamento de pastas"
                            principal: !(central.celular || {}).samba
                            onCarregado: central.abrir("carinaeos-configuracoes partilha")
                        }
                    }
                }
                // limites do iPhone, ditos com franqueza
                Rectangle {
                    width: parent.width; height: colLim.implicitHeight + 32; radius: 20; color: Tema.rgba(1, 1, 1, 0.03); border.color: Tema.rgba(1, 1, 1, 0.06)
                    Column {
                        id: colLim
                        x: 18; y: 16; width: parent.width - 36; spacing: 8
                        Text { text: "O que o iPhone não deixa fazer"; color: janela.texto; font.pixelSize: 15; font.weight: Font.DemiBold }
                        Text { width: parent.width; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 13
                               text: "A Apple não deixa nenhum app (o KDE Connect incluído) mostrar no computador as notificações, SMS e chamadas do iPhone, sincronizar a área de transferência sozinho, abrir os arquivos do iPhone a partir daqui, nem funcionar com o app fechado. Não é uma falha do CarinaeOS: no Android, tudo isto funciona.\nPara contornar: arquivos pelo app Arquivos (acima), texto copiado pelo botão do aparelho, e a música do computador pelo Home Assistant ou por um app de MPD." }
                    }
                }
            }

            // ===== jogos =====
            Column {
                visible: janela.pagina === "jogos"
                width: conteudo.largura; spacing: 16
                Text { text: "Jogos"; color: janela.texto; font.pixelSize: 30; font.weight: Font.Bold }
                Rectangle {
                    width: parent.width; height: jCol1.implicitHeight + 32; radius: 20; color: Tema.rgba(1, 1, 1, 0.05); border.color: Tema.rgba(1, 1, 1, 0.08)
                    Column {
                        id: jCol1
                        x: 18; y: 16; width: parent.width - 36; spacing: 10
                        Text { text: (central.jogos || {}).steam ? "Pronto para jogar" : "Preparar este computador para jogos"; color: janela.texto; font.pixelSize: 17; font.weight: Font.DemiBold }
                        Text { width: parent.width; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 13
                               text: (central.jogos || {}).steam
                                     ? "O Steam está instalado, com o Proton para os jogos do Windows. No Steam, em Configurações › Compatibilidade, ative o Steam Play para todos os títulos."
                                     : "O CarinaeOS não traz nada de jogos: só instala se pedir. Um clique instala o Steam (com o Proton para os jogos do Windows), o GameMode e o MangoHud. O Steam fica isolado (Flatpak) e sai por inteiro se o remover." }
                        Row {
                            visible: !(central.jogos || {}).steam
                            spacing: 18
                            CheckBox { id: jHeroic; text: "Heroic (Epic e GOG)"; palette.windowText: janela.texto }
                            CheckBox { id: jProton; text: "ProtonUp-Qt (Proton GE)"; palette.windowText: janela.texto }
                        }
                        Row {
                            spacing: 10
                            Rectangle {
                                width: 230; height: 40; radius: 20; color: janela.ambar
                                opacity: central.ocupado ? 0.5 : 1
                                Text { anchors.centerIn: parent; color: Tema.c("#1a0f14"); font.weight: Font.Bold
                                       text: (central.jogos || {}).steam ? "Abrir o Steam" : "Preparar para jogos" }
                                MouseArea { anchors.fill: parent; enabled: !central.ocupado; cursorShape: Qt.PointingHandCursor
                                            onClicked: (central.jogos || {}).steam ? central.abrir("flatpak run com.valvesoftware.Steam")
                                                                                  : central.prepararJogos(jHeroic.checked, jProton.checked) }
                            }
                            Rectangle {
                                visible: !!(central.jogos || {}).steam
                                width: 190; height: 40; radius: 20; color: Tema.rgba(1, 1, 1, 0.08)
                                Text { anchors.centerIn: parent; text: "Remover tudo"; color: janela.texto }
                                MouseArea { anchors.fill: parent; enabled: !central.ocupado; cursorShape: Qt.PointingHandCursor; onClicked: central.removerJogos() }
                            }
                        }
                    }
                }
                Rectangle {
                    visible: !!(central.jogos || {}).steam
                    width: parent.width; height: jCol2.implicitHeight + 32; radius: 20; color: Tema.rgba(1, 1, 1, 0.05); border.color: Tema.rgba(1, 1, 1, 0.08)
                    Column {
                        id: jCol2
                        x: 18; y: 16; width: parent.width - 36; spacing: 14
                        Repeater {
                            model: [
                                { chave: "mangohud", titulo: "Mostrar FPS e temperaturas nos jogos", sub: "MangoHud (Shift direito + F12 esconde e mostra)", ver: true },
                                { chave: "desempenho", titulo: "Processador no máximo com o Steam aberto", sub: "GameMode: mais desempenho, mais consumo (desligue num notebook na bateria)", ver: true },
                                { chave: "wined3d", titulo: "Modo para placas antigas", sub: "A sua placa não tem Vulkan 1.3: os jogos do Windows usam OpenGL (WineD3D)", ver: !!(central.jogos || {}).kepler }
                            ]
                            delegate: Item {
                                required property var modelData
                                visible: modelData.ver
                                width: jCol2.width; height: visible ? 44 : 0
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter; width: parent.width - 80
                                    Text { text: modelData.titulo; color: janela.texto; font.pixelSize: 15 }
                                    Text { text: modelData.sub; color: janela.suave; font.pixelSize: 12; width: parent.width; elide: Text.ElideRight }
                                }
                                Switch {
                                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                    enabled: !central.ocupado
                                    checked: !!(central.jogos || {})[modelData.chave]
                                    onToggled: { central.definirJogos(modelData.chave, checked); checked = Qt.binding(() => !!(central.jogos || {})[modelData.chave]) }
                                }
                            }
                        }
                    }
                }
            }

            // ===== firewall =====
            Column {
                visible: janela.pagina === "firewall"
                width: conteudo.largura; spacing: 16
                Text { text: "Firewall"; color: janela.texto; font.pixelSize: 30; font.weight: Font.Bold }
                Rectangle {
                    width: parent.width; height: fCol1.implicitHeight + 32; radius: 20; color: Tema.rgba(1, 1, 1, 0.05); border.color: Tema.rgba(1, 1, 1, 0.08)
                    Column {
                        id: fCol1
                        x: 18; y: 16; width: parent.width - 160; spacing: 6
                        Text { text: central.firewall === 1 ? "Firewall ligado" : "Firewall desligado"; color: central.firewall === 1 ? janela.texto : janela.rosa; font.pixelSize: 17; font.weight: Font.DemiBold }
                        Text { width: parent.width; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 13
                               text: central.firewall < 0 ? "O firewall (ufw) não está instalado."
                                   : central.firewall === 1 ? "Ninguém de fora consegue se conectar a este computador. Navegar, jogos, atualizações e tudo o que sai daqui funciona normalmente. Quando liga o compartilhamento de pastas, o SSH ou a música na rede, o CarinaeOS abre só o necessário, e só para a rede de casa (nunca para a internet)."
                                   : "Recomendamos deixá-lo ligado: sem firewall, qualquer serviço que fique à escuta pode ser alcançado por outros na mesma rede (num café, hotel ou aeroporto, por exemplo)." }
                    }
                    Switch {
                        anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter
                        enabled: !central.ocupado && central.firewall >= 0
                        checked: central.firewall === 1
                        onToggled: { central.definirFirewall(checked); checked = Qt.binding(() => central.firewall === 1) }
                    }
                }
                Rectangle {
                    visible: central.firewall === 1
                    width: parent.width; height: fCol2.implicitHeight + 32; radius: 20; color: Tema.rgba(1, 1, 1, 0.05); border.color: Tema.rgba(1, 1, 1, 0.08)
                    Column {
                        id: fCol2
                        x: 18; y: 16; width: parent.width - 36; spacing: 8
                        Text { text: "Abertos só para a rede de casa"; color: janela.texto; font.pixelSize: 17; font.weight: Font.DemiBold }
                        Repeater {
                            model: central.firewallAbertos
                            delegate: Text { required property string modelData; text: "•  " + modelData; color: janela.suave; font.pixelSize: 14 }
                        }
                        Text { visible: central.firewallAbertos.length === 0; text: "Nada: tudo fechado."; color: janela.suave; font.pixelSize: 14 }
                        Rectangle {
                            visible: !central.carinae || central.temGufw
                            width: 230; height: 38; radius: 19; color: Tema.rgba(1, 1, 1, 0.08)
                            Text { anchors.centerIn: parent; text: "Regras avançadas…"; color: janela.texto }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: central.abrir("systemsettings kcm_firewall") }
                        }
                    }
                }
            }

            // ===== acesso remoto (SSH) =====
            Column {
                visible: janela.pagina === "ssh"
                width: conteudo.largura; spacing: 16
                Text { text: "Acesso remoto (SSH)"; color: janela.texto; font.pixelSize: 30; font.weight: Font.Bold }
                Rectangle {
                    width: parent.width; height: sCol1.implicitHeight + 32; radius: 20; color: Tema.rgba(1, 1, 1, 0.05); border.color: Tema.rgba(1, 1, 1, 0.08)
                    Column {
                        id: sCol1
                        x: 18; y: 16; width: parent.width - 160; spacing: 6
                        Text { text: "Permitir entrar neste computador por SSH"; color: janela.texto; font.pixelSize: 17; font.weight: Font.DemiBold }
                        Text { width: parent.width; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 13
                               text: central.ssh < 0 ? "O servidor SSH ainda não está instalado: ao ligar, é instalado (precisa de internet) e fica funcionando já e em cada inicialização."
                                                     : "Outro computador da rede pode abrir um terminal aqui, ou copiar arquivos (SFTP), com o seu usuário e a sua senha. Desligue quando não precisar." }
                    }
                    Switch {
                        anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter
                        enabled: !central.ocupado
                        checked: central.ssh === 1
                        onToggled: { central.definirSSH(checked); checked = Qt.binding(() => central.ssh === 1) }
                    }
                }
                Rectangle {
                    visible: central.ssh === 1
                    width: parent.width; height: sCol2.implicitHeight + 32; radius: 20; color: Tema.rgba(1, 1, 1, 0.05); border.color: Tema.rgba(1, 1, 1, 0.08)
                    Column {
                        id: sCol2
                        x: 18; y: 16; width: parent.width - 36; spacing: 8
                        Text { text: "Para entrar a partir de outro computador"; color: janela.texto; font.pixelSize: 17; font.weight: Font.DemiBold }
                        Repeater {
                            model: central.sshEnderecos
                            delegate: TextEdit {
                                required property string modelData
                                readOnly: true; selectByMouse: true
                                text: "ssh " + central.usuario + "@" + modelData
                                color: Tema.c("#ffd6a8"); font.family: "monospace"; font.pixelSize: 16
                            }
                        }
                        Text { width: parent.width; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 13
                               text: "No Windows, macOS ou Linux, escreva isto num terminal e depois a sua senha. Para copiar arquivos: no gestor de arquivos, “sftp://" + central.usuario + "@" + (central.sshEnderecos[0] || "IP") + "”. Nunca escreva a sua senha em conversas ou sites — só no pedido de senha do próprio SSH." }
                    }
                }
            }

            // ===== privacidade =====
            Column {
                visible: janela.pagina === "privacidade"
                width: conteudo.largura; spacing: 16
                Text { text: "Privacidade"; color: janela.texto; font.pixelSize: 30; font.weight: Font.Bold }
                Rectangle {
                    width: parent.width; height: pCol1.implicitHeight + 32; radius: 20; color: Tema.rgba(1, 1, 1, 0.05); border.color: Tema.rgba(1, 1, 1, 0.08)
                    Column {
                        id: pCol1
                        x: 18; y: 16; width: parent.width - 160; spacing: 6
                        Text { text: "Sessão sem rastro"; color: janela.texto; font.pixelSize: 17; font.weight: Font.DemiBold }
                        Text { width: parent.width; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 13
                               text: "Na tela de entrada aparece “Convidado (sem rastro)”, sem senha. Tudo o que se fizer nessa sessão (arquivos, histórico, senhas guardadas, downloads) vive só na memória e desaparece ao sair. Ideal para emprestar o computador ou para usar num lugar público." }
                    }
                    Switch {
                        anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter
                        enabled: !central.ocupado
                        checked: central.convidado === 1
                        onToggled: { central.definirConvidado(checked); checked = Qt.binding(() => central.convidado === 1) }
                    }
                }
                Rectangle {
                    width: parent.width; height: pCol2.implicitHeight + 32; radius: 20; color: Tema.rgba(1, 1, 1, 0.05); border.color: Tema.rgba(1, 1, 1, 0.08)
                    Column {
                        id: pCol2
                        x: 18; y: 16; width: parent.width - 160; spacing: 6
                        Text { text: "Modo escuro em todo o lado"; color: janela.texto; font.pixelSize: 17; font.weight: Font.DemiBold }
                        Text { width: parent.width; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 13
                               text: "Força o escuro nos aplicativos teimosos: Chrome, Chromium, Brave, Edge e apps Electron (também as páginas da internet), Firefox, aplicativos GTK/GNOME e Flatpak." }
                    }
                    Switch {
                        anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter
                        enabled: !central.ocupado
                        checked: central.escuroForcado
                        onToggled: { central.definirEscuro(checked); checked = Qt.binding(() => central.escuroForcado) }
                    }
                }
            }
        }
    }
}
