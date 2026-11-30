// CarinaeOS — Documentos (Carinae Arquivos), aspeto Finder: barra lateral de cima a baixo com
// Favoritos/Locais/Etiquetas, barra de ferramentas unificada (voltar/avançar, nome da pasta, vistas
// Ícones/Lista/Colunas/Galeria, ações e pesquisa), abas só com mais de uma, barra de caminho e de estado,
// pré-visualização rápida com Espaço. Os botões da janela e os ícones são os do CarinaeOS.
// (O aspeto Windows 11 continua no Main.qml: ~/.config/carinaeos/arquivos-estilo = windows)
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Window
import "file:///usr/local/share/carinaeos/comum/tema"

ApplicationWindow {
    id: janela
    width: 1220; height: 780
    minimumWidth: 720; minimumHeight: 460
    visible: true
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"
    title: arquivos.titulo

    readonly property bool maximizada: visibility === Window.Maximized || visibility === Window.FullScreen

    // ---- cores (aspeto Finder, claro e escuro) --------------------------------------------------
    QtObject {
        id: t
        readonly property bool e: arquivos.escuro
        readonly property color fundo: e ? Tema.c("#1e1e1e") : Tema.c("#ffffff")
        readonly property color barra: e ? Tema.c("#2b2b2d") : Tema.c("#f6f6f7")
        readonly property color mica: barra
        readonly property color lateral: e ? Tema.c("#252527") : Tema.c("#ebebef")
        readonly property color linhaLateral: e ? Tema.c("#3a3a3c") : Tema.c("#dcdce0")
        readonly property color painel: e ? Tema.c("#232325") : Tema.c("#f7f7f8")
        readonly property color linha: e ? Tema.c("#38383a") : Tema.c("#e3e3e6")
        readonly property color moldura: e ? Tema.c("#4a4a4c") : Tema.rgba(0, 0, 0, 0.22)
        readonly property color texto: e ? Tema.c("#f2f2f7") : Tema.c("#1d1d1f")
        readonly property color texto2: e ? Tema.c("#d1d1d6") : Tema.c("#3c3c43")
        readonly property color texto3: e ? Tema.c("#98989d") : Tema.c("#86868b")
        readonly property color hover: e ? Tema.rgba(1, 1, 1, 0.07) : Tema.rgba(0, 0, 0, 0.05)
        readonly property color carregado: e ? Tema.rgba(1, 1, 1, 0.12) : Tema.rgba(0, 0, 0, 0.10)
        readonly property color acento: e ? Tema.c("#0a84ff") : Tema.c("#007aff")
        readonly property color acentoTexto: Tema.c("#ffffff")
        readonly property color acentoAnel: e ? Tema.rgba(0.04, 0.52, 1, 0.6) : Tema.rgba(0, 0.48, 1, 0.5)
        readonly property color selecao: e ? Tema.rgba(0.04, 0.52, 1, 0.25) : Tema.rgba(0, 0.48, 1, 0.12)
        readonly property color selecaoHover: e ? Tema.rgba(0.04, 0.52, 1, 0.32) : Tema.rgba(0, 0.48, 1, 0.18)
        readonly property color selInativa: e ? Tema.c("#464649") : Tema.c("#dcdce1")
        readonly property color selIcone: e ? Tema.rgba(1, 1, 1, 0.12) : Tema.rgba(0, 0, 0, 0.08)
        readonly property color navSel: e ? Tema.rgba(1, 1, 1, 0.11) : Tema.rgba(0, 0, 0, 0.09)
        readonly property color faixa: e ? Tema.rgba(1, 1, 1, 0.035) : Tema.c("#f4f5f5")
        readonly property color segFundo: e ? Tema.c("#3a3a3c") : Tema.c("#e3e3e8")
        readonly property color segAtivo: e ? Tema.c("#636366") : Tema.c("#ffffff")
        readonly property color abas: e ? Tema.c("#1f1f21") : Tema.c("#e2e2e6")
        readonly property color abaAtiva: barra
        readonly property color campo: e ? Tema.c("#3a3a3c") : Tema.c("#e5e5ea")
        readonly property color campoBorda: e ? Tema.rgba(1, 1, 1, 0.08) : Tema.rgba(0, 0, 0, 0.06)
        readonly property color menu: e ? Tema.c("#2c2c2e") : Tema.c("#f6f6f8")
        readonly property color menuBorda: e ? Tema.c("#48484a") : Tema.c("#d2d2d7")
        readonly property color perigo: Tema.c("#ff3b30")
        readonly property string letra: "Inter"
    }
    font.family: t.letra
    font.pixelSize: 13

    // ---- estado da interface --------------------------------------------------------------------
    property bool painelDetalhes: false
    property int renomearIndice: -1
    property int ancora: -1                       // para Shift+clique
    property var detalhe: ({})
    property var expandidos: ({ computador: true, rede: true })
    property int larguraNav: 210
    property bool lateralVisivel: true
    property var secoesFechadas: ({})
    property var colunas: ({ nome: 340, data: 180, tipo: 170, tamanho: 96, local: 240 })
    readonly property string modo: arquivos.modo
    // a lista de itens em JavaScript, refeita só quando a pasta muda (e não a cada clique)
    readonly property var itensJs: arquivos.lista
    // o tamanho dos ícones (zoom): muda à vista enquanto se arrasta e grava-se ao largar
    property int tamIcone: arquivos.tamIcone
    function zoom(passo) {
        const v = Math.max(24, Math.min(160, tamIcone + passo));
        tamIcone = v; arquivos.definirTamIcone(v);
        if (vista !== "icones") mudarVista("icones");
    }
    // a vista que se vê: ícones, lista, colunas ou fita (a "Galeria" do Finder)
    readonly property string vista: arquivos.pagina === "galeria" ? "icones"
                                  : (modo === "detalhes" || modo === "lista") ? "lista"
                                  : modo === "colunas" ? (arquivos.pagina === "" ? "colunas" : "lista")
                                  : modo === "fita" ? "fita" : "icones"
    readonly property bool focoNaVista: janela.active && vistaPasta.activeFocus
    signal mostrarNaColuna(int i)
    function mudarVista(v) {
        if (v === "icones") arquivos.definirModo(modo === "medios" ? "medios" : "icones");
        else if (v === "lista") arquivos.definirModo("detalhes");
        else arquivos.definirModo(v);
    }
    function mostrarIndice(i) {
        if (vista === "lista") lista.positionViewAtIndex(i, ListView.Contain);
        else if (vista === "icones") grelha.positionViewAtIndex(i, GridView.Contain);
        else if (vista === "fita") fita.positionViewAtIndex(i, ListView.Contain);
        else mostrarNaColuna(i);
    }
    // a barra lateral do Finder: Favoritos, Locais e Etiquetas, a partir da navegação do motor
    readonly property var navFinder: {
        const fav = [], loc = [], etq = [];
        let lixo = null;
        const nav = arquivos.navLeve;
        for (let i = 0; i < nav.length; i++) {
            const m = nav[i];
            if (m.separador) continue;
            if (m.icone === "win:lixeira") lixo = m;
            else if (m.etiqueta) etq.push(m);
            else if (m.grupo) loc.push(m);
            else fav.push(m);
        }
        if (lixo) loc.push(lixo);
        const saida = [];
        const secao = (chave, nome, lista) => {
            if (!lista.length) return;
            saida.push({ cabecalho: nome, secao: chave });
            if (!secoesFechadas[chave]) for (let k = 0; k < lista.length; k++) saida.push(Object.assign({ secao: chave }, lista[k]));
        };
        secao("fav", "Favoritos", fav);
        secao("loc", "Locais", loc);
        secao("etq", "Etiquetas", etq);
        return saida;
    }
    function glifo(m) {
        if (m.cofre) return "cadeado";
        const ic = m.icone || "";
        const mapa = { "win:inicio": "relogio", "win:galeria": "fotos", "win:pasta-trabalho": "ecra",
                       "win:pasta-transferencias": "transferir", "win:pasta-documentos": "documento",
                       "win:pasta-imagens": "imagem", "win:pasta-musica": "musica", "win:pasta-videos": "filme",
                       "win:lixeira": "lixo", "win:computador": "computador", "win:rede": "globo",
                       "win:disco-rede": "servidor", "win:servidor": "servidor" };
        if (mapa[ic]) return mapa[ic];
        if (m.grupo === "computador" || ic.startsWith("win:disco")) return "disco";
        return "pasta";
    }
    readonly property bool emPasta: arquivos.pagina === "" || arquivos.pagina === "pesquisa" || arquivos.pagina === "galeria"
    readonly property var selecionado: arquivos.selecao.length === 1 ? janela.itensJs[arquivos.selecao[0]] || null : null

    function selecionadoEm(i) { return arquivos.selecao.indexOf(i) !== -1 }
    function clicar(i, mods) {
        if (mods & Qt.ShiftModifier && ancora >= 0) arquivos.selecionarIntervalo(ancora, i);
        else if (mods & Qt.ControlModifier) { arquivos.selecionar(i, true); ancora = i; }
        else { arquivos.selecionar(i, false); ancora = i; }
        if (painelDetalhes) arquivos.detalhes(i);
    }
    function abrirItem(i) { renomearIndice = -1; arquivos.abrir(i) }
    function apagar(permanente) {
        if (!arquivos.selecao.length) return;
        // na Lixeira, eliminar é sempre de vez: pede confirmação
        if (permanente || arquivos.naLixeira) confirmarApagar.open(); else arquivos.apagarSelecao(false);
    }
    function mostrarDetalhesPainel() {
        if (!painelDetalhes) return;
        arquivos.detalhes(arquivos.selecao.length === 1 ? arquivos.selecao[0] : -1);
    }
    function fmtCaminho(c) {
        return c.startsWith("carinae:") ? arquivos.titulo : c;
    }

    // ---- separadores ---------------------------------------------------------------------------------
    ListModel { id: separadores }
    property int sepAtual: 0
    Component.onCompleted: separadores.append({ caminho: arquivos.caminho, titulo: arquivos.titulo, icone: arquivos.iconeAtual })
    Connections {
        target: arquivos
        function onCaminhoMudou() {
            if (separadores.count) {
                separadores.setProperty(janela.sepAtual, "caminho", arquivos.caminho);
                separadores.setProperty(janela.sepAtual, "titulo", arquivos.titulo);
                separadores.setProperty(janela.sepAtual, "icone", arquivos.iconeAtual);
            }
            janela.renomearIndice = -1;
            janela.ancora = -1;
            campoPesquisa.text = "";
            endereco.editando = false;
            if (campoEndereco.activeFocus) vistaPasta.forceActiveFocus();
            janela.detalhe = {};
            if (janela.painelDetalhes) arquivos.detalhes(-1);
        }
        function onAviso(texto) { aviso.mostrar(texto) }
        function onPedeCredenciais(alvo, titulo, utilizador) { credenciais.abrir(alvo, titulo, utilizador) }
        function onPedeRenomear() { if (arquivos.selecao.length === 1) janela.renomearIndice = arquivos.selecao[0] }
        function onDetalhesProntos(d) {
            janela.detalhe = d;
            if (propriedades.visible && propriedades.caminho === d.caminho) propriedades.dados = d;
        }
    }
    function novoSeparador(caminho) {
        separadores.append({ caminho: caminho || "carinae:inicio", titulo: "", icone: "" });
        irParaSeparador(separadores.count - 1);
    }
    function irParaSeparador(i) {
        if (i < 0 || i >= separadores.count) return;
        sepAtual = i;
        arquivos.entrar(separadores.get(i).caminho);
    }
    function fecharSeparador(i) {
        if (separadores.count <= 1) { Qt.quit(); return; }
        separadores.remove(i);
        if (sepAtual >= separadores.count) sepAtual = separadores.count - 1;
        else if (i < sepAtual) sepAtual--;
        arquivos.entrar(separadores.get(sepAtual).caminho);
    }

    // ---- atalhos de teclado (como no Explorador) ----------------------------------------------------
    Shortcut { sequence: "Ctrl+T"; onActivated: janela.novoSeparador("") }
    Shortcut { sequence: "Ctrl+W"; onActivated: janela.fecharSeparador(janela.sepAtual) }
    Shortcut { sequence: "Ctrl+Tab"; onActivated: janela.irParaSeparador((janela.sepAtual + 1) % separadores.count) }
    Shortcut { sequence: "Ctrl+Shift+Tab"; onActivated: janela.irParaSeparador((janela.sepAtual - 1 + separadores.count) % separadores.count) }
    Shortcut { sequences: ["Alt+Left", "Backspace"]; enabled: !campoEndereco.activeFocus && !campoPesquisa.activeFocus && janela.renomearIndice < 0
               onActivated: arquivos.voltar() }
    Shortcut { sequence: "Alt+Right"; onActivated: arquivos.avancar() }
    Shortcut { sequence: "Alt+Up"; onActivated: arquivos.subir() }
    Shortcut { sequence: "F5"; onActivated: arquivos.recarregar() }
    Shortcut { sequences: ["Ctrl+L", "Alt+D", "F4"]; onActivated: endereco.editar() }
    Shortcut { sequences: ["Ctrl+F", "Ctrl+E", "F3"]; onActivated: { campoPesquisa.forceActiveFocus(); campoPesquisa.selectAll() } }
    Shortcut { sequence: "Ctrl+Shift+N"; onActivated: arquivos.novaPastaRenomear() }
    Shortcut { sequence: "Ctrl+N"; onActivated: arquivos.abrirNovaJanela ? arquivos.abrirNovaJanela() : null }
    Shortcut { sequence: "Ctrl+H"; onActivated: arquivos.alternarOcultos() }
    Shortcut { sequence: "Ctrl+Shift+C"; onActivated: arquivos.copiarCaminho() }
    Shortcut { sequence: "Alt+Return"; onActivated: propriedades.abrirPara(arquivos.selecao.length === 1 ? arquivos.selecao[0] : -1) }
    Shortcut { sequence: "Ctrl+Shift+6"; onActivated: arquivos.definirModo("detalhes") }
    Shortcut { sequence: "Ctrl+Shift+2"; onActivated: arquivos.definirModo("icones") }
    Shortcut { sequence: "Ctrl+Shift+3"; onActivated: arquivos.definirModo("medios") }
    Shortcut { sequences: ["Alt+P", "Ctrl+Shift+P"]; onActivated: { janela.painelDetalhes = !janela.painelDetalhes; janela.mostrarDetalhesPainel() } }
    // as vistas como no Finder (Ctrl em vez de Cmd)
    Shortcut { sequence: "Ctrl+1"; onActivated: janela.mudarVista("icones") }
    Shortcut { sequence: "Ctrl+2"; onActivated: janela.mudarVista("lista") }
    Shortcut { sequence: "Ctrl+3"; onActivated: janela.mudarVista("colunas") }
    Shortcut { sequence: "Ctrl+4"; onActivated: janela.mudarVista("fita") }
    Shortcut { sequence: "Ctrl+Shift+G"; onActivated: endereco.editar() }
    Shortcut { sequence: "Ctrl+Alt+S"; onActivated: janela.lateralVisivel = !janela.lateralVisivel }
    Shortcut { sequence: "Ctrl+I"; onActivated: propriedades.abrirPara(arquivos.selecao.length === 1 ? arquivos.selecao[0] : -1) }
    Shortcut { sequence: "Ctrl+["; onActivated: arquivos.voltar() }
    Shortcut { sequences: ["Ctrl++", "Ctrl+="]; onActivated: janela.zoom(16) }
    Shortcut { sequence: "Ctrl+-"; onActivated: janela.zoom(-16) }
    Shortcut { sequence: "Ctrl+]"; onActivated: arquivos.avancar() }

    // ======================================================================================================
    // a janela: cantos redondos, barra lateral inteira à esquerda (aspeto Finder)
    // ======================================================================================================
    Rectangle {
        id: moldura
        anchors.fill: parent
        radius: janela.maximizada ? 0 : 10
        color: t.fundo
        border.width: janela.maximizada ? 0 : 1
        border.color: t.moldura
        clip: true

        // ---- barra lateral, de cima a baixo (como no Finder) -----------------------------------------
        Rectangle {
            id: nav
            x: moldura.border.width; y: moldura.border.width
            width: janela.lateralVisivel ? janela.larguraNav : 0
            height: parent.height - 2 * moldura.border.width
            visible: width > 0
            color: t.lateral
            topLeftRadius: moldura.radius; bottomLeftRadius: moldura.radius
            clip: true
            Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

            // o espaço de cima arrasta a janela
            MouseArea {
                width: parent.width; height: 52
                acceptedButtons: Qt.LeftButton
                onPressed: { console.log("[documentos] arrastar (barra lateral)"); janela.startSystemMove() }
                onDoubleClicked: janela.maximizada ? janela.showNormal() : janela.showMaximized()
            }
            ListView {
                id: listaNav
                anchors.fill: parent
                anchors.topMargin: 52; anchors.bottomMargin: 8
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: janela.navFinder
                ScrollBar.vertical: BarraRolar {}
                delegate: LinhaNav {}
            }
            // a pega para mudar a largura
            MouseArea {
                anchors.right: parent.right; width: 6; height: parent.height
                cursorShape: Qt.SizeHorCursor
                property real x0
                onPressed: (r) => x0 = r.x
                onPositionChanged: (r) => janela.larguraNav = Math.max(150, Math.min(380, janela.larguraNav + r.x - x0))
            }
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: t.linhaLateral }
        }

        // ---- a parte da direita: barra de ferramentas, abas, conteúdo, caminho e estado ----------------
        ColumnLayout {
            id: area
            anchors.left: nav.right; anchors.right: parent.right
            anchors.top: parent.top; anchors.bottom: parent.bottom
            anchors.margins: moldura.border.width
            anchors.leftMargin: 0
            spacing: 0

            // ---- 1. barra de ferramentas unificada --------------------------------------------------
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                color: t.barra
                topRightRadius: moldura.radius
                topLeftRadius: nav.visible ? 0 : moldura.radius

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton
                    onPressed: { console.log("[documentos] arrastar (barra de ferramentas)"); janela.startSystemMove() }
                    onDoubleClicked: janela.maximizada ? janela.showNormal() : janela.showMaximized()
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10; anchors.rightMargin: botoesJanela.width + 16
                    spacing: 2

                    BotaoIco { nomeIco: "lateral"; dica: "Mostrar/ocultar a barra lateral (Ctrl+Alt+S)"
                               onClicado: janela.lateralVisivel = !janela.lateralVisivel }
                    Item { width: 4 }
                    BotaoIco { nomeIco: "chevE"; ativo: arquivos.podeVoltar; dica: "Voltar (Alt+Seta para a esquerda)"; onClicado: arquivos.voltar() }
                    BotaoIco { nomeIco: "chevD"; ativo: arquivos.podeAvancar; dica: "Avançar (Alt+Seta para a direita)"; onClicado: arquivos.avancar() }
                    Item { width: 8 }

                    // o nome da pasta (duplo clique: ir para outra pasta)
                    Text {
                        id: tituloPasta
                        Layout.maximumWidth: Math.max(60, area.width - 840)
                        text: arquivos.titulo
                        color: t.texto; font.pixelSize: 15; font.weight: Font.Bold
                        elide: Text.ElideRight
                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onPressed: (r) => { if (r.button === Qt.RightButton) menuCaminho.popup(); else janela.startSystemMove() }
                            onDoubleClicked: endereco.editar()
                        }
                    }
                    Item { Layout.fillWidth: true }

                    // as quatro vistas (Ícones, Lista, Colunas, Galeria)
                    Rectangle {
                        id: segmentos
                        Layout.preferredWidth: 4 * 32 + 6; Layout.preferredHeight: 28
                        radius: 7
                        color: t.segFundo
                        opacity: janela.emPasta ? 1 : 0.4
                        Row {
                            anchors.centerIn: parent
                            spacing: 2
                            Repeater {
                                model: [["icones", "icones", "Ícones (Ctrl+1)"], ["lista", "lista", "Lista (Ctrl+2)"],
                                        ["colunas", "colunas", "Colunas (Ctrl+3)"], ["fita", "galeria", "Galeria (Ctrl+4)"]]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool marcado: janela.vista === modelData[0]
                                    width: 32; height: 24; radius: 5
                                    color: marcado ? t.segAtivo : (rseg.containsMouse ? t.hover : "transparent")
                                    border.width: marcado && !t.e ? 0.5 : 0; border.color: Tema.rgba(0, 0, 0, 0.12)
                                    IcoF { anchors.centerIn: parent; nome: modelData[1]; lado: 16; cor: parent.marcado ? t.texto : t.texto2 }
                                    MouseArea { id: rseg; anchors.fill: parent; hoverEnabled: true; enabled: janela.emPasta
                                                onClicked: janela.mudarVista(modelData[0]) }
                                    DicaW { visible: rseg.containsMouse; text: modelData[2] }
                                }
                            }
                        }
                    }
                    Item { width: 6 }
                    BotaoIco { id: botaoOrdenar; nomeIco: "ordenar"; seta: true; dica: "Ordenar"; ativo: janela.emPasta
                               onClicado: menuOrdenar.popup(botaoOrdenar, 0, botaoOrdenar.height + 4) }
                    BotaoIco { id: botaoNovo; nomeIco: "novaPasta"; seta: true; dica: "Novo"; ativo: janela.emPasta && arquivos.pagina === ""
                               onClicado: menuNovo.popup(botaoNovo, 0, botaoNovo.height + 4) }
                    BotaoIco { nomeIco: "cortar"; dica: "Cortar (Ctrl+X)"; ativo: arquivos.selecao.length > 0 && arquivos.pagina === ""
                               onClicado: arquivos.copiarSelecao(true) }
                    BotaoIco { nomeIco: "copiar"; dica: "Copiar (Ctrl+C)"; ativo: arquivos.selecao.length > 0; onClicado: arquivos.copiarSelecao(false) }
                    BotaoIco { nomeIco: "colar"; dica: "Colar (Ctrl+V)"; ativo: arquivos.podeColar && arquivos.pagina === ""; onClicado: arquivos.colar() }
                    BotaoIco { nomeIco: "renomear"; dica: "Mudar o nome (F2)"; ativo: arquivos.selecao.length === 1 && arquivos.pagina === ""
                               onClicado: janela.renomearIndice = arquivos.selecao[0] }
                    BotaoIco { nomeIco: "lixo"; dica: "Mover para a Lixeira (Delete)"; ativo: arquivos.selecao.length > 0
                               onClicado: janela.apagar(false) }
                    Item { width: 4 }
                    BotaoIco { id: botaoEtq; nomeIco: "etiqueta"; dica: "Etiquetas"; ativo: arquivos.selecao.length === 1 && arquivos.pagina === ""
                               onClicado: menuEtqBarra.popup(botaoEtq, 0, botaoEtq.height + 4) }
                    BotaoIco { id: botaoPontos; nomeIco: "acoes"; seta: true; dica: "Ações"
                               onClicado: menuMais.popup(botaoPontos, 0, botaoPontos.height + 4) }
                    Item { width: 6 }

                    // pesquisa
                    Rectangle {
                        Layout.preferredWidth: campoPesquisa.activeFocus || campoPesquisa.text ? Math.min(260, area.width * 0.26) : Math.min(180, area.width * 0.2)
                        Layout.preferredHeight: 28
                        radius: 7
                        color: t.campo
                        border.width: campoPesquisa.activeFocus ? 2 : 0.5
                        border.color: campoPesquisa.activeFocus ? t.acentoAnel : t.campoBorda
                        IcoF { id: lupa; x: 8; anchors.verticalCenter: parent.verticalCenter; nome: "pesquisa"; lado: 14; cor: t.texto3 }
                        TextInput {
                            id: campoPesquisa
                            anchors.left: lupa.right; anchors.leftMargin: 6
                            anchors.right: limparPesq.left; anchors.rightMargin: 4
                            anchors.top: parent.top; anchors.bottom: parent.bottom
                            verticalAlignment: TextInput.AlignVCenter
                            color: t.texto; selectionColor: t.acento; selectedTextColor: t.acentoTexto
                            font.pixelSize: 13; font.family: t.letra
                            clip: true
                            onTextEdited: if (arquivos.pagina === "") arquivos.filtrar(text)
                            onAccepted: arquivos.pesquisar(text)
                            Keys.onEscapePressed: { text = ""; arquivos.filtrar(""); focus = false }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !parent.text
                                text: "Pesquisar"
                                color: t.texto3; font.pixelSize: 13
                                elide: Text.ElideRight; width: parent.width
                            }
                        }
                        Rectangle {
                            id: limparPesq
                            anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter
                            width: campoPesquisa.text ? 16 : 0; height: 16; radius: 8
                            visible: width > 0
                            color: t.texto3
                            IcoF { anchors.centerIn: parent; nome: "x"; lado: 10; cor: t.campo; espessura: 2.4 }
                            MouseArea { anchors.fill: parent; onClicked: { campoPesquisa.text = ""; arquivos.filtrar("") } }
                        }
                    }
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: t.linha }

                // os botões da janela: as caixinhas do CarinaeOS, iguais às de todas as janelas (à direita)
                Row {
                    id: botoesJanela
                    z: 20
                    anchors.right: parent.right; anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    BotaoJanela { nomeIco: "minimizar"; onClicado: { console.log("[documentos] minimizar"); janela.showMinimized() } }
                    BotaoJanela { nomeIco: janela.maximizada ? "restaurar" : "maximizar"
                                  onClicado: { console.log("[documentos] maximizar"); janela.maximizada ? janela.showNormal() : janela.showMaximized() } }
                    BotaoJanela { nomeIco: "fechar"; fecho: true; onClicado: { console.log("[documentos] fechar"); janela.close() } }
                }

                // "Ir para a pasta" (Ctrl+L / Ctrl+Shift+G): um campo por cima da barra
                Rectangle {
                    id: endereco
                    property bool editando: false
                    function editar() {
                        editando = true;
                        campoEndereco.text = janela.fmtCaminho(arquivos.caminho);
                        campoEndereco.forceActiveFocus();
                        campoEndereco.selectAll();
                    }
                    visible: editando
                    anchors.centerIn: parent
                    width: Math.min(560, parent.width - 120); height: 34
                    radius: 8
                    color: t.campo
                    border.width: 2; border.color: t.acentoAnel
                    z: 10
                    Text { id: irPara; x: 12; anchors.verticalCenter: parent.verticalCenter; text: "Ir para:"; color: t.texto3; font.pixelSize: 13 }
                    TextInput {
                        id: campoEndereco
                        anchors.left: irPara.right; anchors.leftMargin: 8; anchors.right: parent.right; anchors.rightMargin: 12
                        anchors.top: parent.top; anchors.bottom: parent.bottom
                        verticalAlignment: TextInput.AlignVCenter
                        color: t.texto; selectionColor: t.acento; selectedTextColor: t.acentoTexto
                        font.pixelSize: 13; font.family: t.letra
                        clip: true
                        onAccepted: { endereco.editando = false; arquivos.entrar(text) }
                        onActiveFocusChanged: if (!activeFocus) endereco.editando = false
                        Keys.onEscapePressed: { endereco.editando = false; focus = false }
                    }
                }
            }

            // ---- 2. abas (só aparecem com mais de uma, como no Finder) --------------------------------
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: separadores.count > 1 ? 30 : 0
                visible: separadores.count > 1
                color: t.abas
                Row {
                    id: linhaSeparadores
                    anchors.left: parent.left; anchors.right: maisAba.left
                    height: parent.height
                    Repeater {
                        model: separadores
                        delegate: Rectangle {
                            id: sep
                            required property int index
                            required property string titulo
                            required property string icone
                            readonly property bool atual: index === janela.sepAtual
                            width: linhaSeparadores.width / Math.max(1, separadores.count)
                            height: linhaSeparadores.height
                            color: atual ? t.abaAtiva : (ratoSep.containsMouse ? t.hover : "transparent")
                            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: t.linha }
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: t.linha; visible: !sep.atual }
                            MouseArea {
                                id: ratoSep
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                onClicked: (r) => { if (r.button === Qt.MiddleButton) janela.fecharSeparador(sep.index); else janela.irParaSeparador(sep.index) }
                            }
                            Rectangle {   // o × aparece à esquerda debaixo do rato
                                x: 6; anchors.verticalCenter: parent.verticalCenter
                                width: 18; height: 18; radius: 4
                                visible: ratoSep.containsMouse || ratoX.containsMouse
                                color: ratoX.containsMouse ? t.hover : "transparent"
                                IcoF { anchors.centerIn: parent; nome: "x"; lado: 11; cor: t.texto2 }
                                MouseArea { id: ratoX; anchors.fill: parent; hoverEnabled: true; onClicked: janela.fecharSeparador(sep.index) }
                            }
                            Row {
                                anchors.centerIn: parent
                                width: Math.min(implicitWidth, parent.width - 56)
                                spacing: 6
                                Image {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 14; height: 14; sourceSize: Qt.size(28, 28)
                                    source: sep.icone ? "image://icones/" + sep.icone : ""
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.min(implicitWidth, linhaSeparadores.width / Math.max(1, separadores.count) - 76)
                                    text: sep.titulo
                                    color: sep.atual ? t.texto : t.texto2; font.pixelSize: 12
                                    font.weight: sep.atual ? Font.DemiBold : Font.Normal
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }
                Rectangle {
                    id: maisAba
                    anchors.right: parent.right
                    width: 30; height: parent.height
                    color: ratoMais.containsMouse ? t.hover : "transparent"
                    Rectangle { width: 1; height: parent.height; color: t.linha }
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: t.linha }
                    IcoF { anchors.centerIn: parent; nome: "mais"; lado: 14; cor: t.texto2 }
                    MouseArea { id: ratoMais; anchors.fill: parent; hoverEnabled: true; onClicked: janela.novoSeparador("") }
                }
            }

            // ---- 3. conteúdo | pré-visualização ---------------------------------------------------------
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: t.fundo

                Item {
                    id: conteudo
                    anchors.left: parent.left; anchors.right: painelDir.left
                    anchors.top: parent.top; anchors.bottom: parent.bottom
                    clip: true

                    // páginas especiais (Início, Este computador, Rede, servidor)
                    Loader {
                        anchors.fill: parent
                        active: !janela.emPasta
                        visible: active
                        sourceComponent: arquivos.pagina === "inicio" ? paginaInicio
                                       : arquivos.pagina === "computador" ? paginaComputador
                                       : arquivos.pagina === "rede" ? paginaRede
                                       : arquivos.pagina === "servidor" ? paginaServidor : null
                    }

                    // a pasta: Ícones / Lista / Colunas / Galeria
                    Item {
                        id: vistaPasta
                        anchors.fill: parent
                        visible: janela.emPasta
                        focus: true

                        Keys.onPressed: (ev) => {
                            const n = janela.itensJs.length;
                            const atual = arquivos.selecao.length ? arquivos.selecao[arquivos.selecao.length - 1] : -1;
                            const v = janela.vista;
                            const colunasGrelha = v === "icones" ? Math.max(1, Math.floor(grelha.width / grelha.cellWidth)) : 1;
                            let novo = -1;
                            if (ev.key === Qt.Key_Space && !(ev.modifiers & (Qt.ControlModifier | Qt.AltModifier))) {
                                if (atual >= 0) rapida.abrirPara(atual); ev.accepted = true; return;
                            }
                            if (v === "colunas" && ev.key === Qt.Key_Left) {
                                const nome = arquivos.titulo;
                                if (vistaColunas.anteriores.length) { arquivos.subir(); arquivos.selecionarPorNome(nome); }
                                ev.accepted = true; return;
                            }
                            if (v === "colunas" && ev.key === Qt.Key_Right) {
                                if (janela.selecionado && janela.selecionado.pasta) { arquivos.abrir(atual); if (janela.itensJs.length) arquivos.selecionar(0, false); }
                                ev.accepted = true; return;
                            }
                            if (ev.key === Qt.Key_Down) {
                                if (ev.modifiers & Qt.ControlModifier) { if (arquivos.selecao.length === 1) janela.abrirItem(atual); ev.accepted = true; return; }
                                novo = v === "fita" ? Math.min(n - 1, atual + 1) : Math.min(n - 1, atual + colunasGrelha);
                            }
                            else if (ev.key === Qt.Key_Up) {
                                if (ev.modifiers & Qt.ControlModifier) { arquivos.subir(); ev.accepted = true; return; }
                                novo = v === "fita" ? Math.max(0, atual - 1) : Math.max(0, atual - colunasGrelha);
                            }
                            else if (ev.key === Qt.Key_Right && (v === "icones" || v === "fita")) novo = Math.min(n - 1, atual + 1);
                            else if (ev.key === Qt.Key_Left && (v === "icones" || v === "fita")) novo = Math.max(0, atual - 1);
                            else if (ev.key === Qt.Key_Home) novo = 0;
                            else if (ev.key === Qt.Key_End) novo = n - 1;
                            else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
                                // no Finder o Enter muda o nome; aqui fica como antes (abre) e o F2 muda o nome
                                if (arquivos.selecao.length === 1) janela.abrirItem(atual); ev.accepted = true; return;
                            }
                            else if (ev.key === Qt.Key_Delete || (ev.key === Qt.Key_Backspace && ev.modifiers & Qt.ControlModifier)) {
                                janela.apagar(ev.modifiers & Qt.ShiftModifier); ev.accepted = true; return;
                            }
                            else if (ev.key === Qt.Key_F2) { if (arquivos.selecao.length === 1) janela.renomearIndice = atual; ev.accepted = true; return; }
                            else if (ev.matches(StandardKey.Copy)) { arquivos.copiarSelecao(false); ev.accepted = true; return; }
                            else if (ev.matches(StandardKey.Cut)) { arquivos.copiarSelecao(true); ev.accepted = true; return; }
                            else if (ev.matches(StandardKey.Paste)) { arquivos.colar(); ev.accepted = true; return; }
                            else if (ev.matches(StandardKey.SelectAll)) { arquivos.selecionarTudo(); ev.accepted = true; return; }
                            else if (ev.text && ev.text.length === 1 && ev.text > " " && !(ev.modifiers & (Qt.ControlModifier | Qt.AltModifier))) {
                                // escrever salta para o primeiro nome com essa letra
                                const l = ev.text.toLowerCase();
                                for (let k = 1; k <= n; k++) { const j = (atual + k) % n; if (janela.itensJs[j].nome.toLowerCase().startsWith(l)) { novo = j; break; } }
                            }
                            if (novo >= 0 && n) {
                                if (ev.modifiers & Qt.ShiftModifier && janela.ancora >= 0) arquivos.selecionarIntervalo(janela.ancora, novo);
                                else { arquivos.selecionar(novo, false); janela.ancora = novo; }
                                janela.mostrarIndice(novo);
                                janela.mostrarDetalhesPainel();
                                if (rapida.visible) rapida.abrirPara(novo);
                                ev.accepted = true;
                            }
                        }

                        // largar ficheiros vindos de fora (ou de outro separador)
                        DropArea {
                            anchors.fill: parent
                            keys: ["text/uri-list"]
                            onDropped: (d) => {
                                if (!d.hasUrls) return;
                                arquivos.largarAqui(d.urls.map(u => u.toString()).join("\n"), d.source !== null && d.action === Qt.MoveAction);
                                d.acceptProposedAction();
                            }
                        }

                        // clique no vazio: tira a seleção; botão direito: menu do fundo
                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onPressed: (r) => {
                                vistaPasta.forceActiveFocus();
                                janela.renomearIndice = -1;
                                if (!(r.modifiers & Qt.ControlModifier)) arquivos.limparSelecao();
                                if (r.button === Qt.RightButton) menuFundo.popup();
                                janela.mostrarDetalhesPainel();
                            }
                        }

                        // ---- Lista: cabeçalho e linhas às riscas ----
                        Rectangle {
                            id: cabecalho
                            visible: janela.vista === "lista"
                            width: parent.width; height: visible ? 28 : 0
                            color: t.fundo
                            z: 2
                            Row {
                                x: 12 - lista.contentX; height: parent.height
                                Coluna { chave: "nome"; texto: "Nome"; ordem: "nome" }
                                Coluna { visible: arquivos.pagina === "pesquisa"; chave: "local"; texto: "Local"; ordem: "" }
                                Coluna { chave: "data"; texto: "Data de modificação"; ordem: "data" }
                                Coluna { chave: "tamanho"; texto: "Tamanho"; ordem: "tamanho"; direita: true }
                                Coluna { chave: "tipo"; texto: "Tipo"; ordem: "tipo" }
                            }
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: t.linha }
                        }

                        // as riscas continuam por baixo das linhas, até ao fim da janela (como no Finder)
                        Column {
                            visible: lista.visible
                            y: cabecalho.height - (lista.contentY - lista.originY) % 48
                            width: parent.width
                            Repeater {
                                model: lista.visible ? Math.ceil(vistaPasta.height / 48) + 2 : 0
                                delegate: Item {
                                    width: parent ? parent.width : 0; height: 48
                                    Rectangle { x: 8; y: 24; width: parent.width - 16; height: 24; radius: 5; color: t.faixa }
                                }
                            }
                        }

                        ListView {
                            id: lista
                            visible: janela.vista === "lista"
                            anchors.fill: parent; anchors.topMargin: cabecalho.height
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: visible ? janela.itensJs : []
                            ScrollBar.vertical: BarraRolar {}
                            ScrollBar.horizontal: BarraRolar {}
                            contentWidth: Math.max(width, 24 + janela.colunas.nome + janela.colunas.data + janela.colunas.tipo + janela.colunas.tamanho
                                                   + (arquivos.pagina === "pesquisa" ? janela.colunas.local : 0))
                            flickableDirection: Flickable.AutoFlickIfNeeded
                            delegate: LinhaDetalhes {}
                            footer: Item { height: 24 }
                        }

                        // ---- Ícones (e a página Galeria de fotos) ----
                        GridView {
                            id: grelha
                            visible: janela.vista === "icones"
                            anchors.fill: parent
                            anchors.leftMargin: 10; anchors.rightMargin: 10; anchors.topMargin: 10
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: visible ? janela.itensJs : []
                            readonly property bool fotos: arquivos.pagina === "galeria"
                            readonly property int lado: fotos ? 160 : janela.tamIcone
                            // as células repartem a largura toda (o Finder alinha os ícones à grelha)
                            readonly property int minimo: fotos ? 176 : Math.max(84, janela.tamIcone + 44)
                            cellWidth: Math.floor((width - 1) / Math.max(1, Math.floor((width - 1) / minimo)))
                            cellHeight: fotos ? 176 : lado + 58
                            ScrollBar.vertical: BarraRolar {}
                            delegate: CelulaIcone {}
                            WheelHandler {
                                acceptedModifiers: Qt.ControlModifier
                                onWheel: (ev) => janela.zoom(ev.angleDelta.y > 0 ? 8 : -8)
                            }
                            footer: Item { height: 30 }
                        }

                        // ---- Colunas (as pastas de cima, a pasta atual e a seguinte) ----
                        Item {
                            id: vistaColunas
                            anchors.fill: parent
                            visible: janela.vista === "colunas"
                            readonly property var anteriores: visible ? arquivos.migalhas.slice(0, -1).filter(m => !m.caminho.startsWith("carinae:")) : []
                            readonly property var filha: janela.selecionado && janela.selecionado.pasta ? janela.selecionado : null
                            readonly property var previa: janela.selecionado && !janela.selecionado.pasta ? janela.selecionado : null
                            ListView {
                                id: filaColunas
                                anchors.fill: parent
                                orientation: ListView.Horizontal
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                model: vistaColunas.visible ? vistaColunas.anteriores.length + 1 + (vistaColunas.filha || vistaColunas.previa ? 1 : 0) : 0
                                ScrollBar.horizontal: BarraRolar {}
                                onCountChanged: Qt.callLater(() => filaColunas.positionViewAtEnd())
                                delegate: Loader {
                                    id: col
                                    required property int index
                                    readonly property int k: index
                                    height: filaColunas.height
                                    sourceComponent: index < vistaColunas.anteriores.length ? colunaPasta
                                                   : index === vistaColunas.anteriores.length ? colunaAtual
                                                   : vistaColunas.filha ? colunaPasta : colunaPrevia
                                }
                            }
                        }

                        // ---- Galeria: a pré-visualização grande e a fita por baixo ----
                        Item {
                            id: vistaFita
                            anchors.fill: parent
                            visible: janela.vista === "fita"
                            readonly property int indiceAtual: arquivos.selecao.length ? arquivos.selecao[arquivos.selecao.length - 1] : (janela.itensJs.length ? 0 : -1)
                            readonly property var atual: indiceAtual >= 0 && indiceAtual < janela.itensJs.length ? janela.itensJs[indiceAtual] : null
                            Item {
                                id: palco
                                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: nomeFita.top
                                anchors.margins: 20
                                Image {
                                    id: fotoFita
                                    anchors.fill: parent
                                    visible: !!vistaFita.atual && vistaFita.atual.miniatura && status === Image.Ready
                                    source: vistaFita.visible && vistaFita.atual && vistaFita.atual.miniatura ? "image://miniaturas/" + encodeURIComponent(vistaFita.atual.caminho) : ""
                                    sourceSize: Qt.size(900, 900)
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                }
                                Image {
                                    anchors.centerIn: parent
                                    width: Math.min(200, parent.height); height: width
                                    visible: !fotoFita.visible && !!vistaFita.atual
                                    sourceSize: Qt.size(256, 256)
                                    source: vistaFita.atual ? "image://icones/" + vistaFita.atual.icone : ""
                                }
                                MouseArea { anchors.fill: parent; onDoubleClicked: if (vistaFita.indiceAtual >= 0) janela.abrirItem(vistaFita.indiceAtual) }
                            }
                            Column {
                                id: nomeFita
                                anchors.bottom: fita.top; anchors.bottomMargin: 10
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: parent.width - 40
                                spacing: 2
                                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle
                                       text: vistaFita.atual ? vistaFita.atual.nome : ""; color: t.texto; font.pixelSize: 14; font.weight: Font.DemiBold }
                                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                       text: vistaFita.atual ? [vistaFita.atual.tipo, vistaFita.atual.tamanho, vistaFita.atual.data].filter(x => !!x).join("  ·  ") : ""
                                       color: t.texto3; font.pixelSize: 12 }
                            }
                            ListView {
                                id: fita
                                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                anchors.bottomMargin: 8
                                height: 86
                                orientation: ListView.Horizontal
                                spacing: 4
                                leftMargin: 12; rightMargin: 12
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                model: vistaFita.visible ? janela.itensJs : []
                                ScrollBar.horizontal: BarraRolar {}
                                delegate: Rectangle {
                                    id: ft
                                    required property var modelData
                                    required property int index
                                    readonly property bool sel: ft.index === vistaFita.indiceAtual
                                    width: 72; height: 72; radius: 6
                                    y: 4
                                    color: sel ? t.selInativa : (rft.containsMouse ? t.hover : "transparent")
                                    border.width: sel ? 3 : 0; border.color: t.acento
                                    Image {
                                        id: mFt
                                        anchors.fill: parent; anchors.margins: 6
                                        visible: ft.modelData.miniatura && status === Image.Ready
                                        source: ft.modelData.miniatura ? "image://miniaturas/" + encodeURIComponent(ft.modelData.caminho) : ""
                                        sourceSize: Qt.size(128, 128)
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                    }
                                    Image {
                                        anchors.fill: parent; anchors.margins: 10
                                        visible: !mFt.visible
                                        sourceSize: Qt.size(104, 104)
                                        asynchronous: true
                                        source: "image://icones/" + ft.modelData.icone
                                    }
                                    MouseArea {
                                        id: rft
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        onPressed: (r) => {
                                            vistaPasta.forceActiveFocus();
                                            if (r.button === Qt.RightButton) { if (!janela.selecionadoEm(ft.index)) janela.clicar(ft.index, 0); menuItem.indice = ft.index; menuItem.popup(); return; }
                                            janela.clicar(ft.index, r.modifiers);
                                        }
                                        onDoubleClicked: janela.abrirItem(ft.index)
                                    }
                                }
                            }
                        }

                        // vazio / a procurar
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 90
                            visible: janela.itensJs.length === 0 && janela.vista !== "colunas"
                            text: arquivos.pagina === "pesquisa" ? (arquivos.dadosPagina.aProcurar ? "A procurar…" : "Nenhum item corresponde à pesquisa.")
                                : arquivos.pagina === "galeria" ? "A juntar as fotos e os vídeos…" : "Esta pasta está vazia."
                            color: t.texto3; font.pixelSize: 13
                        }
                    }
                }

                // pré-visualização à direita (Ctrl+Shift+P ou Alt+P)
                Rectangle {
                    id: painelDir
                    anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
                    width: janela.painelDetalhes ? 280 : 0
                    visible: width > 0
                    color: t.fundo
                    Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    Rectangle { width: 1; height: parent.height; color: t.linha }
                    PainelDetalhes { anchors.fill: parent; anchors.leftMargin: 1 }
                }
            }

            // ---- 4. barra de caminho -------------------------------------------------------------------
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 26
                color: t.fundo
                Rectangle { width: parent.width; height: 1; color: t.linha }
                Flickable {
                    anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                    contentWidth: linhaCaminho.width
                    contentX: Math.max(0, linhaCaminho.width - width)
                    clip: true
                    interactive: contentWidth > width
                    Row {
                        id: linhaCaminho
                        height: 26
                        spacing: 0
                        Repeater {
                            model: arquivos.migalhas
                            delegate: Row {
                                required property var modelData
                                required property int index
                                height: 26
                                IcoF { visible: index > 0; anchors.verticalCenter: parent.verticalCenter; nome: "chevD"; lado: 10; cor: t.texto3; espessura: 2 }
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: rowMig.implicitWidth + 10; height: 20; radius: 4
                                    color: ratoMig.containsMouse ? t.hover : "transparent"
                                    Row {
                                        id: rowMig
                                        anchors.centerIn: parent
                                        spacing: 4
                                        Image { anchors.verticalCenter: parent.verticalCenter; width: 14; height: 14; sourceSize: Qt.size(28, 28)
                                                source: modelData.icone ? "image://icones/" + modelData.icone : "" }
                                        Text { anchors.verticalCenter: parent.verticalCenter; text: modelData.nome; color: t.texto2; font.pixelSize: 11 }
                                    }
                                    MouseArea { id: ratoMig; anchors.fill: parent; hoverEnabled: true; onClicked: arquivos.entrar(modelData.caminho) }
                                    DropArea {
                                        anchors.fill: parent
                                        enabled: !modelData.caminho.startsWith("carinae:")
                                        keys: ["text/uri-list"]
                                        onDropped: (d) => { arquivos.largarPara(modelData.caminho, d.urls.map(u => u.toString()).join("\n"), d.source !== null); d.acceptProposedAction() }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ---- 5. barra de estado --------------------------------------------------------------------
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 22
                color: t.fundo
                bottomRightRadius: moldura.radius
                bottomLeftRadius: nav.visible ? 0 : moldura.radius
                Rectangle { width: parent.width; height: 1; color: t.linha }
                Text {
                    anchors.centerIn: parent
                    width: parent.width - 180
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: arquivos.infoSelecao ? arquivos.infoSelecao : (janela.emPasta ? arquivos.resumo : "")
                    color: t.texto3; font.pixelSize: 11
                }
                // tamanho dos ícones (zoom): clicar ou arrastar na régua; Ctrl+mais/menos; Ctrl+roda
                Row {
                    visible: janela.vista === "icones" && arquivos.pagina !== "galeria"
                    anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    IcoF { anchors.verticalCenter: parent.verticalCenter; nome: "icones"; lado: 10; cor: t.texto3
                           MouseArea { anchors.fill: parent; anchors.margins: -4; onClicked: janela.zoom(-16) } }
                    Item {
                        id: regua
                        anchors.verticalCenter: parent.verticalCenter
                        width: 80; height: 16
                        readonly property real frac: (janela.tamIcone - 24) / (160 - 24)
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: t.segFundo }
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 6 + regua.frac * (parent.width - 12); height: 4; radius: 2; color: t.acento }
                        Rectangle {
                            width: 13; height: 13; radius: 6.5
                            anchors.verticalCenter: parent.verticalCenter
                            x: regua.frac * (parent.width - width)
                            color: t.e ? Tema.c("#d8d8dc") : Tema.c("#ffffff"); border.width: 0.5; border.color: Tema.rgba(0, 0, 0, 0.3)
                        }
                        MouseArea {
                            anchors.fill: parent; anchors.margins: -4
                            preventStealing: true
                            function por(px) {
                                const f = Math.max(0, Math.min(1, (px - 4) / regua.width));
                                janela.tamIcone = Math.round((24 + f * (160 - 24)) / 4) * 4;
                            }
                            onPressed: (r) => por(r.x)
                            onPositionChanged: (r) => por(r.x)
                            onReleased: arquivos.definirTamIcone(janela.tamIcone)
                        }
                    }
                    IcoF { anchors.verticalCenter: parent.verticalCenter; nome: "icones"; lado: 14; cor: t.texto3
                           MouseArea { anchors.fill: parent; anchors.margins: -4; onClicked: janela.zoom(16) } }
                }
            }
        }

        // as bordas para redimensionar (a janela não tem moldura do sistema)
        Repeater {
            model: janela.maximizada ? [] : [
                { b: Qt.LeftEdge, x: 0, y: 8, w: 5, h: -16, c: Qt.SizeHorCursor },
                { b: Qt.RightEdge, x: -5, y: 8, w: 5, h: -16, c: Qt.SizeHorCursor },
                { b: Qt.TopEdge, x: 8, y: 0, w: -16, h: 4, c: Qt.SizeVerCursor },
                { b: Qt.BottomEdge, x: 8, y: -5, w: -16, h: 5, c: Qt.SizeVerCursor },
                { b: Qt.LeftEdge | Qt.TopEdge, x: 0, y: 0, w: 8, h: 8, c: Qt.SizeFDiagCursor },
                { b: Qt.RightEdge | Qt.BottomEdge, x: -8, y: -8, w: 8, h: 8, c: Qt.SizeFDiagCursor },
                { b: Qt.RightEdge | Qt.TopEdge, x: -8, y: 0, w: 8, h: 8, c: Qt.SizeBDiagCursor },
                { b: Qt.LeftEdge | Qt.BottomEdge, x: 0, y: -8, w: 8, h: 8, c: Qt.SizeBDiagCursor }
            ]
            delegate: MouseArea {
                required property var modelData
                x: modelData.x < 0 ? moldura.width + modelData.x : modelData.x
                y: modelData.y < 0 ? moldura.height + modelData.y : modelData.y
                width: modelData.w <= 0 ? moldura.width + modelData.w : modelData.w
                height: modelData.h <= 0 ? moldura.height + modelData.h : modelData.h
                cursorShape: modelData.c
                onPressed: janela.startSystemResize(modelData.b)
            }
        }
    }

    // ======================================================================================================
    // componentes
    // ======================================================================================================
    // os botões da janela: caixinhas claras, iguais às da Gravidade em todas as janelas do CarinaeOS
    // (minimizar —, maximizar □, repor ⧉, fechar ×; o fechar fica vermelho debaixo do rato)
    component BotaoJanela: Item {
        id: bj
        property string texto: ""
        property string nomeIco: ""
        property bool perigo: false
        property bool fecho: false
        signal clicado()
        width: 32; height: 34
        readonly property string tipo: (perigo || fecho || texto === "✕" || nomeIco === "fechar") ? "fechar"
                                     : (texto === "—" || nomeIco === "minimizar") ? "min"
                                     : (texto === "❐" || nomeIco === "restaurar") ? "repor" : "max"
        readonly property bool vermelho: tipo === "fechar" && (mbj.containsMouse || mbj.pressed)
        readonly property color tinta: vermelho ? Tema.c("#ffffff") : Tema.c("#1a1a1f")
        Rectangle {
            anchors.centerIn: parent
            width: 28; height: 20; radius: 5
            opacity: bj.Window.active || mbj.containsMouse ? 1 : 0.62
            border.width: 1
            border.color: Tema.rgba(0, 0, 0, 0.35)
            gradient: Gradient {
                GradientStop { position: 0; color: bj.vermelho ? (mbj.pressed ? Tema.c("#c73838") : Tema.c("#ed5454"))
                                                              : mbj.pressed ? Tema.c("#cccccc") : mbj.containsMouse ? Tema.c("#ffffff") : Tema.c("#f7f7f7") }
                GradientStop { position: 1; color: bj.vermelho ? (mbj.pressed ? Tema.c("#9e292e") : Tema.c("#cc292e"))
                                                              : mbj.pressed ? Tema.c("#b3b3b3") : mbj.containsMouse ? Tema.c("#e6e6e6") : Tema.c("#d6d6d8") }
            }
            Rectangle { visible: bj.tipo === "min"; anchors.centerIn: parent; width: 10; height: 1.5; radius: 0.75; color: bj.tinta }
            Rectangle { visible: bj.tipo === "max"; anchors.centerIn: parent; width: 9; height: 9; color: "transparent"; border.width: 1.5; border.color: bj.tinta }
            Item {
                visible: bj.tipo === "repor"; anchors.centerIn: parent; width: 10; height: 10
                Rectangle { x: 2.5; y: 0; width: 7.5; height: 1.5; color: bj.tinta }
                Rectangle { x: 8.5; y: 0; width: 1.5; height: 7.5; color: bj.tinta }
                Rectangle { x: 0; y: 2.5; width: 7.5; height: 7.5; color: "transparent"; border.width: 1.5; border.color: bj.tinta }
            }
            Item {
                visible: bj.tipo === "fechar"; anchors.centerIn: parent; width: 12; height: 12
                Rectangle { anchors.centerIn: parent; width: 12; height: 1.6; radius: 0.8; rotation: 45; antialiasing: true; color: bj.tinta }
                Rectangle { anchors.centerIn: parent; width: 12; height: 1.6; radius: 0.8; rotation: -45; antialiasing: true; color: bj.tinta }
            }
        }
        MouseArea { id: mbj; anchors.fill: parent; hoverEnabled: true; onClicked: bj.clicado() }
    }

    // ícones de linha do aspeto Finder (desenhados aqui; símbolos nossos, não os da Apple)
    component IcoF: Image {
        id: icof
        property string nome: ""
        property color cor: t.texto
        property real espessura: 1.6
        property int lado: 16
        width: lado; height: lado
        sourceSize: Qt.size(lado * 2, lado * 2)
        smooth: true
        readonly property var caminhos: ({
            "relogio": "M12 20.5a8.5 8.5 0 1 0 0-17 8.5 8.5 0 0 0 0 17zM12 7.5V12l3 2",
            "fotos": "M4 6.5A2.5 2.5 0 0 1 6.5 4h11A2.5 2.5 0 0 1 20 6.5v11a2.5 2.5 0 0 1-2.5 2.5h-11A2.5 2.5 0 0 1 4 17.5zM4 16l4.5-4.5 4 4 2.5-2.5L20 18M15.5 9a.5.5 0 1 1-1 0 .5.5 0 0 1 1 0z",
            "ecra": "M3.5 5h17v11.5h-17zM9 20h6M12 16.5V20",
            "transferir": "M12 20.5a8.5 8.5 0 1 0 0-17 8.5 8.5 0 0 0 0 17zM12 7.5v8.5M8.5 12.5 12 16l3.5-3.5",
            "documento": "M14 3.5H7.5A1.5 1.5 0 0 0 6 5v14a1.5 1.5 0 0 0 1.5 1.5h9A1.5 1.5 0 0 0 18 19V7.5zM14 3.5v4h4M9 12h6M9 15.5h6",
            "imagem": "M4 5h16v14H4zM4 15.5l4-4 3.5 3.5 2.5-2.5 6 6M15.5 9a.5.5 0 1 1-1 0 .5.5 0 0 1 1 0z",
            "musica": "M9 17.5V6l10-2v11.5M9 17.5a2.5 2.5 0 1 1-5 0 2.5 2.5 0 0 1 5 0zM19 15.5a2.5 2.5 0 1 1-5 0 2.5 2.5 0 0 1 5 0z",
            "filme": "M4 5h16v14H4zM8 5v14M16 5v14M4 9.5h4M4 14.5h4M16 9.5h4M16 14.5h4",
            "lixo": "M5 7h14M10 7V4.5h4V7M6.5 7l1 13h9l1-13M10 11v5.5M14 11v5.5",
            "computador": "M5 5.5h14a1 1 0 0 1 1 1V15H4V6.5a1 1 0 0 1 1-1zM2.5 18.5h19",
            "globo": "M12 20.5a8.5 8.5 0 1 0 0-17 8.5 8.5 0 0 0 0 17zM3.5 12h17M12 3.5c2.3 2.4 3.5 5.2 3.5 8.5s-1.2 6.1-3.5 8.5c-2.3-2.4-3.5-5.2-3.5-8.5s1.2-6.1 3.5-8.5z",
            "servidor": "M4.5 4.5h15v6h-15zM4.5 13.5h15v6h-15zM8 7.5h.01M8 16.5h.01",
            "disco": "M3.5 13.5 6 6h12l2.5 7.5V18a1 1 0 0 1-1 1h-15a1 1 0 0 1-1-1zM3.5 13.5h17M16.5 16.2h.01",
            "pasta": "M3.5 7V6a1.5 1.5 0 0 1 1.5-1.5h4l2 2h8A1.5 1.5 0 0 1 20.5 8v10a1.5 1.5 0 0 1-1.5 1.5H5A1.5 1.5 0 0 1 3.5 18z",
            "novaPasta": "M3.5 7V6a1.5 1.5 0 0 1 1.5-1.5h4l2 2h8A1.5 1.5 0 0 1 20.5 8v10a1.5 1.5 0 0 1-1.5 1.5H5A1.5 1.5 0 0 1 3.5 18zM12 10v6M9 13h6",
            "cadeado": "M7.5 11V8a4.5 4.5 0 0 1 9 0v3M6 11h12v9.5H6z",
            "casa": "M4 11.5 12 4.5l8 7M6.5 9.5V19.5h11V9.5M10 19.5v-5h4v5",
            "chevE": "M14.5 5.5 8 12l6.5 6.5",
            "chevD": "M9.5 5.5 16 12l-6.5 6.5",
            "chevBaixo": "M6 9.5l6 6 6-6",
            "chevCima": "M6 14.5l6-6 6 6",
            "lateral": "M4 5h16v14H4zM9.5 5v14M5.8 8.5h1.9M5.8 11h1.9",
            "icones": "M4.5 4.5h6v6h-6zM13.5 4.5h6v6h-6zM4.5 13.5h6v6h-6zM13.5 13.5h6v6h-6z",
            "lista": "M4.5 6h.01M4.5 12h.01M4.5 18h.01M8.5 6h11M8.5 12h11M8.5 18h11",
            "colunas": "M3.5 5h17v14h-17zM9.2 5v14M14.8 5v14",
            "galeria": "M3.5 4.5h17v10h-17zM3.5 18.5h3M8.5 18.5h3M13.5 18.5h3M18.5 18.5h2",
            "acoes": "M12 20.5a8.5 8.5 0 1 0 0-17 8.5 8.5 0 0 0 0 17zM8.6 12a.6.6 0 1 1-1.2 0 .6.6 0 0 1 1.2 0zM12.6 12a.6.6 0 1 1-1.2 0 .6.6 0 0 1 1.2 0zM16.6 12a.6.6 0 1 1-1.2 0 .6.6 0 0 1 1.2 0z",
            "etiqueta": "M3.5 12.2V4.5a1 1 0 0 1 1-1h7.7l8.3 8.3-8.7 8.7zM8.5 8a.5.5 0 1 1-1 0 .5.5 0 0 1 1 0z",
            "pesquisa": "M10.5 17a6.5 6.5 0 1 0 0-13 6.5 6.5 0 0 0 0 13zM15.3 15.3l4.7 4.7",
            "mais": "M12 5v14M5 12h14",
            "ordenar": "M4.5 4.5h6v6h-6zM13.5 4.5h6v6h-6zM4.5 13.5h6v6h-6zM13.5 13.5h6v6h-6z",
            "x": "M7 7l10 10M17 7 7 17",
            "ejetar": "M12 5l7 8H5zM5 18.5h14",
            "partilhar": "M12 15V3.5M8 7.5l4-4 4 4M7 10.5H5.5v10h13v-10H17",
            "cortar": "M7.5 19.5a2.5 2.5 0 1 0 0-5 2.5 2.5 0 0 0 0 5zM16.5 19.5a2.5 2.5 0 1 0 0-5 2.5 2.5 0 0 0 0 5zM9.3 15.3L17 4.5M14.7 15.3L7 4.5",
            "copiar": "M9.5 8h8a1.5 1.5 0 0 1 1.5 1.5v9a1.5 1.5 0 0 1-1.5 1.5h-8A1.5 1.5 0 0 1 8 18.5v-9A1.5 1.5 0 0 1 9.5 8zM5 16V5.5A1.5 1.5 0 0 1 6.5 4H15",
            "colar": "M9 3.5h6a1 1 0 0 1 1 1V6H8V4.5a1 1 0 0 1 1-1zM8 5H6.5A1.5 1.5 0 0 0 5 6.5v12A1.5 1.5 0 0 0 6.5 20h11a1.5 1.5 0 0 0 1.5-1.5v-12A1.5 1.5 0 0 0 17.5 5H16",
            "renomear": "M4.5 19.5h4l10.3-10.3a2 2 0 0 0 0-2.8l-1.2-1.2a2 2 0 0 0-2.8 0L4.5 15.5zM13.5 6.5l4 4"
        })
        source: {
            const d = caminhos[nome];
            if (!d) return "";
            const svg = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='" + cor
                      + "' stroke-width='" + espessura + "' stroke-linecap='round' stroke-linejoin='round'><path d='" + d + "'/></svg>";
            return "data:image/svg+xml;utf8," + encodeURIComponent(svg);
        }
    }

    // botão da barra de ferramentas (ícone, com setinha opcional)
    component BotaoIco: Rectangle {
        id: bi
        property string nomeIco
        property bool ativo: true
        property bool marcado: false
        property bool seta: false
        property string dica: ""
        property int lado: 30
        property int ladoIco: 17
        property color corIco: t.texto2
        signal clicado()
        Layout.preferredWidth: width; Layout.preferredHeight: lado
        width: seta ? lado + 12 : lado; height: lado; radius: 6
        color: !ativo ? "transparent" : rbi.pressed ? t.carregado : (rbi.containsMouse || marcado) ? t.hover : "transparent"
        opacity: ativo ? 1 : 0.35
        Row {
            anchors.centerIn: parent
            spacing: 2
            IcoF { anchors.verticalCenter: parent.verticalCenter; nome: bi.nomeIco; lado: bi.ladoIco; cor: bi.corIco }
            IcoF { visible: bi.seta; anchors.verticalCenter: parent.verticalCenter; nome: "chevBaixo"; lado: 9; cor: t.texto3; espessura: 2.4 }
        }
        MouseArea { id: rbi; anchors.fill: parent; hoverEnabled: true; enabled: bi.ativo
                    onClicked: { console.log("[documentos] botão", bi.nomeIco); bi.clicado() } }
        DicaW { visible: rbi.containsMouse && bi.dica !== ""; text: bi.dica }
    }

    // botão de texto (usado nas páginas Início/Rede e nos diálogos)
    component BotaoTexto: Rectangle {
        id: bt
        property string nomeIco
        property string texto
        property bool seta: false
        property bool ativo: true
        property bool marcado: false
        property color corIco: t.texto
        signal clicado()
        Layout.preferredHeight: 30
        width: linhaBt.implicitWidth + 20; height: 30
        Layout.preferredWidth: width
        radius: 6
        color: !ativo ? "transparent" : rbt.pressed ? t.carregado : (rbt.containsMouse || marcado) ? t.hover : "transparent"
        opacity: ativo ? 1 : 0.38
        Row {
            id: linhaBt
            anchors.centerIn: parent
            spacing: 8
            Ico { anchors.verticalCenter: parent.verticalCenter; nome: bt.nomeIco; lado: 16; cor: bt.corIco }
            Text { anchors.verticalCenter: parent.verticalCenter; text: bt.texto; color: t.texto; font.pixelSize: 13 }
            Ico { visible: bt.seta; anchors.verticalCenter: parent.verticalCenter; nome: "setaBaixo"; lado: 11; cor: t.texto2 }
        }
        MouseArea { id: rbt; anchors.fill: parent; hoverEnabled: true; enabled: bt.ativo; onClicked: bt.clicado() }
    }

    component DicaW: ToolTip {
        id: dicaw
        delay: 700
        contentItem: Text { text: dicaw.text; color: t.texto; font.pixelSize: 12; font.family: t.letra }
        background: Rectangle { radius: 5; color: t.menu; border.width: 0.5; border.color: t.menuBorda }
    }

    component Divisor: Rectangle {
        Layout.preferredWidth: 1; Layout.preferredHeight: 20
        Layout.leftMargin: 6; Layout.rightMargin: 6
        color: t.linha
    }

    // barra de rolagem fina, que alarga debaixo do rato
    component BarraRolar: ScrollBar {
        id: br
        policy: ScrollBar.AsNeeded
        hoverEnabled: true
        padding: 3
        minimumSize: 0.06
        contentItem: Rectangle {
            implicitWidth: br.hovered || br.pressed ? 8 : 5
            implicitHeight: br.hovered || br.pressed ? 8 : 5
            radius: 4
            color: t.e ? Tema.rgba(1, 1, 1, br.pressed ? 0.6 : 0.4) : Tema.rgba(0, 0, 0, br.pressed ? 0.55 : 0.35)
            opacity: br.size >= 1 ? 0 : (br.active || br.hovered ? 1 : 0)
            Behavior on opacity { NumberAnimation { duration: 250 } }
            Behavior on implicitWidth { NumberAnimation { duration: 120 } }
        }
        background: Rectangle {
            implicitWidth: 14; implicitHeight: 14
            color: t.e ? Tema.rgba(1, 1, 1, 0.04) : Tema.rgba(0, 0, 0, 0.03)
            opacity: (br.hovered || br.pressed) && br.size < 1 ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }
    }

    // uma coluna do cabeçalho da Lista (clique ordena; a borda direita muda a largura)
    component Coluna: Item {
        id: col
        property string chave
        property string texto
        property string ordem
        property bool direita: false
        readonly property bool ativa: ordem !== "" && arquivos.ordem === ordem
        width: visible ? janela.colunas[chave] : 0
        height: parent.height
        Rectangle { anchors.fill: parent; color: rcol.pressed ? t.hover : "transparent" }
        Text {
            id: txtCol
            anchors.verticalCenter: parent.verticalCenter
            x: col.direita ? parent.width - width - 22 : 8
            text: col.texto; color: col.ativa ? t.texto : t.texto2
            font.pixelSize: 11; font.weight: col.ativa ? Font.DemiBold : Font.Normal
        }
        IcoF {
            visible: col.ativa
            anchors.verticalCenter: parent.verticalCenter
            x: col.direita ? parent.width - 18 : Math.min(parent.width - 18, txtCol.x + txtCol.width + 6)
            nome: arquivos.crescente ? "chevCima" : "chevBaixo"; lado: 10; cor: t.texto3; espessura: 2.2
        }
        MouseArea { id: rcol; anchors.fill: parent; enabled: col.ordem !== ""; onClicked: arquivos.ordenar(col.ordem) }
        Rectangle { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: 1; height: 14; color: t.linha }
        MouseArea {
            anchors.right: parent.right; anchors.rightMargin: -3; width: 7; height: parent.height
            cursorShape: Qt.SizeHorCursor
            property real x0
            onPressed: (r) => x0 = r.x
            onPositionChanged: (r) => {
                const c = Object.assign({}, janela.colunas);
                c[col.chave] = Math.max(60, c[col.chave] + r.x - x0);
                janela.colunas = c;
            }
        }
    }

    // uma linha da barra lateral: título de secção (Favoritos, Locais, Etiquetas) ou um lugar
    component LinhaNav: Item {
        id: ln
        required property var modelData
        required property int index
        readonly property bool titulo: !!modelData.cabecalho
        readonly property bool atual: !titulo && !!modelData.caminho && modelData.caminho === arquivos.caminho
        readonly property string corEtq: modelData.etiqueta && modelData.icone ? "#" + modelData.icone.split(":")[1] : ""
        width: ListView.view.width
        height: titulo ? (index === 0 ? 26 : 34) : 28

        // título da secção: clicar esconde/mostra (a setinha aparece debaixo do rato)
        Item {
            visible: ln.titulo
            anchors.fill: parent
            Text {
                x: 18; anchors.bottom: parent.bottom; anchors.bottomMargin: 6
                text: ln.modelData.cabecalho || ""
                color: t.texto3; font.pixelSize: 11; font.weight: Font.DemiBold
            }
            IcoF {
                anchors.right: parent.right; anchors.rightMargin: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 6
                visible: rtit.containsMouse
                nome: janela.secoesFechadas[ln.modelData.secao] ? "chevD" : "chevBaixo"; lado: 11; cor: t.texto3; espessura: 2.2
            }
            MouseArea {
                id: rtit
                anchors.fill: parent
                hoverEnabled: true
                onClicked: { const s = Object.assign({}, janela.secoesFechadas); s[ln.modelData.secao] = !s[ln.modelData.secao]; janela.secoesFechadas = s }
            }
        }

        Rectangle {
            visible: !ln.titulo
            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; anchors.topMargin: 1; anchors.bottomMargin: 1
            radius: 6
            color: ln.atual || largarNav.containsDrag ? t.navSel : rln.containsMouse ? t.hover : "transparent"
            border.width: largarNav.containsDrag ? 2 : 0; border.color: t.acento
        }
        DropArea {
            id: largarNav
            anchors.fill: parent
            enabled: !ln.titulo && !!ln.modelData.caminho && !ln.modelData.caminho.startsWith("carinae:")
            keys: ["text/uri-list"]
            onDropped: (d) => { arquivos.largarPara(ln.modelData.caminho, d.urls.map(u => u.toString()).join("\n"), d.source !== null); d.acceptProposedAction() }
        }
        // o símbolo: de linha, na cor de acento (as etiquetas são uma bolinha da cor delas)
        IcoF {
            id: icNav
            visible: !ln.titulo && !ln.corEtq
            x: 20; anchors.verticalCenter: parent.verticalCenter
            nome: janela.glifo(ln.modelData); lado: 17
            cor: t.acento
            opacity: ln.modelData.rede && !ln.modelData.ligado ? 0.5 : 1
        }
        Rectangle {
            visible: !ln.titulo && !!ln.corEtq
            x: 23; anchors.verticalCenter: parent.verticalCenter
            width: 11; height: 11; radius: 5.5
            color: ln.corEtq || "transparent"
            border.width: 0.5; border.color: Tema.rgba(0, 0, 0, 0.2)
        }
        Text {
            visible: !ln.titulo
            anchors.left: parent.left; anchors.leftMargin: 46
            anchors.right: parent.right; anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            text: ln.modelData.nome || ""
            color: ln.modelData.rede && !ln.modelData.ligado ? t.texto3 : t.texto
            font.pixelSize: 13
            elide: Text.ElideRight
        }
        MouseArea {
            id: rln
            anchors.fill: parent
            enabled: !ln.titulo
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: (r) => {
                const m = ln.modelData;
                if (r.button === Qt.RightButton) { menuNav.alvo = m; menuNav.popup(); return; }
                if (r.button === Qt.MiddleButton && m.caminho) { janela.novoSeparador(m.caminho); return; }
                if (m.cofre) arquivos.abrirCofre();
                else if (m.rede && !m.ligado) arquivos.ligarRede(m.redeIndice);
                else if (m.caminho) arquivos.entrar(m.caminho);
            }
        }
    }

    // uma linha da vista Lista
    component LinhaDetalhes: Item {
        id: ld
        required property var modelData
        required property int index
        readonly property bool sel: janela.selecionadoEm(index)
        readonly property bool forte: sel && janela.focoNaVista
        width: ListView.view.contentWidth
        height: 24
        Rectangle {
            x: 8; width: parent.width - 16; height: parent.height
            radius: 5
            color: ld.sel ? (ld.forte ? t.acento : t.selInativa) : (largar.containsDrag || rld.containsMouse ? t.hover : "transparent")
            border.width: largar.containsDrag ? 2 : 0; border.color: t.acento
        }
        Row {
            x: 12; height: parent.height
            Item {
                width: janela.colunas.nome; height: parent.height
                Image {
                    id: icLd
                    x: 6; anchors.verticalCenter: parent.verticalCenter
                    width: 16; height: 16; sourceSize: Qt.size(32, 32)
                    asynchronous: true
                    source: "image://icones/" + ld.modelData.icone
                    opacity: ld.modelData.nome.startsWith(".") ? 0.55 : 1
                }
                Image {
                    visible: ld.modelData.trancado
                    anchors.right: icLd.right; anchors.bottom: icLd.bottom; anchors.margins: -3
                    width: 10; height: 10; source: "image://icones/cadeado"
                }
                Text {
                    id: nomeLd
                    visible: janela.renomearIndice !== ld.index
                    anchors.left: icLd.right; anchors.leftMargin: 7; anchors.right: bolasLd.left; anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    text: ld.modelData.nome
                    color: ld.forte ? t.acentoTexto : t.texto; font.pixelSize: 13
                    elide: Text.ElideMiddle
                }
                Etiquetas { id: bolasLd; anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                            lista: ld.modelData.etiquetas || [] }
                CampoRenomear {
                    visible: janela.renomearIndice === ld.index
                    anchors.left: icLd.right; anchors.leftMargin: 4; anchors.right: parent.right; anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    indice: ld.index; nomeOriginal: ld.modelData.nome
                }
            }
            CelulaTexto { visible: arquivos.pagina === "pesquisa"; largura: janela.colunas.local; texto: ld.modelData.local || ""; forte: ld.forte }
            CelulaTexto { largura: janela.colunas.data; texto: ld.modelData.data; forte: ld.forte }
            CelulaTexto { largura: janela.colunas.tamanho; texto: ld.modelData.tamanho || "--"; direita: true; forte: ld.forte }
            CelulaTexto { largura: janela.colunas.tipo; texto: ld.modelData.tipo; forte: ld.forte }
        }
        DropArea {
            id: largar
            anchors.fill: parent
            enabled: ld.modelData.pasta
            keys: ["text/uri-list"]
            onDropped: (d) => { arquivos.largarEm(ld.index, d.urls.map(u => u.toString()).join("\n"), d.source !== null); d.acceptProposedAction() }
        }
        MouseArea {
            id: rld
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            property point inicio
            property bool arrastou: false
            onPressed: (r) => {
                vistaPasta.forceActiveFocus();
                inicio = Qt.point(r.x, r.y); arrastou = false;
                if (r.button === Qt.RightButton) {
                    if (!ld.sel) janela.clicar(ld.index, 0);
                    menuItem.indice = ld.index; menuItem.popup(); return;
                }
                if (!ld.sel || r.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) janela.clicar(ld.index, r.modifiers);
            }
            onReleased: (r) => { if (!arrastou && r.button === Qt.LeftButton && !(r.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) && arquivos.selecao.length > 1) janela.clicar(ld.index, 0) }
            onPositionChanged: (r) => {
                if (pressed && !arrastou && Math.abs(r.x - inicio.x) + Math.abs(r.y - inicio.y) > 12) {
                    arrastou = true;
                    arrasto.comecar(ld.modelData.icone);
                }
            }
            onDoubleClicked: (r) => { if (r.button === Qt.LeftButton) janela.abrirItem(ld.index) }
        }
    }

    component CelulaTexto: Item {
        property real largura
        property string texto
        property bool direita: false
        property bool forte: false
        width: visible ? largura : 0; height: parent.height
        Text {
            anchors.left: parent.left; anchors.leftMargin: 8; anchors.right: parent.right; anchors.rightMargin: 22
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: parent.direita ? Text.AlignRight : Text.AlignLeft
            text: parent.texto; color: parent.forte ? t.acentoTexto : t.texto3; font.pixelSize: 13
            elide: Text.ElideRight
        }
    }

    // as bolinhas das etiquetas de um item
    component Etiquetas: Row {
        property var lista: []
        spacing: -3
        Repeater {
            model: parent.lista
            delegate: Rectangle {
                required property var modelData
                width: 10; height: 10; radius: 5
                color: modelData && modelData.icone && modelData.icone.startsWith("etq:") ? "#" + modelData.icone.split(":")[1] : Tema.c("#95a5a6")
                border.width: 1; border.color: t.fundo
            }
        }
    }

    // célula da vista Ícones (e da página Galeria): fundo cinzento atrás do ícone, nome numa pílula azul
    component CelulaIcone: Item {
        id: ci
        required property var modelData
        required property int index
        readonly property bool sel: janela.selecionadoEm(index)
        readonly property bool forte: sel && janela.focoNaVista
        readonly property bool fotos: arquivos.pagina === "galeria"
        width: GridView.view.cellWidth; height: GridView.view.cellHeight
        Rectangle {   // o realce do ícone
            anchors.horizontalCenter: caixa.horizontalCenter; anchors.verticalCenter: caixa.verticalCenter
            width: caixa.width + 12; height: caixa.height + 12
            radius: 7
            color: ci.sel || largarC.containsDrag ? t.selIcone : rci.containsMouse ? t.hover : "transparent"
            border.width: largarC.containsDrag ? 2 : 0; border.color: t.acento
        }
        Item {
            id: caixa
            anchors.horizontalCenter: parent.horizontalCenter
            y: 8
            width: grelha.lado; height: grelha.lado
            Image {
                id: miniatura
                anchors.fill: parent
                visible: ci.modelData.miniatura && status === Image.Ready
                source: ci.modelData.miniatura ? "image://miniaturas/" + encodeURIComponent(ci.modelData.caminho) : ""
                sourceSize: Qt.size(220, 220)
                fillMode: ci.fotos ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                asynchronous: true
                cache: true
            }
            Rectangle {   // moldura branca das fotos (como as miniaturas do Finder)
                visible: miniatura.visible && !ci.fotos
                x: (parent.width - miniatura.paintedWidth) / 2 - 2; y: (parent.height - miniatura.paintedHeight) / 2 - 2
                width: miniatura.paintedWidth + 4; height: miniatura.paintedHeight + 4
                color: "transparent"; border.width: 2; border.color: t.e ? Tema.c("#3a3a3c") : Tema.c("#ffffff")
                Rectangle { anchors.fill: parent; anchors.margins: -1; color: "transparent"; border.width: 1; border.color: Tema.rgba(0, 0, 0, 0.15) }
            }
            Image {
                anchors.fill: parent
                visible: !miniatura.visible
                sourceSize: Qt.size(192, 192)
                asynchronous: true
                source: "image://icones/" + ci.modelData.icone
                opacity: ci.modelData.nome.startsWith(".") ? 0.55 : 1
            }
            Image {
                visible: ci.modelData.trancado
                anchors.right: parent.right; anchors.bottom: parent.bottom
                width: parent.width / 3; height: width; source: "image://icones/cadeado"
            }
            Rectangle {   // vídeo: o "play" por cima
                visible: ci.modelData.video && miniatura.visible
                anchors.centerIn: parent; width: 28; height: 28; radius: 14; color: Tema.rgba(0, 0, 0, 0.55)
                Ico { anchors.centerIn: parent; nome: "avancar"; lado: 14; cor: Tema.c("#ffffff") }
            }
        }
        // o nome: em duas linhas no máximo, numa pílula azul quando selecionado
        Rectangle {
            visible: !ci.fotos && janela.renomearIndice !== ci.index
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: caixa.bottom; anchors.topMargin: 9
            width: Math.min(parent.width - 8, nomeCi.contentWidth + 10); height: nomeCi.contentHeight + 3
            radius: 4
            color: ci.sel ? (ci.forte ? t.acento : t.selInativa) : rci.containsMouse ? t.hover : "transparent"
            Text {
                id: nomeCi
                anchors.centerIn: parent
                width: ci.width - 18
                horizontalAlignment: Text.AlignHCenter
                text: ci.modelData.nome
                color: ci.forte ? t.acentoTexto : t.texto; font.pixelSize: 12
                wrapMode: Text.WrapAnywhere; maximumLineCount: ci.sel ? 4 : 2; elide: Text.ElideMiddle
            }
        }
        Etiquetas {
            visible: !ci.fotos
            anchors.top: caixa.bottom; anchors.topMargin: -2; anchors.right: caixa.right
            lista: ci.modelData.etiquetas || []
        }
        CampoRenomear {
            visible: janela.renomearIndice === ci.index
            anchors.top: caixa.bottom; anchors.topMargin: 6
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 8
            indice: ci.index; nomeOriginal: ci.modelData.nome
        }
        DropArea {
            id: largarC
            anchors.fill: parent
            enabled: ci.modelData.pasta
            keys: ["text/uri-list"]
            onDropped: (d) => { arquivos.largarEm(ci.index, d.urls.map(u => u.toString()).join("\n"), d.source !== null); d.acceptProposedAction() }
        }
        MouseArea {
            id: rci
            anchors.fill: parent; anchors.margins: 3
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            property point inicio
            property bool arrastou: false
            onPressed: (r) => {
                vistaPasta.forceActiveFocus();
                inicio = Qt.point(r.x, r.y); arrastou = false;
                if (r.button === Qt.RightButton) {
                    if (!ci.sel) janela.clicar(ci.index, 0);
                    menuItem.indice = ci.index; menuItem.popup(); return;
                }
                if (!ci.sel || r.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) janela.clicar(ci.index, r.modifiers);
            }
            onReleased: (r) => { if (!arrastou && r.button === Qt.LeftButton && !(r.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) && arquivos.selecao.length > 1) janela.clicar(ci.index, 0) }
            onPositionChanged: (r) => {
                if (pressed && !arrastou && Math.abs(r.x - inicio.x) + Math.abs(r.y - inicio.y) > 12) {
                    arrastou = true;
                    arrasto.comecar(ci.modelData.icone);
                }
            }
            onDoubleClicked: (r) => { if (r.button === Qt.LeftButton) janela.abrirItem(ci.index) }
        }
    }

    // ---- vista Colunas -------------------------------------------------------------------------------
    // uma linha de uma coluna
    component LinhaColuna: Item {
        id: lc
        property var dados: ({})
        property bool marcado: false       // é a pasta aberta na coluna seguinte
        property bool forte: false
        property bool renomear: false
        property int indice: -1
        signal premido(var r)
        signal duplo()
        width: ListView.view ? ListView.view.width : 200
        height: 24
        Rectangle {
            x: 6; width: parent.width - 12; height: parent.height; radius: 5
            color: lc.marcado ? (lc.forte ? t.acento : t.selInativa) : (largarLc.containsDrag || rlc.containsMouse ? t.hover : "transparent")
            border.width: largarLc.containsDrag ? 2 : 0; border.color: t.acento
        }
        Image {
            id: icLc
            x: 14; anchors.verticalCenter: parent.verticalCenter
            width: 16; height: 16; sourceSize: Qt.size(32, 32)
            asynchronous: true
            source: lc.dados.icone ? "image://icones/" + lc.dados.icone : ""
        }
        Text {
            visible: !lc.renomear
            anchors.left: icLc.right; anchors.leftMargin: 7; anchors.right: setaLc.left; anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            text: lc.dados.nome || ""
            color: lc.marcado && lc.forte ? t.acentoTexto : t.texto; font.pixelSize: 13
            elide: Text.ElideMiddle
        }
        CampoRenomear {
            visible: lc.renomear
            anchors.left: icLc.right; anchors.leftMargin: 4; anchors.right: parent.right; anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            indice: lc.indice; nomeOriginal: lc.dados.nome || ""
        }
        IcoF {
            id: setaLc
            anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
            visible: !!lc.dados.pasta
            nome: "chevD"; lado: 10; espessura: 2.4
            cor: lc.marcado && lc.forte ? t.acentoTexto : t.texto3
        }
        DropArea {
            id: largarLc
            anchors.fill: parent
            enabled: !!lc.dados.pasta
            keys: ["text/uri-list"]
            onDropped: (d) => { arquivos.largarPara(lc.dados.caminho, d.urls.map(u => u.toString()).join("\n"), d.source !== null); d.acceptProposedAction() }
        }
        MouseArea {
            id: rlc
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPressed: (r) => lc.premido(r)
            onDoubleClicked: (r) => { if (r.button === Qt.LeftButton) lc.duplo() }
        }
    }

    // coluna de uma pasta que não é a atual (as de cima, ou a pasta selecionada à direita)
    Component {
        id: colunaPasta
        Rectangle {
            id: cp
            readonly property int k: parent ? parent.k : 0
            readonly property bool filha: k > vistaColunas.anteriores.length
            readonly property string pasta: filha ? (vistaColunas.filha ? vistaColunas.filha.caminho : "") : (vistaColunas.anteriores[k] ? vistaColunas.anteriores[k].caminho : "")
            readonly property string seguinte: filha ? "" : (k + 1 < vistaColunas.anteriores.length ? vistaColunas.anteriores[k + 1].caminho : arquivos.caminho)
            width: 230; height: parent ? parent.height : 0
            color: t.fundo
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: t.linha }
            ListView {
                anchors.fill: parent; anchors.topMargin: 4; anchors.rightMargin: 1
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: { arquivos.ocultos; arquivos.caminho; return cp.pasta ? arquivos.listarPasta(cp.pasta) : [] }
                ScrollBar.vertical: BarraRolar {}
                delegate: LinhaColuna {
                    required property var modelData
                    dados: modelData
                    marcado: !cp.filha && modelData.caminho === cp.seguinte
                    forte: false
                    onPremido: (r) => {
                        vistaPasta.forceActiveFocus();
                        // entra na pasta desta coluna e seleciona o item (assim o resto continua a funcionar)
                        const nome = modelData.nome;
                        arquivos.entrar(cp.pasta);
                        arquivos.selecionarPorNome(nome);
                        if (r.button === Qt.RightButton && arquivos.selecao.length === 1) { menuItem.indice = arquivos.selecao[0]; menuItem.popup(); }
                    }
                    onDuplo: if (!modelData.pasta && arquivos.selecao.length === 1) janela.abrirItem(arquivos.selecao[0])
                }
            }
            MouseArea {   // clicar no vazio da coluna: volta a essa pasta
                z: -1
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPressed: (r) => { vistaPasta.forceActiveFocus(); arquivos.entrar(cp.pasta); if (r.button === Qt.RightButton) menuFundo.popup() }
            }
        }
    }

    // a coluna da pasta atual: é a lista "a sério" (seleção, menus, arrastar, mudar o nome)
    Component {
        id: colunaAtual
        Rectangle {
            width: 250; height: parent ? parent.height : 0
            color: t.fundo
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: t.linha }
            ListView {
                id: listaCol
                anchors.fill: parent; anchors.topMargin: 4; anchors.rightMargin: 1
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: janela.itensJs
                ScrollBar.vertical: BarraRolar {}
                Connections {
                    target: janela
                    function onMostrarNaColuna(i) { listaCol.positionViewAtIndex(i, ListView.Contain) }
                }
                delegate: LinhaColuna {
                    id: lcA
                    required property var modelData
                    required property int index
                    dados: modelData
                    indice: index
                    marcado: janela.selecionadoEm(index)
                    forte: janela.focoNaVista
                    renomear: janela.renomearIndice === index
                    onPremido: (r) => {
                        vistaPasta.forceActiveFocus();
                        if (r.button === Qt.RightButton) {
                            if (!marcado) janela.clicar(index, 0);
                            menuItem.indice = index; menuItem.popup(); return;
                        }
                        janela.clicar(index, r.modifiers);
                    }
                    onDuplo: janela.abrirItem(index)
                }
            }
            MouseArea {
                z: -1
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPressed: (r) => { vistaPasta.forceActiveFocus(); arquivos.limparSelecao(); if (r.button === Qt.RightButton) menuFundo.popup() }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter; y: 40
                visible: janela.itensJs.length === 0
                text: "Vazia"; color: t.texto3; font.pixelSize: 12
            }
        }
    }

    // a última coluna quando se seleciona um ficheiro: a pré-visualização e os dados
    Component {
        id: colunaPrevia
        Item {
            readonly property var it: vistaColunas.previa || ({})
            width: Math.max(280, filaColunas.width - (vistaColunas.anteriores.length * 230 + 250))
            height: parent ? parent.height : 0
            Column {
                anchors.centerIn: parent
                width: Math.min(parent.width - 40, 320)
                spacing: 10
                Item {
                    width: parent.width; height: Math.min(260, width)
                    Image {
                        id: fotoPrev
                        anchors.fill: parent
                        visible: !!it.miniatura && status === Image.Ready
                        source: it.miniatura ? "image://miniaturas/" + encodeURIComponent(it.caminho) : ""
                        sourceSize: Qt.size(520, 520)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                    }
                    Image {
                        anchors.centerIn: parent
                        width: 128; height: 128; sourceSize: Qt.size(256, 256)
                        visible: !fotoPrev.visible
                        source: it.icone ? "image://icones/" + it.icone : ""
                    }
                }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WrapAnywhere
                       text: it.nome || ""; color: t.texto; font.pixelSize: 15; font.weight: Font.DemiBold }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter
                       text: [it.tipo, it.tamanho].filter(x => !!x).join(" — "); color: t.texto3; font.pixelSize: 12 }
                Rectangle { width: parent.width; height: 1; color: t.linha }
                Text { text: "Informações"; color: t.texto; font.pixelSize: 13; font.weight: Font.DemiBold }
                Row {
                    width: parent.width
                    Text { width: parent.width / 2; text: "Modificado"; color: t.texto3; font.pixelSize: 12 }
                    Text { width: parent.width / 2; horizontalAlignment: Text.AlignRight; text: it.data || ""; color: t.texto; font.pixelSize: 12 }
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: txtMaisInfo.implicitWidth + 24; height: 26; radius: 6
                    color: rMaisInfo.containsMouse ? t.hover : t.segFundo
                    Text { id: txtMaisInfo; anchors.centerIn: parent; text: "Mais…"; color: t.texto; font.pixelSize: 12 }
                    MouseArea { id: rMaisInfo; anchors.fill: parent; hoverEnabled: true
                                onClicked: propriedades.abrirPara(arquivos.selecao.length === 1 ? arquivos.selecao[0] : -1) }
                }
            }
        }
    }

    // ---- pré-visualização rápida (Espaço) ---------------------------------------------------------------
    Popup {
        id: rapida
        property int indice: -1
        readonly property var it: indice >= 0 && indice < janela.itensJs.length ? janela.itensJs[indice] : null
        readonly property bool imagem: !!it && !it.pasta && /\.(jpe?g|png|webp|gif|bmp|avif|svg|tiff?)$/i.test(it.nome)
        readonly property bool texto: !!it && !it.pasta && /\.(txt|md|markdown|py|js|ts|json|qml|c|h|cpp|hpp|sh|conf|ini|cfg|log|csv|xml|html?|css|desktop|service|ya?ml|toml|rs|go|java|lua|rb|pl|sql)$/i.test(it.nome)
        property string conteudo: ""
        function abrirPara(i) {
            indice = i;
            conteudo = "";
            if (texto) {
                const x = new XMLHttpRequest();
                x.onreadystatechange = function() {
                    if (x.readyState === XMLHttpRequest.DONE) rapida.conteudo = (x.responseText || "").substring(0, 60000);
                };
                try { x.open("GET", "file://" + it.caminho.split("/").map(encodeURIComponent).join("/")); x.send(); } catch (e) {}
            }
            if (!visible) open();
            caixaRapida.forceActiveFocus();
        }
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(janela.width - 80, 900); height: Math.min(janela.height - 80, 680)
        padding: 0
        modal: false
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        onClosed: vistaPasta.forceActiveFocus()
        enter: Transition { NumberAnimation { property: "scale"; from: 0.92; to: 1; duration: 140; easing.type: Easing.OutCubic }
                            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 120 } }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 100 } }
        background: Rectangle { radius: 12; color: t.e ? Tema.c("#2a2a2c") : Tema.c("#f4f4f6"); border.width: 0.5; border.color: t.menuBorda }
        contentItem: Item {
            id: caixaRapida
            focus: true
            Keys.onPressed: (ev) => {
                if (ev.key === Qt.Key_Space || ev.key === Qt.Key_Escape) { rapida.close(); ev.accepted = true; return; }
                const n = janela.itensJs.length;
                let novo = -1;
                if (ev.key === Qt.Key_Right || ev.key === Qt.Key_Down) novo = Math.min(n - 1, rapida.indice + 1);
                else if (ev.key === Qt.Key_Left || ev.key === Qt.Key_Up) novo = Math.max(0, rapida.indice - 1);
                else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) { const i = rapida.indice; rapida.close(); janela.abrirItem(i); ev.accepted = true; return; }
                if (novo >= 0) { arquivos.selecionar(novo, false); janela.ancora = novo; janela.mostrarIndice(novo); rapida.abrirPara(novo); ev.accepted = true; }
            }
            // barra de cima: fechar, nome, abrir
            Item {
                id: topoRapida
                width: parent.width; height: 44
                Rectangle {
                    x: 12; anchors.verticalCenter: parent.verticalCenter
                    width: 26; height: 26; radius: 13
                    color: rFechaR.containsMouse ? t.hover : "transparent"
                    IcoF { anchors.centerIn: parent; nome: "x"; lado: 14; cor: t.texto2; espessura: 2 }
                    MouseArea { id: rFechaR; anchors.fill: parent; hoverEnabled: true; onClicked: rapida.close() }
                }
                Text {
                    anchors.centerIn: parent; width: parent.width - 260
                    horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle
                    text: rapida.it ? rapida.it.nome : ""; color: t.texto; font.pixelSize: 13; font.weight: Font.DemiBold
                }
                Rectangle {
                    anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                    width: txtAbrirR.implicitWidth + 24; height: 26; radius: 6
                    color: rAbrirR.containsMouse ? t.hover : t.segFundo
                    Text { id: txtAbrirR; anchors.centerIn: parent; text: "Abrir"; color: t.texto; font.pixelSize: 12 }
                    MouseArea { id: rAbrirR; anchors.fill: parent; hoverEnabled: true
                                onClicked: { const i = rapida.indice; rapida.close(); janela.abrirItem(i) } }
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: t.linha }
            }
            Item {
                anchors.top: topoRapida.bottom; anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                anchors.margins: 16
                Image {
                    id: fotoRapida
                    anchors.fill: parent
                    visible: rapida.visible && rapida.imagem && status === Image.Ready
                    source: rapida.visible && rapida.imagem ? "file://" + rapida.it.caminho.split("/").map(encodeURIComponent).join("/") : ""
                    sourceSize: Qt.size(1600, 1600)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    autoTransform: true
                }
                Image {   // vídeos e imagens que o Qt não abre: a miniatura
                    id: miniRapida
                    anchors.fill: parent
                    visible: rapida.visible && !fotoRapida.visible && !!rapida.it && rapida.it.miniatura && status === Image.Ready
                    source: rapida.visible && rapida.it && rapida.it.miniatura && !rapida.imagem ? "image://miniaturas/" + encodeURIComponent(rapida.it.caminho) : ""
                    sourceSize: Qt.size(900, 900)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }
                Flickable {
                    anchors.fill: parent
                    visible: rapida.texto && rapida.conteudo !== ""
                    contentHeight: txtRapida.height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: BarraRolar {}
                    Rectangle { width: parent.width; height: Math.max(txtRapida.height, parent.height); radius: 6; color: t.fundo }
                    Text {
                        id: txtRapida
                        x: 14; width: parent.width - 28; topPadding: 12; bottomPadding: 12
                        text: rapida.conteudo
                        textFormat: Text.PlainText
                        wrapMode: Text.WrapAnywhere
                        color: t.texto; font.family: "monospace"; font.pixelSize: 12
                    }
                }
                Column {   // o resto: ícone grande e os dados
                    anchors.centerIn: parent
                    visible: !fotoRapida.visible && !miniRapida.visible && !(rapida.texto && rapida.conteudo !== "")
                    spacing: 12
                    Image {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 160; height: 160; sourceSize: Qt.size(320, 320)
                        source: rapida.it ? "image://icones/" + rapida.it.icone : ""
                    }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: rapida.it ? rapida.it.nome : ""
                           color: t.texto; font.pixelSize: 16; font.weight: Font.DemiBold }
                    Text { anchors.horizontalCenter: parent.horizontalCenter
                           text: rapida.it ? [rapida.it.tipo, rapida.it.tamanho, "Modificado: " + rapida.it.data].filter(x => !!x).join("\n") : ""
                           horizontalAlignment: Text.AlignHCenter; color: t.texto3; font.pixelSize: 12; lineHeight: 1.3 }
                }
            }
        }
    }

    // mudar o nome no sítio (F2): seleciona o nome sem a extensão, como no Windows
    component CampoRenomear: Rectangle {
        id: cr
        property int indice
        property string nomeOriginal
        height: 26; radius: 3
        color: t.campo
        border.width: 1; border.color: t.acento
        onVisibleChanged: if (visible) {
            entrada.text = nomeOriginal;
            entrada.forceActiveFocus();
            const p = nomeOriginal.lastIndexOf(".");
            entrada.select(0, p > 0 ? p : nomeOriginal.length);
        }
        TextInput {
            id: entrada
            anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6
            verticalAlignment: TextInput.AlignVCenter
            color: t.texto; selectionColor: t.acento; selectedTextColor: t.acentoTexto
            font.pixelSize: 13; font.family: t.letra
            clip: true
            onAccepted: {
                const i = cr.indice, novo = text, antigo = cr.nomeOriginal;
                janela.renomearIndice = -1;
                vistaPasta.forceActiveFocus();
                if (novo !== antigo && novo.trim()) arquivos.renomear(i, novo);
            }
            Keys.onEscapePressed: { janela.renomearIndice = -1; vistaPasta.forceActiveFocus() }
            onActiveFocusChanged: if (!activeFocus && typeof janela !== "undefined" && janela.renomearIndice === cr.indice) {
                const i = cr.indice, novo = text, antigo = cr.nomeOriginal;
                janela.renomearIndice = -1;
                if (novo !== antigo && novo.trim()) arquivos.renomear(i, novo);
            }
        }
    }

    // arrastar ficheiros (para outras pastas, outros separadores ou outros programas)
    Item {
        id: arrasto
        width: 72; height: 72
        visible: false
        property string icone: ""
        property int quantos: 1
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction | Qt.MoveAction
        Drag.proposedAction: Qt.MoveAction
        // a imagem que acompanha o rato: o ícone e, com vários itens, quantos são (desenhada no arquivos.py)
        Drag.imageSource: icone ? "image://arrasto/" + encodeURIComponent(icone + "|" + quantos) : ""
        Drag.hotSpot.x: 20; Drag.hotSpot.y: 20
        function comecar(ic) {
            icone = ic;
            quantos = Math.max(1, arquivos.selecao.length);
            const u = arquivos.urlsDaSelecao();
            if (!u) return;
            Drag.mimeData = { "text/uri-list": u.split("\n").join("\r\n") + "\r\n", "text/plain": u };
            Drag.active = true;
            Drag.active = false;
        }
    }

    // ---- páginas especiais ---------------------------------------------------------------------------
    Component {
        id: paginaInicio
        Flickable {
            contentHeight: colInicio.height + 40
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: BarraRolar {}
            Column {
                id: colInicio
                x: 24; y: 16
                width: parent.width - 48
                spacing: 10
                TituloSecao { texto: "Acesso rápido" }
                Flow {
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: arquivos.dadosPagina.rapido || []
                        delegate: Mosaico { required property var modelData; dados: modelData; sub: "Armazenado localmente"; fixado: true }
                    }
                }
                Item { width: 1; height: 8 }
                TituloSecao { texto: "Recentes" }
                Rectangle {
                    width: parent.width; height: 32; color: "transparent"
                    Row {
                        x: 10; height: parent.height
                        Text { width: Math.max(220, colInicio.width * 0.42); anchors.verticalCenter: parent.verticalCenter; text: "Nome"; color: t.texto2; font.pixelSize: 12 }
                        Text { width: 170; anchors.verticalCenter: parent.verticalCenter; text: "Data de modificação"; color: t.texto2; font.pixelSize: 12 }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: "Localização do ficheiro"; color: t.texto2; font.pixelSize: 12 }
                    }
                }
                Repeater {
                    model: arquivos.dadosPagina.recentes || []
                    delegate: Rectangle {
                        required property var modelData
                        width: colInicio.width; height: 34; radius: 4
                        color: rRec.containsMouse ? t.hover : "transparent"
                        Row {
                            x: 10; height: parent.height
                            Item {
                                width: Math.max(220, colInicio.width * 0.42); height: parent.height
                                Image { id: icRec; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; sourceSize: Qt.size(40, 40)
                                        source: "image://icones/" + modelData.icone }
                                Text { anchors.left: icRec.right; anchors.leftMargin: 10; anchors.right: parent.right; anchors.rightMargin: 10
                                       anchors.verticalCenter: parent.verticalCenter; text: modelData.nome; color: t.texto; font.pixelSize: 13; elide: Text.ElideRight }
                            }
                            Text { width: 170; anchors.verticalCenter: parent.verticalCenter; text: modelData.data; color: t.texto3; font.pixelSize: 13 }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: modelData.caminho.substring(0, modelData.caminho.lastIndexOf("/")).replace(arquivos.casa, "~")
                                   color: t.texto3; font.pixelSize: 13; elide: Text.ElideMiddle; width: colInicio.width * 0.4 }
                        }
                        MouseArea { id: rRec; anchors.fill: parent; hoverEnabled: true
                                    onDoubleClicked: Qt.openUrlExternally("file://" + modelData.caminho) }
                    }
                }
                Text { visible: !(arquivos.dadosPagina.recentes || []).length; x: 10; text: "Os ficheiros que abrir aparecem aqui."; color: t.texto3; font.pixelSize: 13 }
            }
        }
    }

    Component {
        id: paginaComputador
        Flickable {
            contentHeight: colComp.height + 40
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: BarraRolar {}
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.RightButton; onClicked: menuComputador.popup() }
            Column {
                id: colComp
                x: 24; y: 16
                width: parent.width - 48
                spacing: 10
                TituloSecao { texto: "Pastas" }
                Flow {
                    width: parent.width; spacing: 6
                    Repeater { model: arquivos.dadosPagina.pastas || []
                               delegate: Mosaico { required property var modelData; dados: modelData; sub: "" } }
                }
                Item { width: 1; height: 8 }
                TituloSecao { texto: "Dispositivos e unidades" }
                Flow {
                    width: parent.width; spacing: 8
                    Repeater { model: arquivos.dadosPagina.unidades || []; delegate: MosaicoUnidade {} }
                }
                Item { width: 1; height: 8 }
                TituloSecao { texto: "Localizações de rede" }
                Flow {
                    width: parent.width; spacing: 8
                    Repeater { model: arquivos.dadosPagina.redes || []; delegate: MosaicoRede {} }
                    BotaoAdicionarRede {}
                }
            }
        }
    }

    Component {
        id: paginaRede
        Flickable {
            contentHeight: colRede.height + 40
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: BarraRolar {}
            Column {
                id: colRede
                x: 24; y: 16
                width: parent.width - 48
                spacing: 10
                TituloSecao { texto: "Localizações de rede guardadas" }
                Flow {
                    width: parent.width; spacing: 8
                    Repeater { model: arquivos.dadosPagina.redes || []; delegate: MosaicoRede {} }
                    BotaoAdicionarRede {}
                }
                Item { width: 1; height: 8 }
                Row {
                    spacing: 12
                    TituloSecao { texto: "Computadores na rede" }
                    Text { anchors.verticalCenter: parent.verticalCenter; visible: !!arquivos.dadosPagina.aProcurar; text: "A procurar…"; color: t.texto3; font.pixelSize: 12 }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter; visible: !arquivos.dadosPagina.aProcurar
                        text: "Procurar outra vez"; color: t.acento; font.pixelSize: 12
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: arquivos.procurarRede() }
                    }
                }
                Flow {
                    width: parent.width; spacing: 8
                    Repeater {
                        model: arquivos.dadosPagina.servidores || []
                        delegate: MosaicoGrande {
                            required property var modelData
                            icone: "win:servidor"; titulo: modelData.nome; sub: modelData.ip || modelData.host
                            onAbrir: arquivos.explorarServidor(modelData.host, "", "", "")
                        }
                    }
                }
                Text {
                    visible: !arquivos.dadosPagina.aProcurar && !(arquivos.dadosPagina.servidores || []).length
                    width: parent.width; wrapMode: Text.Wrap
                    text: "Não encontrei computadores com pastas partilhadas. Se souber o nome ou o IP, escreva \\\\servidor na barra de endereço, ou use \"Mapear unidade de rede\"."
                    color: t.texto3; font.pixelSize: 13
                }
            }
        }
    }

    Component {
        id: paginaServidor
        Flickable {
            contentHeight: colServ.height + 40
            clip: true
            ScrollBar.vertical: BarraRolar {}
            Column {
                id: colServ
                x: 24; y: 16
                width: parent.width - 48
                spacing: 10
                TituloSecao { texto: "Pastas partilhadas em \\\\" + (arquivos.dadosPagina.host || "") }
                Flow {
                    width: parent.width; spacing: 8
                    Repeater {
                        model: arquivos.dadosPagina.partilhas || []
                        delegate: MosaicoGrande {
                            required property var modelData
                            icone: "win:pasta-rede"; titulo: modelData.nome; sub: modelData.comentario
                            onAbrir: arquivos.abrirPartilha(arquivos.dadosPagina.host, modelData.nome)
                            onMenu: { mapear.abrir("\\\\" + arquivos.dadosPagina.host + "\\" + modelData.nome) }
                        }
                    }
                }
            }
        }
    }

    component TituloSecao: Row {
        property string texto
        spacing: 6
        Ico { anchors.verticalCenter: parent.verticalCenter; nome: "setaBaixo"; lado: 12; cor: t.texto2 }
        Text { text: parent.texto; color: t.texto; font.pixelSize: 14; font.weight: Font.DemiBold }
    }

    // mosaico de pasta (Acesso rápido / Pastas)
    component Mosaico: Rectangle {
        id: mo
        property var dados
        property string sub: ""
        property bool fixado: false
        width: 150; height: 132; radius: 6
        color: rmo.pressed ? t.carregado : rmo.containsMouse ? t.hover : "transparent"
        Image { anchors.horizontalCenter: parent.horizontalCenter; y: 12; width: 64; height: 64; sourceSize: Qt.size(128, 128)
                source: "image://icones/" + mo.dados.icone }
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 84; width: parent.width - 12; horizontalAlignment: Text.AlignHCenter
               text: mo.dados.nome; color: t.texto; font.pixelSize: 13; elide: Text.ElideRight }
        Row {
            visible: mo.sub !== ""
            anchors.horizontalCenter: parent.horizontalCenter; y: 104; spacing: 4
            Text { text: mo.sub; color: t.texto3; font.pixelSize: 11 }
            Ico { visible: mo.fixado; nome: "fixar"; lado: 11; cor: t.texto3; anchors.verticalCenter: parent.verticalCenter }
        }
        DropArea {
            anchors.fill: parent; keys: ["text/uri-list"]
            onDropped: (d) => { arquivos.largarPara(mo.dados.caminho, d.urls.map(u => u.toString()).join("\n"), d.source !== null); d.acceptProposedAction() }
        }
        MouseArea {
            id: rmo; anchors.fill: parent; hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: (r) => {
                if (r.button === Qt.RightButton) { menuNav.alvo = { caminho: mo.dados.caminho, nome: mo.dados.nome, fixado: mo.fixado, removivel: true }; menuNav.popup(); }
                else if (r.button === Qt.MiddleButton) janela.novoSeparador(mo.dados.caminho);
            }
            onDoubleClicked: arquivos.entrar(mo.dados.caminho)
        }
    }

    // mosaico de unidade com a barra do espaço usado (Este computador)
    component MosaicoUnidade: Rectangle {
        id: mu
        required property var modelData
        width: 300; height: 76; radius: 6
        color: rmu.pressed ? t.carregado : rmu.containsMouse ? t.hover : "transparent"
        Image { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 52; height: 52; sourceSize: Qt.size(104, 104)
                source: "image://icones/" + mu.modelData.icone; opacity: mu.modelData.montado ? 1 : 0.6 }
        Column {
            x: 72; anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 84
            spacing: 5
            Text { width: parent.width; elide: Text.ElideRight; color: t.texto; font.pixelSize: 13
                   text: mu.modelData.nome + (mu.modelData.ponto && mu.modelData.ponto !== "/" ? "" : "") + "  (" + (mu.modelData.ponto || mu.modelData.dispositivo) + ")" }
            Rectangle {
                visible: mu.modelData.montado
                width: parent.width; height: 12
                color: t.e ? Tema.c("#3a3a3a") : Tema.c("#e6e6e6")
                border.width: 1; border.color: t.e ? Tema.c("#4a4a4a") : Tema.c("#bcbcbc")
                Rectangle {
                    x: 1; y: 1; height: parent.height - 2
                    width: Math.max(0, (parent.width - 2) * mu.modelData.usado)
                    color: mu.modelData.usado > 0.9 ? Tema.c("#da3b01") : (t.e ? Tema.c("#26a0da") : Tema.c("#26a0da"))
                }
            }
            Text { color: t.texto3; font.pixelSize: 12; text: mu.modelData.texto }
        }
        MouseArea {
            id: rmu; anchors.fill: parent; hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: (r) => { if (r.button === Qt.RightButton) { menuUnidade.alvo = mu.modelData; menuUnidade.popup() } }
            onDoubleClicked: arquivos.abrirUnidade(mu.modelData.dispositivo)
        }
    }

    component MosaicoRede: MosaicoGrande {
        id: mr
        required property var modelData
        required property int index
        icone: "win:disco-rede"
        titulo: modelData.nome
        sub: modelData.ligado ? "Ligada" : "Desligada — clique para ligar"
        esbatido: !modelData.ligado
        onAbrir: modelData.ligado ? arquivos.entrar(modelData.caminho) : arquivos.ligarRede(index)
        onMenu: { menuRede.indice = index; menuRede.dados = modelData; menuRede.popup() }
    }

    component MosaicoGrande: Rectangle {
        id: mg
        property string icone
        property string titulo
        property string sub
        property bool esbatido: false
        signal abrir()
        signal menu()
        width: 300; height: 64; radius: 6
        color: rmg.pressed ? t.carregado : rmg.containsMouse ? t.hover : "transparent"
        Image { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 44; height: 44; sourceSize: Qt.size(88, 88)
                source: "image://icones/" + mg.icone; opacity: mg.esbatido ? 0.55 : 1 }
        Column {
            x: 64; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 74; spacing: 3
            Text { width: parent.width; elide: Text.ElideRight; text: mg.titulo; color: t.texto; font.pixelSize: 13 }
            Text { width: parent.width; elide: Text.ElideRight; text: mg.sub; color: t.texto3; font.pixelSize: 12; visible: text !== "" }
        }
        MouseArea {
            id: rmg; anchors.fill: parent; hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: (r) => { if (r.button === Qt.RightButton) mg.menu() }
            onDoubleClicked: mg.abrir()
        }
    }

    component BotaoAdicionarRede: Rectangle {
        width: 300; height: 64; radius: 6
        color: rbar.containsMouse ? t.hover : "transparent"
        border.width: 1; border.color: t.linha
        Row {
            anchors.centerIn: parent; spacing: 10
            Ico { anchors.verticalCenter: parent.verticalCenter; nome: "mais"; lado: 16; cor: t.acento }
            Text { anchors.verticalCenter: parent.verticalCenter; text: "Mapear unidade de rede"; color: t.texto; font.pixelSize: 13 }
        }
        MouseArea { id: rbar; anchors.fill: parent; hoverEnabled: true; onClicked: mapear.abrir("") }
    }

    // ---- painel de detalhes -------------------------------------------------------------------------
    component PainelDetalhes: Item {
        clip: true
        readonly property var d: janela.detalhe || ({})
        Flickable {
            anchors.fill: parent
            contentHeight: colDet.height + 30
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: colDet
                x: 18; y: 18; width: parent.width - 36
                spacing: 14
                Item {
                    width: parent.width; height: 170
                    Image {
                        id: fotoDet
                        anchors.fill: parent
                        visible: status === Image.Ready && !!d.caminho && /\.(jpe?g|png|webp|gif|bmp|avif|svg|tiff?)$/i.test(d.caminho || "")
                        source: visible || (d.caminho && /\.(jpe?g|png|webp|gif|bmp|avif|svg|tiff?|mp4|mkv|webm|mov)$/i.test(d.caminho)) ? "image://miniaturas/" + encodeURIComponent(d.caminho) : ""
                        sourceSize: Qt.size(300, 300)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                    }
                    Image {
                        anchors.centerIn: parent; width: 112; height: 112; sourceSize: Qt.size(224, 224)
                        visible: !fotoDet.visible
                        source: d.icone ? "image://icones/" + d.icone : "image://icones/" + arquivos.iconeAtual
                    }
                }
                Text { width: parent.width; wrapMode: Text.WrapAnywhere; text: d.nome || arquivos.titulo; color: t.texto; font.pixelSize: 16; font.weight: Font.DemiBold }
                Rectangle { width: parent.width; height: 1; color: t.linha }
                Text { text: "Detalhes"; color: t.texto; font.pixelSize: 13; font.weight: Font.DemiBold }
                Repeater {
                    model: d.caminho ? [["Tipo", d.tipo], ["Tamanho", d.tamanho], ["Conteúdo", d.conteudo], ["Localização", d.local],
                                        ["Data de modificação", d.modificado], ["Data de criação", d.criado], ["Dono", d.dono]] : []
                    delegate: Column {
                        required property var modelData
                        visible: !!modelData[1]
                        width: colDet.width; spacing: 2
                        Text { text: modelData[0]; color: t.texto3; font.pixelSize: 12 }
                        Text { width: parent.width; wrapMode: Text.WrapAnywhere; text: modelData[1] || ""; color: t.texto; font.pixelSize: 13 }
                    }
                }
                Text { visible: !d.caminho; width: parent.width; wrapMode: Text.Wrap; text: "Selecione um ficheiro para ver os detalhes."; color: t.texto3; font.pixelSize: 13 }
            }
        }
    }

    // ======================================================================================================
    // menus (ao estilo do Windows 11: cantos redondos, ícones à esquerda, atalhos à direita)
    // ======================================================================================================
    component MenuW: Menu {
        id: mw
        topPadding: 5; bottomPadding: 5
        delegate: ItemMenuW {}
        background: Rectangle {
            implicitWidth: 250
            radius: 8
            color: t.menu
            border.width: 0.5; border.color: t.menuBorda
        }
        enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 80 } }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 120 } }
    }
    // itens ao jeito do Finder: texto simples, visto à esquerda, realce azul de ponta a ponta
    component ItemMenuW: MenuItem {
        id: imw
        property string ico: ""
        property string atalho: ""
        readonly property bool aceso: imw.highlighted && imw.enabled
        implicitHeight: visible ? 24 : 0
        leftPadding: 24; rightPadding: 14
        contentItem: RowLayout {
            spacing: 10
            Text { Layout.fillWidth: true; text: imw.text; color: imw.aceso ? t.acentoTexto : imw.enabled ? t.texto : t.texto3; font.pixelSize: 13; elide: Text.ElideRight }
            Text { text: imw.atalho; color: imw.aceso ? t.acentoTexto : t.texto3; font.pixelSize: 12; visible: text !== "" }
        }
        indicator: Item {
            x: 8; y: (imw.height - 12) / 2; width: 12; height: 12
            Ico { anchors.fill: parent; visible: imw.checkable && imw.checked; nome: "visto"; lado: 12; cor: imw.aceso ? t.acentoTexto : t.texto; espessura: 2.2 }
        }
        arrow: IcoF { x: imw.width - 22; y: (imw.height - 10) / 2; visible: !!imw.subMenu; nome: "chevD"; lado: 10; espessura: 2.2; cor: imw.aceso ? t.acentoTexto : t.texto2 }
        background: Rectangle {
            x: 5; width: imw.width - 10; height: imw.height; radius: 4
            color: imw.aceso ? t.acento : "transparent"
        }
    }
    component SepW: MenuSeparator {
        topPadding: 5; bottomPadding: 5; leftPadding: 12; rightPadding: 12
        contentItem: Rectangle { implicitHeight: 1; color: t.linha }
    }

    // etiquetas pela barra de ferramentas (para o item selecionado)
    MenuW {
        id: menuEtqBarra
        Repeater {
            model: arquivos.etiquetas
            delegate: ItemMenuW { required property var modelData; required property int index
                                  text: "●  " + modelData.nome
                                  onTriggered: if (arquivos.selecao.length === 1) arquivos.etiquetar(arquivos.selecao[0], index) }
        }
        SepW {}
        ItemMenuW { text: "Nova etiqueta…"; onTriggered: novaEtiqueta.open() }
        ItemMenuW { text: "Tirar as etiquetas"; enabled: arquivos.selecao.length === 1
                    onTriggered: arquivos.removerEtiquetasDoItem(arquivos.selecao[0]) }
    }

    // botão direito no nome da pasta: as pastas de cima (como o Cmd+clique no título do Finder)
    MenuW {
        id: menuCaminho
        Repeater {
            model: arquivos.migalhas.slice().reverse()
            delegate: ItemMenuW { required property var modelData
                                  text: modelData.nome; onTriggered: arquivos.entrar(modelData.caminho) }
        }
        SepW {}
        ItemMenuW { text: "Ir para a pasta…"; atalho: "Ctrl+Shift+G"; onTriggered: endereco.editar() }
        ItemMenuW { text: "Copiar caminho"; atalho: "Ctrl+Shift+C"; onTriggered: arquivos.copiarCaminho() }
    }

    MenuW {
        id: menuNovo
        ItemMenuW { text: "Pasta"; ico: "pasta"; atalho: "Ctrl+Shift+N"; onTriggered: arquivos.novaPastaRenomear() }
        SepW {}
        ItemMenuW { text: "Documento de texto"; ico: "ficheiro"; onTriggered: arquivos.novoFicheiro("texto") }
        ItemMenuW { text: "Documento Markdown"; ico: "ficheiro"; onTriggered: arquivos.novoFicheiro("markdown") }
        ItemMenuW { text: "Script de terminal"; ico: "terminal"; onTriggered: arquivos.novoFicheiro("script") }
    }

    MenuW {
        id: menuOrdenar
        ItemMenuW { text: "Nome"; checkable: true; autoExclusive: true; checked: arquivos.ordem === "nome"; onTriggered: if (arquivos.ordem !== "nome") arquivos.ordenar("nome") }
        ItemMenuW { text: "Data de modificação"; checkable: true; autoExclusive: true; checked: arquivos.ordem === "data"; onTriggered: if (arquivos.ordem !== "data") arquivos.ordenar("data") }
        ItemMenuW { text: "Tipo"; checkable: true; autoExclusive: true; checked: arquivos.ordem === "tipo"; onTriggered: if (arquivos.ordem !== "tipo") arquivos.ordenar("tipo") }
        ItemMenuW { text: "Tamanho"; checkable: true; autoExclusive: true; checked: arquivos.ordem === "tamanho"; onTriggered: if (arquivos.ordem !== "tamanho") arquivos.ordenar("tamanho") }
        SepW {}
        ItemMenuW { text: "Ascendente"; checkable: true; checked: arquivos.crescente; onTriggered: if (!arquivos.crescente) arquivos.ordenar(arquivos.ordem) }
        ItemMenuW { text: "Descendente"; checkable: true; checked: !arquivos.crescente; onTriggered: if (arquivos.crescente) arquivos.ordenar(arquivos.ordem) }
    }

    MenuW {
        id: menuVer
        ItemMenuW { text: "Ícones"; checkable: true; checked: janela.vista === "icones"; atalho: "Ctrl+1"; onTriggered: janela.mudarVista("icones") }
        ItemMenuW { text: "Lista"; checkable: true; checked: janela.vista === "lista"; atalho: "Ctrl+2"; onTriggered: janela.mudarVista("lista") }
        ItemMenuW { text: "Colunas"; checkable: true; checked: janela.vista === "colunas"; atalho: "Ctrl+3"; onTriggered: janela.mudarVista("colunas") }
        ItemMenuW { text: "Galeria"; checkable: true; checked: janela.vista === "fita"; atalho: "Ctrl+4"; onTriggered: janela.mudarVista("fita") }
        SepW {}
        ItemMenuW { text: "Ícones pequenos"; checkable: true; checked: janela.modo === "medios"; onTriggered: arquivos.definirModo(janela.modo === "medios" ? "icones" : "medios") }
        ItemMenuW { text: "Barra lateral"; checkable: true; checked: janela.lateralVisivel; atalho: "Ctrl+Alt+S"; onTriggered: janela.lateralVisivel = !janela.lateralVisivel }
        SepW {}
        ItemMenuW { text: "Pré-visualização"; checkable: true; checked: janela.painelDetalhes; atalho: "Ctrl+Shift+P"
                    onTriggered: { janela.painelDetalhes = !janela.painelDetalhes; janela.mostrarDetalhesPainel() } }
        ItemMenuW { text: "Itens ocultos"; checkable: true; checked: arquivos.ocultos; atalho: "Ctrl+H"; onTriggered: arquivos.alternarOcultos() }
        SepW {}
        ItemMenuW { text: arquivos.escuro ? "Modo claro" : "Modo escuro"; ico: arquivos.escuro ? "sol" : "lua"; onTriggered: arquivos.alternarTema() }
    }

    MenuW {
        id: menuMais
        MenuW {
            title: "Ver"
            ItemMenuW { text: "Ícones"; checkable: true; checked: janela.vista === "icones"; atalho: "Ctrl+1"; onTriggered: janela.mudarVista("icones") }
            ItemMenuW { text: "Lista"; checkable: true; checked: janela.vista === "lista"; atalho: "Ctrl+2"; onTriggered: janela.mudarVista("lista") }
            ItemMenuW { text: "Colunas"; checkable: true; checked: janela.vista === "colunas"; atalho: "Ctrl+3"; onTriggered: janela.mudarVista("colunas") }
            ItemMenuW { text: "Galeria"; checkable: true; checked: janela.vista === "fita"; atalho: "Ctrl+4"; onTriggered: janela.mudarVista("fita") }
            SepW {}
            ItemMenuW { text: "Barra lateral"; checkable: true; checked: janela.lateralVisivel; atalho: "Ctrl+Alt+S"; onTriggered: janela.lateralVisivel = !janela.lateralVisivel }
            ItemMenuW { text: "Pré-visualização"; checkable: true; checked: janela.painelDetalhes; atalho: "Ctrl+Shift+P"
                        onTriggered: { janela.painelDetalhes = !janela.painelDetalhes; janela.mostrarDetalhesPainel() } }
            ItemMenuW { text: "Itens ocultos"; checkable: true; checked: arquivos.ocultos; atalho: "Ctrl+H"; onTriggered: arquivos.alternarOcultos() }
            SepW {}
            ItemMenuW { text: arquivos.escuro ? "Modo claro" : "Modo escuro"; onTriggered: arquivos.alternarTema() }
        }
        ItemMenuW { text: "Novo separador"; atalho: "Ctrl+T"; onTriggered: janela.novoSeparador(arquivos.caminho) }
        ItemMenuW { text: "Ir para a pasta…"; atalho: "Ctrl+Shift+G"; onTriggered: endereco.editar() }
        SepW {}
        ItemMenuW { text: "Mapear unidade de rede"; ico: "rede"; onTriggered: mapear.abrir("") }
        ItemMenuW { text: "Desligar unidade de rede"; ico: "desligar"; enabled: arquivos.redes.length > 0; onTriggered: arquivos.entrar("carinae:rede") }
        SepW {}
        ItemMenuW { text: "Selecionar tudo"; ico: "visto"; atalho: "Ctrl+A"; onTriggered: arquivos.selecionarTudo() }
        ItemMenuW { text: "Selecionar nenhum"; ico: "fechar"; onTriggered: arquivos.limparSelecao() }
        ItemMenuW { text: "Inverter seleção"; ico: "atualizar"; onTriggered: arquivos.inverterSelecao() }
        SepW {}
        ItemMenuW { text: "Copiar caminho"; ico: "copiar"; atalho: "Ctrl+Shift+C"; onTriggered: arquivos.copiarCaminho() }
        ItemMenuW { text: "Abrir no Terminal"; ico: "terminal"; onTriggered: arquivos.abrirTerminal("") }
        ItemMenuW { text: "Afixar no Acesso rápido"; ico: "fixar"; enabled: arquivos.pagina === ""; onTriggered: arquivos.fixar(arquivos.caminho) }
        SepW {}
        ItemMenuW { text: "Propriedades"; ico: "propriedades"; atalho: "Alt+Enter"; enabled: arquivos.pagina === ""; onTriggered: propriedades.abrirPara(-1) }
    }

    // menu de um item
    MenuW {
        id: menuItem
        property int indice: -1
        readonly property var it: indice >= 0 && indice < janela.itensJs.length ? janela.itensJs[indice] : null
        readonly property bool pasta: !!it && it.pasta
        readonly property bool arquivo: !!it && /\.(zip|tar|tgz|gz|xz|bz2|zst|7z|rar)$/i.test(it.nome)
        readonly property bool imagem: !!it && !it.pasta && /\.(jpe?g|png|webp|bmp)$/i.test(it.nome)
        ItemMenuW { text: "Restaurar"; ico: "voltar"; visible: arquivos.naLixeira; onTriggered: arquivos.restaurarSelecao() }
        ItemMenuW { text: "Abrir"; ico: "abrir"; atalho: "Enter"; onTriggered: janela.abrirItem(menuItem.indice) }
        ItemMenuW { text: "Pré-visualização rápida"; atalho: "Espaço"; visible: !menuItem.pasta; onTriggered: rapida.abrirPara(menuItem.indice) }
        ItemMenuW { text: "Mudar o nome"; atalho: "F2"; visible: arquivos.pagina === ""; onTriggered: janela.renomearIndice = menuItem.indice }
        ItemMenuW { text: "Mover para a Lixeira"; atalho: "Delete"; visible: !arquivos.naLixeira; onTriggered: janela.apagar(false) }
        SepW {}
        ItemMenuW { text: "Cortar"; ico: "cortar"; atalho: "Ctrl+X"; onTriggered: arquivos.copiarSelecao(true) }
        ItemMenuW { text: "Copiar"; ico: "copiar"; atalho: "Ctrl+C"; onTriggered: arquivos.copiarSelecao(false) }
        ItemMenuW { text: "Colar dentro da pasta"; ico: "colar"; visible: menuItem.pasta && arquivos.podeColar && arquivos.pagina === ""
                    onTriggered: arquivos.colarEm(menuItem.it.caminho) }
        ItemMenuW { text: "Abrir num novo separador"; ico: "mais"; visible: menuItem.pasta; onTriggered: janela.novoSeparador(menuItem.it.caminho) }
        ItemMenuW { text: "Abrir com…"; ico: "partilhar"; visible: !menuItem.pasta; onTriggered: abrirCom.abrirPara(menuItem.indice) }
        ItemMenuW { text: "Abrir a localização do ficheiro"; ico: "pasta"; visible: arquivos.pagina === "pesquisa" || arquivos.pagina === "galeria"
                    onTriggered: { const c = menuItem.it.caminho; arquivos.entrar(c.substring(0, c.lastIndexOf("/")) || "/"); arquivos.selecionarPorNome(c.substring(c.lastIndexOf("/") + 1)) } }
        SepW {}
        ItemMenuW { text: "Compactar para arquivo ZIP"; ico: "zip"; visible: arquivos.pagina === ""; onTriggered: arquivos.comprimir() }
        ItemMenuW { text: "Compactar para…  (7Z, TAR, com senha)"; ico: "zip"; visible: arquivos.pagina === ""; onTriggered: arquivos.compactarCom() }
        ItemMenuW { text: "Extrair tudo…"; ico: "zip"; visible: menuItem.arquivo; onTriggered: arquivos.extrair(menuItem.indice) }
        ItemMenuW { text: "Usar como papel de parede"; ico: "ver"; visible: menuItem.imagem; onTriggered: arquivos.aplicarPapel(menuItem.it.caminho) }
        ItemMenuW { text: "Usar como fundo da tela de entrada"; ico: "cadeado"; visible: menuItem.imagem; onTriggered: arquivos.fundoEntrada(menuItem.it.caminho) }
        ItemMenuW { text: "Ver o conteúdo"; ico: "abrir"; visible: menuItem.arquivo; onTriggered: arquivos.verCompactado(menuItem.it.caminho) }
        ItemMenuW { text: "Copiar como caminho"; ico: "copiar"; atalho: "Ctrl+Shift+C"; onTriggered: arquivos.copiarCaminho() }
        ItemMenuW { text: "Afixar no Acesso rápido"; ico: "fixar"; visible: menuItem.pasta; onTriggered: arquivos.fixar(menuItem.it.caminho) }
        ItemMenuW { text: "Abrir no Terminal"; ico: "terminal"; visible: menuItem.pasta; onTriggered: arquivos.abrirTerminal(menuItem.it.caminho) }
        MenuW {
            title: "Etiquetar"
            enabled: arquivos.pagina === ""
            Repeater {
                model: arquivos.etiquetas
                delegate: ItemMenuW { required property var modelData; required property int index
                                      text: modelData.nome; ico: "etiqueta"; onTriggered: arquivos.etiquetar(menuItem.indice, index) }
            }
            SepW {}
            ItemMenuW { text: "Nova etiqueta…"; ico: "mais"; onTriggered: novaEtiqueta.open() }
            ItemMenuW { text: "Tirar as etiquetas"; ico: "fechar"; onTriggered: arquivos.removerEtiquetasDoItem(menuItem.indice) }
        }
        ItemMenuW { text: menuItem.it && menuItem.it.trancado ? "Desbloquear" : "Bloquear com senha"; ico: "cadeado"; visible: arquivos.pagina === ""
                    onTriggered: arquivos.bloquear(menuItem.indice, !(menuItem.it && menuItem.it.trancado)) }
        ItemMenuW { text: "Criar atalho"; ico: "ligar"; visible: arquivos.pagina === ""; onTriggered: arquivos.criarAtalho(menuItem.indice) }
        SepW {}
        ItemMenuW { text: "Eliminar permanentemente"; ico: "eliminar"; atalho: "Shift+Del"; onTriggered: janela.apagar(true) }
        ItemMenuW { text: "Propriedades"; ico: "propriedades"; atalho: "Alt+Enter"; onTriggered: propriedades.abrirPara(menuItem.indice) }
    }

    // menu do fundo da pasta
    MenuW {
        id: menuFundo
        MenuW {
            title: "Ver"
            ItemMenuW { text: "Ícones"; checkable: true; checked: janela.vista === "icones"; atalho: "Ctrl+1"; onTriggered: janela.mudarVista("icones") }
            ItemMenuW { text: "Lista"; checkable: true; checked: janela.vista === "lista"; atalho: "Ctrl+2"; onTriggered: janela.mudarVista("lista") }
            ItemMenuW { text: "Colunas"; checkable: true; checked: janela.vista === "colunas"; atalho: "Ctrl+3"; onTriggered: janela.mudarVista("colunas") }
            ItemMenuW { text: "Galeria"; checkable: true; checked: janela.vista === "fita"; atalho: "Ctrl+4"; onTriggered: janela.mudarVista("fita") }
        }
        MenuW {
            title: "Ordenar por"
            ItemMenuW { text: "Nome"; checkable: true; autoExclusive: true; checked: arquivos.ordem === "nome"; onTriggered: if (arquivos.ordem !== "nome") arquivos.ordenar("nome") }
            ItemMenuW { text: "Data de modificação"; checkable: true; autoExclusive: true; checked: arquivos.ordem === "data"; onTriggered: if (arquivos.ordem !== "data") arquivos.ordenar("data") }
            ItemMenuW { text: "Tipo"; checkable: true; autoExclusive: true; checked: arquivos.ordem === "tipo"; onTriggered: if (arquivos.ordem !== "tipo") arquivos.ordenar("tipo") }
            ItemMenuW { text: "Tamanho"; checkable: true; autoExclusive: true; checked: arquivos.ordem === "tamanho"; onTriggered: if (arquivos.ordem !== "tamanho") arquivos.ordenar("tamanho") }
        }
        ItemMenuW { text: "Atualizar"; ico: "atualizar"; atalho: "F5"; onTriggered: arquivos.recarregar() }
        ItemMenuW { text: "Esvaziar a Lixeira"; ico: "eliminar"; visible: arquivos.naLixeira; onTriggered: esvaziar.open() }
        SepW {}
        ItemMenuW { text: "Colar"; ico: "colar"; atalho: "Ctrl+V"; enabled: arquivos.podeColar && arquivos.pagina === ""; onTriggered: arquivos.colar() }
        MenuW {
            title: "Novo"
            enabled: arquivos.pagina === ""
            ItemMenuW { text: "Pasta"; ico: "pasta"; onTriggered: arquivos.novaPastaRenomear() }
            ItemMenuW { text: "Documento de texto"; ico: "ficheiro"; onTriggered: arquivos.novoFicheiro("texto") }
            ItemMenuW { text: "Script de terminal"; ico: "terminal"; onTriggered: arquivos.novoFicheiro("script") }
        }
        SepW {}
        ItemMenuW { text: "Abrir no Terminal"; ico: "terminal"; onTriggered: arquivos.abrirTerminal("") }
        ItemMenuW { text: "Afixar no Acesso rápido"; ico: "fixar"; enabled: arquivos.pagina === ""; onTriggered: arquivos.fixar(arquivos.caminho) }
        ItemMenuW { text: "Propriedades"; ico: "propriedades"; enabled: arquivos.pagina === ""; onTriggered: propriedades.abrirPara(-1) }
    }

    // menu do painel de navegação / dos mosaicos
    MenuW {
        id: menuNav
        property var alvo: ({})
        ItemMenuW { text: "Abrir"; ico: "abrir"; enabled: !!menuNav.alvo.caminho
                    onTriggered: menuNav.alvo.cofre ? arquivos.abrirCofre() : arquivos.entrar(menuNav.alvo.caminho) }
        ItemMenuW { text: "Abrir num novo separador"; ico: "mais"; enabled: !!menuNav.alvo.caminho; onTriggered: janela.novoSeparador(menuNav.alvo.caminho) }
        ItemMenuW { text: "Desafixar do Acesso rápido"; ico: "fixar"; visible: !!menuNav.alvo.removivel; onTriggered: arquivos.desafixar(menuNav.alvo.caminho) }
        ItemMenuW { text: "Desligar"; ico: "desligar"; visible: !!menuNav.alvo.rede && !!menuNav.alvo.ligado; onTriggered: arquivos.desligarRede(menuNav.alvo.redeIndice) }
        ItemMenuW { text: "Remover esta localização"; ico: "eliminar"; visible: !!menuNav.alvo.rede; onTriggered: arquivos.removerRede(menuNav.alvo.redeIndice) }
        ItemMenuW { text: "Mapear unidade de rede"; ico: "rede"; visible: menuNav.alvo.grupo === "rede" && menuNav.alvo.nivel === 0; onTriggered: mapear.abrir("") }
        ItemMenuW { text: "Remover etiqueta"; ico: "eliminar"; visible: !!menuNav.alvo.etiqueta; onTriggered: arquivos.removerEtiqueta(menuNav.alvo.etqIndice) }
        ItemMenuW { text: "Abrir no Terminal"; ico: "terminal"; enabled: !!menuNav.alvo.caminho && !menuNav.alvo.caminho.startsWith("carinae:")
                    onTriggered: arquivos.abrirTerminal(menuNav.alvo.caminho) }
    }

    MenuW {
        id: menuUnidade
        property var alvo: ({})
        ItemMenuW { text: "Abrir"; ico: "abrir"; onTriggered: arquivos.abrirUnidade(menuUnidade.alvo.dispositivo) }
        ItemMenuW { text: "Abrir num novo separador"; ico: "mais"; enabled: !!menuUnidade.alvo.montado; onTriggered: janela.novoSeparador(menuUnidade.alvo.ponto) }
        ItemMenuW { text: "Ejetar"; ico: "ejetar"; visible: !!menuUnidade.alvo.usb && !!menuUnidade.alvo.montado; onTriggered: arquivos.ejetarUnidade(menuUnidade.alvo.dispositivo) }
        ItemMenuW { text: "Abrir no Terminal"; ico: "terminal"; enabled: !!menuUnidade.alvo.montado; onTriggered: arquivos.abrirTerminal(menuUnidade.alvo.ponto) }
    }

    MenuW {
        id: menuComputador
        ItemMenuW { text: "Mapear unidade de rede"; ico: "rede"; onTriggered: mapear.abrir("") }
        ItemMenuW { text: "Atualizar"; ico: "atualizar"; onTriggered: arquivos.recarregar() }
    }

    MenuW {
        id: menuRede
        property int indice: -1
        property var dados: ({})
        ItemMenuW { text: menuRede.dados.ligado ? "Abrir" : "Ligar"; ico: "ligar"
                    onTriggered: menuRede.dados.ligado ? arquivos.entrar(menuRede.dados.caminho) : arquivos.ligarRede(menuRede.indice) }
        ItemMenuW { text: "Desligar"; ico: "desligar"; enabled: !!menuRede.dados.ligado; onTriggered: arquivos.desligarRede(menuRede.indice) }
        ItemMenuW { text: "Ligar com outras credenciais…"; ico: "cadeado"
                    onTriggered: credenciais.abrir("rede:" + menuRede.indice, "Ligar a " + menuRede.dados.nome, "") }
        SepW {}
        ItemMenuW { text: "Remover"; ico: "eliminar"; onTriggered: arquivos.removerRede(menuRede.indice) }
    }

    // ======================================================================================================
    // diálogos
    // ======================================================================================================
    component DialogoW: Popup {
        id: dw
        property string titulo
        anchors.centerIn: Overlay.overlay
        modal: true
        focus: true
        padding: 0
        width: 480
        Overlay.modal: Rectangle { color: Tema.rgba(0, 0, 0, 0.35) }
        background: Rectangle { radius: 8; color: t.e ? Tema.c("#202020") : Tema.c("#f3f3f3"); border.width: 1; border.color: t.menuBorda }
        enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 120 }
                            NumberAnimation { property: "scale"; from: 0.96; to: 1; duration: 160; easing.type: Easing.OutCubic } }
    }
    component BotaoW: Rectangle {
        id: bw
        property string texto
        property bool destaque: false
        property bool ativo: true
        signal clicado()
        implicitWidth: Math.max(110, tbw.implicitWidth + 30); implicitHeight: 32
        Layout.preferredWidth: implicitWidth; Layout.preferredHeight: 32
        radius: 4
        opacity: ativo ? 1 : 0.45
        color: destaque ? (rbw.pressed ? Qt.darker(t.acento, 1.15) : rbw.containsMouse ? Qt.lighter(t.acento, 1.08) : t.acento)
                        : (rbw.containsMouse ? (t.e ? Tema.c("#3a3a3a") : Tema.c("#f0f0f0")) : (t.e ? Tema.c("#2d2d2d") : Tema.c("#fbfbfb")))
        border.width: destaque ? 0 : 1; border.color: t.e ? Tema.c("#3f3f3f") : Tema.c("#d6d6d6")
        Text { id: tbw; anchors.centerIn: parent; text: bw.texto; color: bw.destaque ? t.acentoTexto : t.texto; font.pixelSize: 13 }
        MouseArea { id: rbw; anchors.fill: parent; hoverEnabled: true; enabled: bw.ativo; onClicked: bw.clicado() }
    }
    component CampoW: Rectangle {
        id: cw
        property alias text: tiw.text
        property string dica: ""
        property bool senha: false
        signal aceite()
        implicitHeight: 32
        Layout.fillWidth: true; Layout.preferredHeight: 32
        radius: 4
        color: t.campo
        border.width: 1; border.color: tiw.activeFocus ? t.acento : t.campoBorda
        Rectangle { visible: tiw.activeFocus; anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width - 2; height: 2; radius: 1; color: t.acento }
        function focar() { tiw.forceActiveFocus(); tiw.selectAll() }
        TextInput {
            id: tiw
            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
            verticalAlignment: TextInput.AlignVCenter
            echoMode: cw.senha ? TextInput.Password : TextInput.Normal
            color: t.texto; selectionColor: t.acento; selectedTextColor: t.acentoTexto
            font.pixelSize: 13; font.family: t.letra
            clip: true
            onAccepted: cw.aceite()
            Text { anchors.verticalCenter: parent.verticalCenter; visible: !parent.text; text: cw.dica; color: t.texto3; font.pixelSize: 13 }
        }
    }
    component CaixaW: Row {
        id: cxw
        property string texto
        property bool marcada: false
        spacing: 10
        Rectangle {
            width: 20; height: 20; radius: 4
            color: cxw.marcada ? t.acento : "transparent"
            border.width: cxw.marcada ? 0 : 1; border.color: t.texto3
            Ico { anchors.centerIn: parent; visible: cxw.marcada; nome: "visto"; lado: 14; cor: t.acentoTexto; espessura: 2 }
        }
        Text { anchors.verticalCenter: parent.verticalCenter; text: cxw.texto; color: t.texto; font.pixelSize: 13 }
        TapHandler { onTapped: cxw.marcada = !cxw.marcada }
    }

    // "Mapear unidade de rede" (SMB)
    DialogoW {
        id: mapear
        function abrir(pasta) {
            campoPastaRede.text = pasta || "";
            campoNomeRede.text = "";
            campoUtilizador.text = ""; campoSenha.text = ""; campoDominio.text = "";
            outrasCred.marcada = false;
            religar.marcada = true;
            open();
            campoPastaRede.focar();
        }
        function concluir() {
            if (!campoPastaRede.text.trim()) return;
            arquivos.mapearRede(campoPastaRede.text, outrasCred.marcada ? campoUtilizador.text : "", outrasCred.marcada ? campoSenha.text : "",
                                outrasCred.marcada ? campoDominio.text : "", campoNomeRede.text, religar.marcada);
            close();
        }
        contentItem: ColumnLayout {
            spacing: 12
            Item { Layout.preferredHeight: 6 }
            RowLayout {
                Layout.leftMargin: 24; Layout.rightMargin: 24
                spacing: 12
                Image { Layout.preferredWidth: 32; Layout.preferredHeight: 32; sourceSize: Qt.size(64, 64); source: "image://icones/win:disco-rede" }
                Text { Layout.fillWidth: true; text: "Mapear unidade de rede"; color: t.texto; font.pixelSize: 20; font.weight: Font.DemiBold }
            }
            Text { Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true; wrapMode: Text.Wrap
                   text: "Que pasta de rede quer mapear? Indique o servidor e a pasta partilhada (SMB / Windows)."
                   color: t.texto2; font.pixelSize: 13 }
            GridLayout {
                Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true
                columns: 2; columnSpacing: 12; rowSpacing: 8
                Text { text: "Pasta:"; color: t.texto; font.pixelSize: 13 }
                CampoW { id: campoPastaRede; dica: "\\\\servidor\\partilha"; onAceite: mapear.concluir() }
                Item { width: 1; height: 1 }
                Text { text: "Exemplo: \\\\servidor\\partilha  ou  smb://192.168.1.10/fotos"; color: t.texto3; font.pixelSize: 12 }
                Text { text: "Nome:"; color: t.texto; font.pixelSize: 13 }
                CampoW { id: campoNomeRede; dica: "(opcional) ex.: NAS de casa"; onAceite: mapear.concluir() }
            }
            Column {
                Layout.leftMargin: 24; Layout.rightMargin: 24
                spacing: 10
                CaixaW { id: religar; texto: "Voltar a ligar ao iniciar sessão"; marcada: true }
                CaixaW { id: outrasCred; texto: "Ligar usando credenciais diferentes" }
            }
            GridLayout {
                visible: outrasCred.marcada
                Layout.leftMargin: 54; Layout.rightMargin: 24; Layout.fillWidth: true
                columns: 2; columnSpacing: 12; rowSpacing: 8
                Text { text: "Utilizador:"; color: t.texto; font.pixelSize: 13 }
                CampoW { id: campoUtilizador; dica: "utilizador"; onAceite: mapear.concluir() }
                Text { text: "Senha:"; color: t.texto; font.pixelSize: 13 }
                CampoW { id: campoSenha; senha: true; dica: "senha"; onAceite: mapear.concluir() }
                Text { text: "Domínio:"; color: t.texto; font.pixelSize: 13 }
                CampoW { id: campoDominio; dica: "(opcional) ex.: WORKGROUP"; onAceite: mapear.concluir() }
            }
            Text { visible: outrasCred.marcada; Layout.leftMargin: 54; Layout.rightMargin: 24; Layout.fillWidth: true; wrapMode: Text.Wrap
                   text: "A senha fica guardada no chaveiro do sistema (não neste programa)."; color: t.texto3; font.pixelSize: 12 }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 72; Layout.topMargin: 8
                color: t.e ? Tema.c("#1b1b1b") : Tema.c("#ebebeb")
                bottomLeftRadius: 8; bottomRightRadius: 8
                RowLayout {
                    anchors.right: parent.right; anchors.rightMargin: 24; anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    BotaoW { texto: "Concluir"; destaque: true; ativo: campoPastaRede.text.trim() !== ""; onClicado: mapear.concluir() }
                    BotaoW { texto: "Cancelar"; onClicado: mapear.close() }
                }
            }
        }
    }

    // credenciais de rede (quando o servidor pede utilizador e senha)
    DialogoW {
        id: credenciais
        width: 420
        property string alvo
        function abrir(a, tit, utilizador) {
            alvo = a; titulo = tit;
            credUtil.text = utilizador || ""; credSenha.text = ""; credDom.text = "";
            open();
            if (utilizador) credSenha.focar(); else credUtil.focar();
        }
        function ok() { arquivos.responderCredenciais(alvo, credUtil.text, credSenha.text, credDom.text); close() }
        contentItem: ColumnLayout {
            spacing: 10
            Item { Layout.preferredHeight: 6 }
            Text { Layout.leftMargin: 24; text: "Segurança do Windows"; color: t.texto3; font.pixelSize: 12 }
            Text { Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true; wrapMode: Text.Wrap
                   text: "Introduza as credenciais de rede"; color: t.texto; font.pixelSize: 20; font.weight: Font.DemiBold }
            Text { Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true; wrapMode: Text.Wrap
                   text: credenciais.titulo; color: t.texto2; font.pixelSize: 13 }
            ColumnLayout {
                Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true
                spacing: 8
                CampoW { id: credUtil; dica: "Nome de utilizador"; onAceite: credSenha.focar() }
                CampoW { id: credSenha; dica: "Palavra-passe"; senha: true; onAceite: credenciais.ok() }
                CampoW { id: credDom; dica: "Domínio (opcional)"; onAceite: credenciais.ok() }
            }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 72; Layout.topMargin: 8
                color: t.e ? Tema.c("#1b1b1b") : Tema.c("#ebebeb")
                bottomLeftRadius: 8; bottomRightRadius: 8
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 24; anchors.rightMargin: 24
                    spacing: 8
                    BotaoW { Layout.fillWidth: true; texto: "OK"; destaque: true; onClicado: credenciais.ok() }
                    BotaoW { Layout.fillWidth: true; texto: "Cancelar"; onClicado: credenciais.close() }
                }
            }
        }
    }

    // propriedades
    DialogoW {
        id: propriedades
        width: 440
        property string caminho
        property var dados: ({})
        function abrirPara(i) {
            dados = {};
            caminho = i >= 0 && i < janela.itensJs.length ? janela.itensJs[i].caminho : arquivos.caminho;
            arquivos.detalhes(i);
            dados = janela.detalhe && janela.detalhe.caminho === caminho ? janela.detalhe : {};
            open();
        }
        contentItem: ColumnLayout {
            spacing: 0
            RowLayout {
                Layout.margins: 20
                spacing: 14
                Image { Layout.preferredWidth: 48; Layout.preferredHeight: 48; sourceSize: Qt.size(96, 96)
                        source: propriedades.dados.icone ? "image://icones/" + propriedades.dados.icone : "" }
                Text { Layout.fillWidth: true; wrapMode: Text.WrapAnywhere; text: (propriedades.dados.nome || "") + "  —  Propriedades"
                       color: t.texto; font.pixelSize: 16; font.weight: Font.DemiBold }
            }
            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: t.linha }
            Column {
                Layout.margins: 20; Layout.fillWidth: true
                spacing: 9
                Repeater {
                    model: [["Tipo:", propriedades.dados.tipo], ["Localização:", propriedades.dados.local], ["Tamanho:", propriedades.dados.tamanho],
                            ["Conteúdo:", propriedades.dados.conteudo], ["-", "x"], ["Criado:", propriedades.dados.criado],
                            ["Modificado:", propriedades.dados.modificado], ["Acedido:", propriedades.dados.acedido], ["-", "x"],
                            ["Dono:", propriedades.dados.dono], ["Permissões:", propriedades.dados.permissoes],
                            ["Atributos:", ((propriedades.dados.somenteLeitura ? "Só de leitura  " : "") + (propriedades.dados.oculto ? "Oculto" : "")) || "Normal"]]
                    delegate: Item {
                        required property var modelData
                        visible: !!modelData[1]
                        width: 400; height: modelData[0] === "-" ? 1 : valor.height
                        Rectangle { visible: modelData[0] === "-"; anchors.fill: parent; color: t.linha }
                        Text { visible: modelData[0] !== "-"; width: 110; text: modelData[0]; color: t.texto3; font.pixelSize: 13 }
                        Text { id: valor; visible: modelData[0] !== "-"; x: 116; width: parent.width - 116; wrapMode: Text.WrapAnywhere
                               text: modelData[0] !== "-" ? (modelData[1] || "") : ""; color: t.texto; font.pixelSize: 13 }
                    }
                }
            }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 64
                color: t.e ? Tema.c("#1b1b1b") : Tema.c("#ebebeb")
                bottomLeftRadius: 8; bottomRightRadius: 8
                BotaoW { anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter
                         texto: "OK"; destaque: true; onClicado: propriedades.close() }
            }
        }
        Connections {
            target: arquivos
            function onDetalhesProntos(d) { if (d.caminho === propriedades.caminho) propriedades.dados = d }
        }
    }

    // abrir com…
    DialogoW {
        id: abrirCom
        width: 420
        property int indice: -1
        property var apps: []
        property int escolhida: 0
        function abrirPara(i) { indice = i; apps = arquivos.aplicacoesPara(i); escolhida = 0; sempre.marcada = false; open() }
        contentItem: ColumnLayout {
            spacing: 10
            Item { Layout.preferredHeight: 6 }
            Text { Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true; wrapMode: Text.Wrap
                   text: "Como quer abrir este ficheiro?"; color: t.texto; font.pixelSize: 20; font.weight: Font.DemiBold }
            ListView {
                Layout.fillWidth: true; Layout.preferredHeight: Math.min(320, contentHeight); Layout.leftMargin: 16; Layout.rightMargin: 16
                clip: true
                model: abrirCom.apps
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: ListView.view.width; height: 44; radius: 4
                    color: index === abrirCom.escolhida ? t.selecao : rApp.containsMouse ? t.hover : "transparent"
                    Rectangle { visible: index === abrirCom.escolhida; x: 0; anchors.verticalCenter: parent.verticalCenter; width: 3; height: 18; radius: 1.5; color: t.acento }
                    Image { x: 12; anchors.verticalCenter: parent.verticalCenter; width: 28; height: 28; sourceSize: Qt.size(56, 56)
                            source: "image://icones/" + (modelData.icone || "application-x-executable") }
                    Text { x: 52; anchors.verticalCenter: parent.verticalCenter; text: modelData.nome + (modelData.predefinida ? "  (predefinida)" : "")
                           color: t.texto; font.pixelSize: 13 }
                    MouseArea { id: rApp; anchors.fill: parent; hoverEnabled: true; onClicked: abrirCom.escolhida = index
                                onDoubleClicked: { arquivos.abrirCom(abrirCom.indice, modelData.id, sempre.marcada); abrirCom.close() } }
                }
            }
            CaixaW { id: sempre; Layout.leftMargin: 24; texto: "Usar sempre esta aplicação para este tipo de ficheiro" }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 72; Layout.topMargin: 6
                color: t.e ? Tema.c("#1b1b1b") : Tema.c("#ebebeb")
                bottomLeftRadius: 8; bottomRightRadius: 8
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 24; anchors.rightMargin: 24
                    spacing: 8
                    BotaoW { Layout.fillWidth: true; texto: "OK"; destaque: true; ativo: abrirCom.apps.length > 0
                             onClicado: { arquivos.abrirCom(abrirCom.indice, abrirCom.apps[abrirCom.escolhida].id, sempre.marcada); abrirCom.close() } }
                    BotaoW { Layout.fillWidth: true; texto: "Cancelar"; onClicado: abrirCom.close() }
                }
            }
        }
    }

    // eliminar permanentemente
    DialogoW {
        id: confirmarApagar
        width: 420
        contentItem: ColumnLayout {
            spacing: 12
            Item { Layout.preferredHeight: 6 }
            Text { Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true; wrapMode: Text.Wrap
                   text: "Eliminar permanentemente"; color: t.texto; font.pixelSize: 20; font.weight: Font.DemiBold }
            Text { Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true; wrapMode: Text.Wrap
                   text: arquivos.selecao.length === 1 ? "Tem a certeza de que quer eliminar permanentemente este item? Não vai para a Reciclagem."
                                                        : "Tem a certeza de que quer eliminar permanentemente estes " + arquivos.selecao.length + " itens?"
                   color: t.texto2; font.pixelSize: 13 }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 72; Layout.topMargin: 8
                color: t.e ? Tema.c("#1b1b1b") : Tema.c("#ebebeb")
                bottomLeftRadius: 8; bottomRightRadius: 8
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 24; anchors.rightMargin: 24
                    spacing: 8
                    BotaoW { Layout.fillWidth: true; texto: "Sim"; destaque: true; onClicado: { arquivos.apagarSelecao(true); confirmarApagar.close() } }
                    BotaoW { Layout.fillWidth: true; texto: "Não"; onClicado: confirmarApagar.close() }
                }
            }
        }
    }

    // esvaziar a Lixeira
    DialogoW {
        id: esvaziar
        width: 420
        contentItem: ColumnLayout {
            spacing: 12
            Item { Layout.preferredHeight: 6 }
            Text { Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true; wrapMode: Text.Wrap
                   text: "Esvaziar a Lixeira"; color: t.texto; font.pixelSize: 20; font.weight: Font.DemiBold }
            Text { Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true; wrapMode: Text.Wrap
                   text: "Tudo o que está na Lixeira vai ser apagado de vez. Não dá para desfazer."
                   color: t.texto2; font.pixelSize: 13 }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 72; Layout.topMargin: 8
                color: t.e ? Tema.c("#1b1b1b") : Tema.c("#ebebeb")
                bottomLeftRadius: 8; bottomRightRadius: 8
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 24; anchors.rightMargin: 24
                    spacing: 8
                    BotaoW { Layout.fillWidth: true; texto: "Esvaziar"; destaque: true; onClicado: { arquivos.esvaziarLixeira(); esvaziar.close() } }
                    BotaoW { Layout.fillWidth: true; texto: "Cancelar"; onClicado: esvaziar.close() }
                }
            }
        }
    }

    // nova etiqueta
    DialogoW {
        id: novaEtiqueta
        width: 380
        property string cor: Tema.c("#3498db")
        onOpened: { campoEtq.text = ""; campoEtq.focar() }
        contentItem: ColumnLayout {
            spacing: 12
            Item { Layout.preferredHeight: 6 }
            Text { Layout.leftMargin: 24; text: "Nova etiqueta"; color: t.texto; font.pixelSize: 20; font.weight: Font.DemiBold }
            CampoW { id: campoEtq; Layout.leftMargin: 24; Layout.rightMargin: 24; dica: "Nome (ex.: Trabalho)"
                     onAceite: { arquivos.criarEtiqueta(text, novaEtiqueta.cor, "folder"); novaEtiqueta.close() } }
            Row {
                Layout.leftMargin: 24; spacing: 8
                Repeater {
                    model: [Tema.c("#e74c3c"), Tema.c("#e67e22"), Tema.c("#f1c40f"), Tema.c("#2ecc71"), Tema.c("#3498db"), Tema.c("#9b59b6"), Tema.c("#95a5a6")]
                    delegate: Rectangle {
                        required property string modelData
                        width: 26; height: 26; radius: 13; color: modelData
                        border.width: novaEtiqueta.cor === modelData ? 3 : 0; border.color: t.texto
                        MouseArea { anchors.fill: parent; onClicked: novaEtiqueta.cor = modelData }
                    }
                }
            }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 72; Layout.topMargin: 8
                color: t.e ? Tema.c("#1b1b1b") : Tema.c("#ebebeb")
                bottomLeftRadius: 8; bottomRightRadius: 8
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 24; anchors.rightMargin: 24
                    spacing: 8
                    BotaoW { Layout.fillWidth: true; texto: "Criar"; destaque: true; ativo: campoEtq.text.trim() !== ""
                             onClicado: { arquivos.criarEtiqueta(campoEtq.text, novaEtiqueta.cor, "folder"); novaEtiqueta.close() } }
                    BotaoW { Layout.fillWidth: true; texto: "Cancelar"; onClicado: novaEtiqueta.close() }
                }
            }
        }
    }

    // ---- progresso das cópias (canto de baixo à direita) ----------------------------------------------
    Rectangle {
        id: cartaoOp
        readonly property var op: arquivos.operacao
        visible: !!op.titulo
        anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 40
        width: 360; height: 88; radius: 8
        color: t.menu; border.width: 1; border.color: t.menuBorda
        Column {
            x: 16; y: 14; width: parent.width - 32; spacing: 8
            Text { width: parent.width; elide: Text.ElideRight; text: cartaoOp.op.titulo || ""; color: t.texto; font.pixelSize: 13; font.weight: Font.DemiBold }
            Rectangle {
                width: parent.width; height: 4; radius: 2; color: t.e ? Tema.c("#3a3a3a") : Tema.c("#e0e0e0")
                Rectangle { width: parent.width * (cartaoOp.op.fracao || 0); height: parent.height; radius: 2; color: t.acento
                            Behavior on width { NumberAnimation { duration: 120 } } }
            }
            Text { width: parent.width; elide: Text.ElideMiddle; text: Math.round((cartaoOp.op.fracao || 0) * 100) + "% concluído  ·  " + (cartaoOp.op.texto || "")
                   color: t.texto3; font.pixelSize: 12 }
        }
    }

    // ---- aviso rápido --------------------------------------------------------------------------------
    Rectangle {
        id: aviso
        property bool visivel: false
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - (visivel ? 76 : 0)
        width: Math.min(parent.width - 80, textoAviso.implicitWidth + 40); height: 40; radius: 8
        color: t.menu; border.width: 1; border.color: t.menuBorda
        opacity: visivel ? 1 : 0
        Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Text { id: textoAviso; anchors.centerIn: parent; width: parent.width - 32; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter
               color: t.texto; font.pixelSize: 13 }
        Timer { id: esconde; interval: 3500; onTriggered: aviso.visivel = false }
        function mostrar(txt) { textoAviso.text = txt; visivel = true; esconde.restart() }
    }
}
