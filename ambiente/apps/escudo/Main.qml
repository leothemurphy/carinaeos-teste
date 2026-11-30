// CarinaeOS — Escudo: bloqueador de anúncios por DNS (no jeito do Pi-hole), com as mesmas listas.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "file:///usr/local/share/carinaeos/comum/tema"

ApplicationWindow {
    id: janela
    width: 1040; height: 700
    minimumWidth: 820; minimumHeight: 540
    visible: true
    title: "Escudo"
    color: Tema.c("#1e1d24")
    font.family: "Inter"; font.pixelSize: 13
    palette.window: Tema.c("#2b2a32"); palette.windowText: Tema.c("#f2f0f6"); palette.base: Tema.c("#24232a"); palette.alternateBase: Tema.c("#2b2a32")
    palette.text: Tema.c("#f2f0f6"); palette.button: Tema.c("#3a3942"); palette.buttonText: Tema.c("#f2f0f6"); palette.brightText: Tema.c("#ffffff")
    palette.highlight: Tema.c("#7aa7ff"); palette.highlightedText: Tema.c("#10131c"); palette.light: Tema.c("#4a4952"); palette.midlight: Tema.c("#3f3e47")
    palette.mid: Tema.c("#55535f"); palette.dark: Tema.c("#1c1b21"); palette.shadow: Tema.c("#000000"); palette.toolTipBase: Tema.c("#2f2e37"); palette.toolTipText: Tema.c("#f2f0f6")
    palette.placeholderText: Tema.c("#8a8597")

    readonly property color fundoLado: Tema.c("#25232c")
    readonly property color cartao: Tema.c("#2d2b35")
    readonly property color linha: Tema.rgba(1, 1, 1, 0.07)
    readonly property color texto: Tema.c("#f2f0f6")
    readonly property color suave: Tema.c("#a8a3b6")
    readonly property color realce: Tema.c("#7aa7ff")
    readonly property color verde: Tema.c("#5fd08a")
    readonly property color vermelho: Tema.c("#ff6b81")
    readonly property color ouro: Tema.c("#f2c14e")
    readonly property var e: escudo.estado || ({})
    readonly property bool temServico: e.servico === true
    readonly property bool emPausa: (e.pausaAte || 0) > 0
    property string pagina: "painel"
    property string filtroTxt: ""
    property string soTxt: ""

    function num(n) { return Number(n || 0).toLocaleString(Qt.locale("pt_PT"), "f", 0); }
    function pct(a, b) { return b > 0 ? (100 * a / b).toFixed(1).replace(".", ",") + " %" : "0 %"; }
    function hora(t) { const d = new Date(t * 1000); return Qt.formatTime(d, "HH:mm:ss"); }
    function dataCurta(t) { return t ? Qt.formatDateTime(new Date(t * 1000), "dd/MM HH:mm") : "nunca"; }
    function irPara(p) { pagina = p; escudo.verRegisto(p === "registo", filtroTxt, soTxt); }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // ---- navegação -------------------------------------------------------------------------------
        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: 220
            color: janela.fundoLado
            Column {
                anchors.fill: parent; anchors.topMargin: 16; anchors.leftMargin: 8; anchors.rightMargin: 8
                spacing: 2
                Row {
                    x: 8; spacing: 10; height: 44
                    Escudinho { width: 30; height: 34; anchors.verticalCenter: parent.verticalCenter
                                cor: !janela.temServico ? janela.suave : (!janela.e.ligado ? janela.suave : janela.emPausa ? janela.ouro : janela.verde) }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Text { text: "Escudo"; color: janela.texto; font.pixelSize: 17; font.weight: Font.DemiBold }
                        Text { text: "bloqueio de anúncios"; color: janela.suave; font.pixelSize: 11 }
                    }
                }
                Item { width: 1; height: 12 }
                BotaoNav { glifo: "◉"; rotulo: "Painel"; ativo: janela.pagina === "painel"; onClicado: janela.irPara("painel") }
                BotaoNav { glifo: "☰"; rotulo: "Registo de pedidos"; ativo: janela.pagina === "registo"; onClicado: janela.irPara("registo") }
                BotaoNav { glifo: "⇩"; rotulo: "Listas de bloqueio"; ativo: janela.pagina === "listas"; onClicado: janela.irPara("listas") }
                BotaoNav { glifo: "✎"; rotulo: "Domínios"; ativo: janela.pagina === "dominios"; onClicado: janela.irPara("dominios") }
                BotaoNav { glifo: "⚙"; rotulo: "Ajustes"; ativo: janela.pagina === "ajustes"; onClicado: janela.irPara("ajustes") }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true; Layout.fillHeight: true
            spacing: 0

            // ---- o interruptor principal (sempre visível) ---------------------------------------------
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 84
                color: "transparent"
                visible: janela.temServico
                Rectangle {
                    anchors.fill: parent; anchors.margins: 16; anchors.bottomMargin: 4; radius: 12
                    color: janela.cartao
                    border.color: !janela.e.ligado ? janela.linha : janela.emPausa ? Tema.rgba(0.95, 0.76, 0.3, 0.5) : Tema.rgba(0.37, 0.82, 0.54, 0.45)
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 18; anchors.rightMargin: 14
                        spacing: 12
                        Column {
                            Layout.fillWidth: true
                            Text {
                                text: !janela.e.ligado ? "Proteção desligada"
                                    : janela.emPausa ? "Em pausa até às " + Qt.formatTime(new Date(janela.e.pausaAte * 1000), "HH:mm")
                                    : "Protegido — anúncios e rastreadores bloqueados"
                                color: janela.texto; font.pixelSize: 15; font.weight: Font.DemiBold
                            }
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: janela.e.ligado && !janela.e.sistemaUsa
                                      ? "⚠ O sistema ainda não está a usar o Escudo (o serviço falhou?). Desligue e volte a ligar."
                                      : (janela.e.ligado ? "Todo o DNS deste computador passa pelo Escudo"
                                                         : "Ligue para bloquear anúncios em todos os programas")
                                         + (janela.e.rede ? "  ·  e da rede de casa" : "")
                                color: janela.e.ligado && !janela.e.sistemaUsa ? janela.ouro : janela.suave; font.pixelSize: 12
                            }
                        }
                        Botao {
                            visible: !!janela.e.ligado
                            texto: janela.emPausa ? "Retomar" : "Pausar ▾"
                            onClicado: janela.emPausa ? escudo.pausar(0) : menuPausa.popup()
                            Menu {
                                id: menuPausa
                                MenuItem { text: "5 minutos"; onTriggered: escudo.pausar(300) }
                                MenuItem { text: "30 minutos"; onTriggered: escudo.pausar(1800) }
                                MenuItem { text: "1 hora"; onTriggered: escudo.pausar(3600) }
                            }
                        }
                        Switch { checked: !!janela.e.ligado; onToggled: { escudo.ligar(checked); checked = Qt.binding(() => !!janela.e.ligado); } }
                    }
                }
            }

            StackLayout {
                Layout.fillWidth: true; Layout.fillHeight: true
                visible: janela.temServico
                currentIndex: ["painel", "registo", "listas", "dominios", "ajustes"].indexOf(janela.pagina)
                PaginaPainel {}
                PaginaRegisto {}
                PaginaListas {}
                PaginaDominios {}
                PaginaAjustes {}
            }

            // ---- sem serviço ------------------------------------------------------------------------
            Item {
                Layout.fillWidth: true; Layout.fillHeight: true
                visible: !janela.temServico
                Column {
                    anchors.centerIn: parent; spacing: 14; width: 440
                    Escudinho { anchors.horizontalCenter: parent.horizontalCenter; width: 64; height: 72; cor: janela.suave }
                    Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                           text: janela.e.servico === undefined || janela.e.servico === null ? "A ligar ao serviço…" : "O serviço do Escudo não está a correr"
                           color: janela.texto; font.pixelSize: 17; font.weight: Font.DemiBold }
                    Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; visible: janela.e.servico === false
                           text: (janela.e.erro || "") + "\nA internet funciona normalmente na mesma."; color: janela.suave }
                    Botao { anchors.horizontalCenter: parent.horizontalCenter; visible: janela.e.servico === false
                            texto: "Iniciar o serviço"; principal: true; onClicado: escudo.iniciarServico() }
                }
            }
        }
    }

    // ---- aviso em baixo ------------------------------------------------------------------------------
    Rectangle {
        id: toast
        property string texto: ""
        anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 18
        width: Math.min(parent.width - 60, tt.implicitWidth + 36); height: 40; radius: 20
        color: Tema.c("#3a3846"); border.color: janela.linha
        opacity: texto && tempoToast.running ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Text { id: tt; anchors.centerIn: parent; width: parent.width - 30; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter
               text: toast.texto; color: janela.texto }
        Timer { id: tempoToast; interval: 4500 }
        Connections { target: escudo; function onMudou() { if (escudo.mensagem && escudo.mensagem !== toast.texto) { toast.texto = escudo.mensagem; tempoToast.restart(); } } }
    }

    // =================================================================================================
    component Escudinho: Canvas {
        id: es
        property color cor: janela.verde
        onCorChanged: requestPaint()
        onPaint: {
            const c = getContext("2d"); c.reset();
            const w = width, h = height;
            c.beginPath();
            c.moveTo(w / 2, 1);
            c.lineTo(w - 1, h * 0.18);
            c.bezierCurveTo(w - 1, h * 0.62, w * 0.78, h * 0.86, w / 2, h - 1);
            c.bezierCurveTo(w * 0.22, h * 0.86, 1, h * 0.62, 1, h * 0.18);
            c.closePath();
            c.fillStyle = Tema.rgba(es.cor.r, es.cor.g, es.cor.b, 0.22); c.fill();
            c.strokeStyle = es.cor; c.lineWidth = 2; c.stroke();
            c.beginPath();
            c.moveTo(w * 0.3, h * 0.5); c.lineTo(w * 0.45, h * 0.64); c.lineTo(w * 0.72, h * 0.36);
            c.lineWidth = 2.4; c.stroke();
        }
    }

    component BotaoNav: Rectangle {
        id: bn
        property string glifo
        property string rotulo
        property bool ativo
        signal clicado()
        width: parent.width; height: 40; radius: 6
        color: ativo ? Tema.rgba(1, 1, 1, 0.08) : (ma.containsMouse ? Tema.rgba(1, 1, 1, 0.05) : "transparent")
        Rectangle { visible: bn.ativo; x: 0; anchors.verticalCenter: parent.verticalCenter; width: 3; height: 16; radius: 2; color: janela.realce }
        Text { x: 14; width: 18; anchors.verticalCenter: parent.verticalCenter; text: bn.glifo; color: janela.texto; font.pixelSize: 15; horizontalAlignment: Text.AlignHCenter }
        Text { x: 44; anchors.verticalCenter: parent.verticalCenter; text: bn.rotulo; color: janela.texto; width: parent.width - 50; elide: Text.ElideRight }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: bn.clicado() }
    }

    component Botao: Rectangle {
        id: bt
        property string texto
        property bool principal: false
        property bool perigo: false
        signal clicado()
        implicitWidth: tb.implicitWidth + 26; implicitHeight: 32; radius: 6
        opacity: enabled ? 1 : 0.4
        color: principal ? (mb.containsMouse ? Qt.lighter(janela.realce, 1.1) : janela.realce)
                         : perigo ? (mb.containsMouse ? Tema.rgba(1, 0.42, 0.5, 0.3) : Tema.rgba(1, 0.42, 0.5, 0.16))
                         : (mb.containsMouse ? Tema.rgba(1, 1, 1, 0.12) : Tema.rgba(1, 1, 1, 0.07))
        Text { id: tb; anchors.centerIn: parent; text: bt.texto; color: bt.principal ? Tema.c("#10131c") : janela.texto; font.weight: Font.DemiBold }
        MouseArea { id: mb; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: bt.clicado() }
    }

    component Campo: TextField {
        color: janela.texto
        placeholderTextColor: janela.suave
        selectByMouse: true
        background: Rectangle { radius: 7; color: Tema.rgba(1, 1, 1, 0.06); border.color: parent.activeFocus ? janela.realce : janela.linha }
    }

    component Cartao: Rectangle {
        default property alias conteudo: dentro.data
        property string titulo: ""
        radius: 12; color: janela.cartao
        implicitHeight: dentro.implicitHeight + (titulo ? 44 : 20)
        Text { visible: !!parent.titulo; x: 16; y: 14; text: parent.titulo; color: janela.texto; font.pixelSize: 14; font.weight: Font.DemiBold }
        ColumnLayout { id: dentro; x: 16; y: parent.titulo ? 40 : 10; width: parent.width - 32; spacing: 6 }
    }

    component Numero: Rectangle {
        property string rotulo
        property string valor
        property color cor: janela.realce
        Layout.fillWidth: true; implicitHeight: 86; radius: 12; color: janela.cartao
        Rectangle { x: 0; y: 14; width: 3; height: parent.height - 28; radius: 2; color: parent.cor }
        Column {
            x: 18; anchors.verticalCenter: parent.verticalCenter; spacing: 4
            Text { text: parent.parent.valor; color: janela.texto; font.pixelSize: 24; font.weight: Font.DemiBold }
            Text { text: parent.parent.rotulo; color: janela.suave; font.pixelSize: 12 }
        }
    }

    component LinhaTop: Item {
        id: lt
        property string nome
        property int vezes
        property int maximo: 1
        property color cor: janela.vermelho
        Layout.fillWidth: true; implicitHeight: 26
        Rectangle { anchors.verticalCenter: parent.verticalCenter; height: 22; radius: 4
                    width: Math.max(4, (parent.width - 70) * lt.vezes / Math.max(1, lt.maximo)); color: Tema.rgba(lt.cor.r, lt.cor.g, lt.cor.b, 0.16) }
        Text { x: 8; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 80; elide: Text.ElideMiddle; text: lt.nome; color: janela.texto; font.pixelSize: 12 }
        Text { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: janela.num(lt.vezes); color: janela.suave; font.pixelSize: 12 }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.RightButton; onClicked: menuTop.popup() }
        Menu {
            id: menuTop
            MenuItem { text: "Permitir " + lt.nome; onTriggered: escudo.permitir(lt.nome) }
            MenuItem { text: "Bloquear " + lt.nome; onTriggered: escudo.bloquear(lt.nome) }
            MenuItem { text: "Copiar"; onTriggered: escudo.copiar(lt.nome) }
        }
    }

    // ---- Painel -----------------------------------------------------------------------------------------
    component PaginaPainel: ScrollView {
        id: pp
        clip: true
        contentWidth: availableWidth
        ColumnLayout {
            width: pp.availableWidth - 32; x: 16; spacing: 12
            Item { implicitHeight: 4 }
            RowLayout {
                Layout.fillWidth: true; spacing: 12
                Numero { rotulo: "Pedidos hoje"; valor: janela.num(janela.e.totalDia); cor: janela.realce }
                Numero { rotulo: "Bloqueados hoje"; valor: janela.num(janela.e.bloqueadosDia); cor: janela.vermelho }
                Numero { rotulo: "Percentagem bloqueada"; valor: janela.pct(janela.e.bloqueadosDia, janela.e.totalDia); cor: janela.ouro }
                Numero { rotulo: "Domínios nas listas"; valor: janela.num(janela.e.dominiosBloqueados); cor: janela.verde }
            }
            Cartao {
                Layout.fillWidth: true
                titulo: "Últimas 24 horas"
                Canvas {
                    id: grafico
                    Layout.fillWidth: true; Layout.preferredHeight: 150
                    property var serie: janela.e.serie || []
                    onSerieChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onPaint: {
                        const c = getContext("2d"); c.reset();
                        const s = serie, n = s.length, w = width, h = height - 16;
                        let m = 1;
                        for (let i = 0; i < n; i++) m = Math.max(m, s[i][0]);
                        c.strokeStyle = Tema.rgba(1, 1, 1, 0.06); c.lineWidth = 1;
                        for (let k = 1; k < 4; k++) { const y = Math.round(h * k / 4) + 0.5; c.beginPath(); c.moveTo(0, y); c.lineTo(w, y); c.stroke(); }
                        if (!n) return;
                        const bw = w / n;
                        for (let i = 0; i < n; i++) {
                            const t = h * s[i][0] / m, b = h * s[i][1] / m;
                            c.fillStyle = Tema.rgba(0.48, 0.65, 1, 0.55); c.fillRect(i * bw + 0.5, h - t, Math.max(1, bw - 1), t - b);
                            c.fillStyle = Tema.rgba(1, 0.42, 0.5, 0.85); c.fillRect(i * bw + 0.5, h - b, Math.max(1, bw - 1), b);
                        }
                        c.fillStyle = Tema.c("#a8a3b6"); c.font = "11px Inter";
                        c.fillText("há 24 h", 0, height - 2);
                        c.fillText("agora", w - 34, height - 2);
                    }
                }
                Row {
                    spacing: 18
                    Row { spacing: 6; Rectangle { width: 10; height: 10; radius: 2; color: Tema.rgba(0.48, 0.65, 1, 0.8); anchors.verticalCenter: parent.verticalCenter }
                          Text { text: "Permitidos"; color: janela.suave; font.pixelSize: 12 } }
                    Row { spacing: 6; Rectangle { width: 10; height: 10; radius: 2; color: janela.vermelho; anchors.verticalCenter: parent.verticalCenter }
                          Text { text: "Bloqueados"; color: janela.suave; font.pixelSize: 12 } }
                }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 12
                Cartao {
                    Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.alignment: Qt.AlignTop
                    titulo: "Mais bloqueados hoje"
                    Repeater {
                        model: janela.e.topBloqueados || []
                        delegate: LinhaTop { required property var modelData; nome: modelData[0]; vezes: modelData[1]
                                             maximo: ((janela.e.topBloqueados || [])[0] || [0, 1])[1]; cor: janela.vermelho }
                    }
                    Text { visible: !(janela.e.topBloqueados || []).length; text: "Ainda nada hoje."; color: janela.suave }
                }
                Cartao {
                    Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.alignment: Qt.AlignTop
                    titulo: "Mais pedidos (permitidos)"
                    Repeater {
                        model: janela.e.topPermitidos || []
                        delegate: LinhaTop { required property var modelData; nome: modelData[0]; vezes: modelData[1]
                                             maximo: ((janela.e.topPermitidos || [])[0] || [0, 1])[1]; cor: janela.realce }
                    }
                    Text { visible: !(janela.e.topPermitidos || []).length; text: "Ainda nada hoje."; color: janela.suave }
                }
            }
            Cartao {
                Layout.fillWidth: true
                visible: !!janela.e.rede
                titulo: "Aparelhos que usam o Escudo"
                Repeater {
                    model: janela.e.clientes || []
                    delegate: LinhaTop { required property var modelData; nome: modelData[0] === "127.0.0.1" ? "Este computador" : modelData[0]
                                         vezes: modelData[1]; maximo: ((janela.e.clientes || [])[0] || [0, 1])[1]; cor: janela.verde }
                }
            }
            Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 11
                   text: "Clique com o botão direito num nome para o permitir ou bloquear. Desde sempre: " + janela.num(janela.e.total) + " pedidos, " + janela.num(janela.e.bloqueados) + " bloqueados." }
            Item { implicitHeight: 70 }
        }
    }

    // ---- Registo -----------------------------------------------------------------------------------------
    component PaginaRegisto: ColumnLayout {
        id: pr
        spacing: 8
        // a lista só se renova sozinha quando está no topo (para não saltar enquanto se lê)
        property var linhas: []
        Connections { target: escudo; function onRegistoMudou() { if (lista.contentY <= 4 || pr.linhas.length === 0) pr.linhas = escudo.registo; } }
        RowLayout {
            Layout.fillWidth: true; Layout.leftMargin: 16; Layout.rightMargin: 16; Layout.topMargin: 6
            spacing: 8
            Campo {
                id: filtroRegisto
                Layout.fillWidth: true
                placeholderText: "Procurar um nome (ex.: doubleclick) ou um aparelho (IP)"
                onTextChanged: { janela.filtroTxt = text; escudo.verRegisto(true, text, janela.soTxt); }
            }
            ComboBox {
                id: soRegisto
                property string valor: ["", "bloqueados", "permitidos"][currentIndex]
                model: ["Todos", "Só bloqueados", "Só permitidos"]
                implicitWidth: 160
                onCurrentIndexChanged: { janela.soTxt = valor; escudo.verRegisto(true, janela.filtroTxt, valor); }
            }
        }
        Rectangle {
            Layout.fillWidth: true; Layout.fillHeight: true; Layout.leftMargin: 16; Layout.rightMargin: 16; Layout.bottomMargin: 16
            radius: 12; color: janela.cartao; clip: true
            ListView {
                id: lista
                anchors.fill: parent; anchors.margins: 6
                model: pr.linhas
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {}
                header: Item {
                    width: lista.width; height: 30
                    Row {
                        x: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 0
                        Text { width: 74; text: "Hora"; color: janela.suave; font.pixelSize: 12 }
                        Text { width: 54; text: "Tipo"; color: janela.suave; font.pixelSize: 12 }
                        Text { width: lista.width - 74 - 54 - 120 - 110 - 130; text: "Nome"; color: janela.suave; font.pixelSize: 12 }
                        Text { width: 120; text: "Aparelho"; color: janela.suave; font.pixelSize: 12 }
                        Text { width: 110; text: "Resultado"; color: janela.suave; font.pixelSize: 12 }
                    }
                }
                delegate: Rectangle {
                    id: lr
                    required property var modelData
                    required property int index
                    readonly property string res: modelData[4]
                    width: lista.width; height: 32; radius: 6
                    color: mr.containsMouse ? Tema.rgba(1, 1, 1, 0.05) : (index % 2 ? Tema.rgba(1, 1, 1, 0.02) : "transparent")
                    Row {
                        x: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 0
                        Text { width: 74; text: janela.hora(lr.modelData[0]); color: janela.suave; font.pixelSize: 12 }
                        Text { width: 54; text: lr.modelData[3]; color: janela.suave; font.pixelSize: 12 }
                        Text { width: lista.width - 74 - 54 - 120 - 110 - 130; elide: Text.ElideMiddle; text: lr.modelData[2]; color: janela.texto; font.pixelSize: 12 }
                        Text { width: 120; elide: Text.ElideRight; text: lr.modelData[1] === "127.0.0.1" ? "este PC" : lr.modelData[1]; color: janela.suave; font.pixelSize: 12 }
                        Text {
                            width: 110; font.pixelSize: 12; font.weight: Font.DemiBold
                            text: ({ bloqueado: "Bloqueado", permitido: "Permitido (lista)", pausa: "Em pausa", canario: "Firefox DoH off", normal: "OK" })[lr.res] || lr.res
                            color: lr.res === "bloqueado" ? janela.vermelho : lr.res === "permitido" ? janela.verde : lr.res === "pausa" ? janela.ouro : janela.suave
                        }
                    }
                    MouseArea { id: mr; anchors.fill: parent; hoverEnabled: true }
                    Botao {
                        anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter
                        implicitHeight: 24; width: 118
                        visible: mr.containsMouse || sobreBotao.hovered
                        texto: lr.res === "bloqueado" ? "Permitir" : "Bloquear"
                        perigo: lr.res !== "bloqueado"
                        onClicado: lr.res === "bloqueado" ? escudo.permitir(lr.modelData[2]) : escudo.bloquear(lr.modelData[2])
                        HoverHandler { id: sobreBotao }
                    }
                }
                Text { anchors.centerIn: parent; visible: lista.count === 0; color: janela.suave
                       text: janela.e.ligado || janela.e.rede ? "Ainda sem pedidos (ou nenhum bate com a procura)." : "Ligue o Escudo para ver aqui os pedidos." }
            }
        }
    }

    // ---- Listas -------------------------------------------------------------------------------------------
    component PaginaListas: ScrollView {
        id: pl
        clip: true
        contentWidth: availableWidth
        ColumnLayout {
            width: pl.availableWidth - 32; x: 16; spacing: 12
            Item { implicitHeight: 4 }
            Cartao {
                Layout.fillWidth: true
                titulo: "Adicionar uma lista (os mesmos links do Pi-hole)"
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Campo { id: novaUrl; Layout.fillWidth: true; placeholderText: "https://… (pode colar vários links, um por linha ou separados por espaço)"
                            onAccepted: if (text) { escudo.adicionarLista(text, ""); text = ""; } }
                    Botao { texto: "Adicionar"; principal: true; enabled: novaUrl.text.length > 8
                            onClicado: { escudo.adicionarLista(novaUrl.text, ""); novaUrl.text = ""; } }
                }
                Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 11
                       text: "Formatos aceites: hosts (0.0.0.0 nome), um domínio por linha e Adblock (||dominio^, com exceções @@||dominio^). As listas atualizam-se sozinhas a cada 7 dias." }
            }
            Cartao {
                Layout.fillWidth: true
                titulo: "As suas listas"
                RowLayout {
                    Layout.fillWidth: true
                    Text { Layout.fillWidth: true; color: janela.suave; font.pixelSize: 12
                           text: janela.e.aAtualizar ? "A atualizar… (" + janela.num(janela.e.dominiosBloqueados) + " domínios até agora)"
                                                      : janela.num(janela.e.dominiosBloqueados) + " domínios bloqueados no total" + (janela.e.excecoes ? ", " + janela.num(janela.e.excecoes) + " exceções" : "") }
                    Botao { texto: janela.e.aAtualizar ? "A atualizar…" : "Atualizar agora"; enabled: !janela.e.aAtualizar; onClicado: escudo.atualizar() }
                }
                Repeater {
                    model: janela.e.listas || []
                    delegate: Rectangle {
                        id: ll
                        required property var modelData
                        Layout.fillWidth: true; implicitHeight: 62; radius: 8
                        color: Tema.rgba(1, 1, 1, 0.03)
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 8; spacing: 10
                            Column {
                                Layout.fillWidth: true; spacing: 3
                                Text { width: parent.width; elide: Text.ElideRight; color: janela.texto
                                       text: ll.modelData.nome || ll.modelData.url.replace(/^https?:\/\//, "") }
                                Text { width: parent.width; elide: Text.ElideMiddle; color: janela.suave; font.pixelSize: 11; text: ll.modelData.url }
                                Text { width: parent.width; elide: Text.ElideRight; font.pixelSize: 11
                                       color: ll.modelData.erro ? janela.vermelho : janela.suave
                                       text: ll.modelData.erro ? "⚠ " + ll.modelData.erro
                                                               : janela.num(ll.modelData.dominios) + " domínios  ·  atualizada " + janela.dataCurta(ll.modelData.atualizada) }
                            }
                            Switch { checked: ll.modelData.ligada; onToggled: escudo.ligarLista(ll.modelData.url, checked) }
                            Botao { texto: "Tirar"; perigo: true; onClicado: escudo.tirarLista(ll.modelData.url) }
                        }
                    }
                }
            }
            Cartao {
                Layout.fillWidth: true
                titulo: "Listas sugeridas"
                Repeater {
                    model: escudo.sugestoes
                    delegate: RowLayout {
                        id: ls
                        required property var modelData
                        readonly property bool ja: (janela.e.listas || []).some(l => l.url === modelData.url)
                        Layout.fillWidth: true; spacing: 8
                        Column {
                            Layout.fillWidth: true
                            Text { width: parent.width; elide: Text.ElideRight; text: ls.modelData.nome; color: janela.texto }
                            Text { width: parent.width; elide: Text.ElideMiddle; text: ls.modelData.url; color: janela.suave; font.pixelSize: 11 }
                        }
                        Botao { texto: ls.ja ? "Já tem" : "Adicionar"; enabled: !ls.ja; onClicado: escudo.adicionarLista(ls.modelData.url, ls.modelData.nome) }
                    }
                }
                Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 11
                       text: "Muitas listas juntas bloqueiam mais, mas podem estragar alguns sites. Se algo deixar de funcionar, veja no Registo o que foi bloqueado e permita-o." }
            }
            Item { implicitHeight: 70 }
        }
    }

    // ---- Domínios -------------------------------------------------------------------------------------------
    component ListaDominios: Cartao {
        id: ld
        property var itens: []
        property string vazio: ""
        signal tirar(string d)
        Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.alignment: Qt.AlignTop
        Repeater {
            model: ld.itens
            delegate: RowLayout {
                required property var modelData
                Layout.fillWidth: true
                Text { Layout.fillWidth: true; elide: Text.ElideMiddle; text: modelData; color: janela.texto; font.family: "monospace"; font.pixelSize: 12 }
                Botao { texto: "✕"; implicitHeight: 24; onClicado: ld.tirar(modelData) }
            }
        }
        Text { visible: !ld.itens.length; text: ld.vazio; color: janela.suave; font.pixelSize: 12 }
    }

    component PaginaDominios: ScrollView {
        id: pd
        clip: true
        contentWidth: availableWidth
        ColumnLayout {
            width: pd.availableWidth - 32; x: 16; spacing: 12
            Item { implicitHeight: 4 }
            Cartao {
                Layout.fillWidth: true
                titulo: "Permitir ou bloquear um domínio"
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Campo { id: dom; Layout.fillWidth: true
                            placeholderText: eRegex.checked ? "expressão regular, ex.: ^ads?[0-9]*\\." : "ex.: anuncios.exemplo.com  (vale também para os subdomínios)" }
                    Botao { texto: "Permitir"; enabled: dom.text.length > 2
                            onClicado: { eRegex.checked ? escudo.regex(dom.text, false) : escudo.permitir(dom.text); dom.text = ""; } }
                    Botao { texto: "Bloquear"; perigo: true; enabled: dom.text.length > 2
                            onClicado: { eRegex.checked ? escudo.regex(dom.text, true) : escudo.bloquear(dom.text); dom.text = ""; } }
                }
                CheckBox { id: eRegex; text: "É uma expressão regular (como no Pi-hole)" }
                Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 11
                       text: "O que permitir aqui passa sempre, mesmo que esteja numa lista. O que bloquear aqui é bloqueado sempre, com os subdomínios." }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 12
                ListaDominios { titulo: "Sempre permitidos"; itens: janela.e.permitidos || []; vazio: "Nenhum."; onTirar: (d) => escudo.tirarPermitido(d) }
                ListaDominios { titulo: "Sempre bloqueados"; itens: janela.e.bloqueadosProprios || []; vazio: "Nenhum."; onTirar: (d) => escudo.tirarBloqueado(d) }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 12
                ListaDominios { titulo: "Expressões que permitem"; itens: janela.e.regexPermitido || []; vazio: "Nenhuma."; onTirar: (d) => escudo.tirarRegex(d) }
                ListaDominios { titulo: "Expressões que bloqueiam"; itens: janela.e.regexBloqueio || []; vazio: "Nenhuma."; onTirar: (d) => escudo.tirarRegex(d) }
            }
            Item { implicitHeight: 70 }
        }
    }

    // ---- Ajustes ---------------------------------------------------------------------------------------------
    component PaginaAjustes: ScrollView {
        id: pa
        clip: true
        contentWidth: availableWidth
        ColumnLayout {
            width: pa.availableWidth - 32; x: 16; spacing: 12
            Item { implicitHeight: 4 }
            Cartao {
                Layout.fillWidth: true
                titulo: "Servidores de DNS (para onde vai o que não é bloqueado)"
                ButtonGroup { id: grupoSrv }
                Repeater {
                    model: [
                        { id: "auto", nome: "Automático — os do router / da ligação" },
                        { id: "cloudflare", nome: "Cloudflare (1.1.1.1) — rápido e privado" },
                        { id: "quad9", nome: "Quad9 (9.9.9.9) — bloqueia também sites perigosos" },
                        { id: "google", nome: "Google (8.8.8.8)" },
                        { id: "adguard", nome: "AdGuard DNS (94.140.14.14)" },
                        { id: "proprios", nome: "Os meus servidores:" }
                    ]
                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        RadioButton {
                            ButtonGroup.group: grupoSrv
                            text: modelData.nome
                            checked: (janela.e.servidores || "auto") === modelData.id
                            onToggled: if (checked && modelData.id !== "proprios") escudo.servidores(modelData.id, "")
                        }
                        Campo { visible: modelData.id === "proprios"; Layout.fillWidth: true; id: srvProprios
                                placeholderText: (janela.e.servidoresProprios || []).join(" ") || "ex.: 192.168.1.1 1.1.1.1" }
                        Botao { visible: modelData.id === "proprios"; texto: "Usar"; onClicado: escudo.servidores("proprios", srvProprios.text || (janela.e.servidoresProprios || []).join(" ")) }
                    }
                }
                Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 11
                       text: "Em uso agora: " + ((janela.e.servidoresEmUso || []).join("  ·  ") || "—") }
            }
            Cartao {
                Layout.fillWidth: true
                titulo: "Proteger a casa toda (telemóveis, TV, tablets…)"
                RowLayout {
                    Layout.fillWidth: true
                    Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; color: janela.texto
                           text: "Os outros aparelhos da rede podem usar este computador como DNS" }
                    Switch { checked: !!janela.e.rede; onToggled: { escudo.rede(checked); checked = Qt.binding(() => !!janela.e.rede); } }
                }
                Text {
                    Layout.fillWidth: true; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 12
                    visible: !!janela.e.rede
                    text: (janela.e.ipsRede || []).length
                          ? "No router (DHCP › DNS) ou no Wi-Fi de cada aparelho, ponha como DNS: " + (janela.e.ipsRede || []).join(" ou ")
                            + "\nDica: dê um IP fixo a este computador (Configurações › Rede), senão o endereço pode mudar. O computador tem de estar ligado para os outros terem internet."
                          : "A abrir… (IPs deste computador: " + ((janela.e.ipsPossiveis || []).join(", ") || "nenhum") + ")"
                }
                Botao { visible: !!janela.e.rede && (janela.e.ipsRede || []).length > 0; texto: "Copiar o endereço"
                        onClicado: escudo.copiar((janela.e.ipsRede || [])[0]) }
            }
            Cartao {
                Layout.fillWidth: true
                titulo: "Bom saber"
                Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 12; lineHeight: 1.2
                       text: "• Bloqueia por nome (DNS): funciona em todos os programas e jogos, mas não tira os anúncios do YouTube, que vêm do mesmo sítio que os vídeos.\n"
                             + "• O Firefox é avisado para não usar o DNS próprio dele (DoH). No Chrome, se ativou “Usar DNS seguro”, desligue-o em Definições › Privacidade.\n"
                             + "• Se o serviço falhar, o computador volta sozinho ao DNS normal: a internet nunca fica parada.\n"
                             + "• Os dados ficam só neste computador." }
            }
            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                Botao { texto: "Apagar as estatísticas e o registo"; perigo: true; onClicado: escudo.limpar() }
            }
            Item { implicitHeight: 70 }
        }
    }
}
