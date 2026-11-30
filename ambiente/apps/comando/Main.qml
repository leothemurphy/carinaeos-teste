// CarinaeOS - Pesquisa (Ctrl+Espaço) no visual Lótus: um painel claro de vidro ao centro,
// a caixa de pesquisa em cima e a lista por baixo (sem nada escrito: os aplicativos, os mais usados primeiro).
// Por dentro é o Comando de sempre: ações (volume, brilho, Wi-Fi…), contas, arquivos, cartões, Ctrl+K.
import QtQuick
import QtQuick.Controls
import QtQuick.Window

Window {
    id: janela
    title: "CarinaeOS — Pesquisa"
    width: 680
    height: 520
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    visible: false

    property bool escuro: false              // modo escuro (carinae-tema), lido a cada vez que abre
    readonly property color texto: escuro ? "#eeedf6" : "#24213a"
    readonly property color suave: escuro ? "#a6a2bb" : "#6d6987"
    readonly property color realce: escuro ? "#b39bff" : "#7c4dff"
    readonly property color escolha: escuro ? Qt.rgba(0.62, 0.48, 1.0, 0.30) : Qt.rgba(0.55, 0.40, 1.0, 0.26)
    readonly property color vidro: escuro ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.7)
    readonly property color vidroForte: escuro ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.78)
    property int atual: 0
    property bool emAcoes: false
    property var listaAcoes: []
    property int acaoAtual: 0
    property bool foiAtiva: false
    property string papel: ""
    readonly property var selecionado: atual < modelo.count ? modelo.get(atual) : null

    function aparecer() {
        busca.text = "";
        comando.definirModo("");
        atual = 0;
        emAcoes = false;
        foiAtiva = false;
        try { papel = comando.papelDeParede(); } catch (e) { papel = ""; }
        try { escuro = comando.temaEscuro(); } catch (e) { escuro = false; }
        visible = true;
        raise();
        requestActivate();
        busca.forceActiveFocus();
        lista.positionViewAtBeginning();
        entrada.restart();
    }
    function escrever(t) { busca.text = t; }
    function esconder() { visible = false; }
    function executar(i) {
        if (i < 0 || i >= modelo.count) return;
        if (comando.executar(i)) esconder();
        else { busca.text = ""; atual = 0; busca.forceActiveFocus(); }
    }
    function mover(d) {
        const n = modelo.count;
        if (n === 0) return;
        let i = atual;
        for (let k = 0; k < n; ++k) {
            i = Math.max(0, Math.min(n - 1, i + d));
            if (modelo.get(i).tipo !== "nada") break;
        }
        atual = i;
        lista.positionViewAtIndex(atual, ListView.Contain);
    }
    function abrirAcoes() {
        listaAcoes = comando.acoes(atual);
        if (listaAcoes.length === 0) return;
        acaoAtual = 0;
        emAcoes = true;
    }
    function usarCorrecao(p) {
        const t = busca.text.replace(/\s+$/, "");
        const i = t.lastIndexOf(" ");
        busca.text = (i === -1 ? "" : t.substring(0, i + 1)) + p + " ";
        busca.forceActiveFocus();
    }

    ListModel { id: modelo }
    Connections {
        target: comando
        function onMostrar() { janela.aparecer(); }
        function onTextoPedido(t) { busca.text = t; busca.cursorPosition = t.length; janela.atual = 0; busca.forceActiveFocus(); }
        function onResultadosMudaram() {
            modelo.clear();
            for (const r of comando.resultados) modelo.append(r);
            if (janela.atual >= modelo.count) janela.atual = 0;
        }
    }
    onActiveChanged: {
        if (active) foiAtiva = true;
        else if (visible && foiAtiva) esconder();
    }

    // clique fora do painel fecha
    MouseArea { anchors.fill: parent; onClicked: janela.esconder() }

    Rectangle {
        id: painel
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.topMargin: 6
        width: parent.width - 20
        height: Math.min(parent.height - 14, col.height + 20)
        radius: 16
        color: "transparent"
        clip: true
        MouseArea { anchors.fill: parent }   // cliques no painel não fecham
        transform: Translate { id: descer; y: 0 }
        ParallelAnimation {
            id: entrada
            NumberAnimation { target: descer; property: "y"; from: -10; to: 0; duration: 180; easing.type: Easing.OutCubic }
            NumberAnimation { target: painel; property: "opacity"; from: 0.3; to: 1; duration: 150 }
        }

        // vidro: o papel de parede muito reduzido (fica desfocado) por trás de um véu claro
        Item {
            anchors.fill: parent
            Image {
                readonly property var ecra: janela.screen
                width: ecra ? ecra.width : 1920
                height: ecra ? ecra.height : 1080
                x: -(width - janela.width) / 2 - painel.x
                y: -(height - janela.height) / 2 - painel.y
                source: janela.papel !== "" ? "file://" + janela.papel : ""
                sourceSize.width: 120
                fillMode: Image.PreserveAspectCrop
                smooth: true
                asynchronous: true
                cache: true
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: janela.escuro ? Qt.rgba(0.08, 0.075, 0.12, janela.papel !== "" ? 0.82 : 0.97)
                                 : Qt.rgba(0.95, 0.95, 0.99, janela.papel !== "" ? 0.80 : 0.96)
            border.width: 1
            border.color: janela.escuro ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.9)
        }

        Column {
            id: col
            x: 10; y: 10
            width: parent.width - 20
            spacing: 8

            // ---- caixa de pesquisa, em cima ------------------------------------------------------------
            Rectangle {
                width: parent.width
                height: 40
                radius: 10
                color: janela.vidroForte
                border.width: 1
                border.color: busca.activeFocus ? Qt.rgba(0.49, 0.30, 1, 0.35) : (janela.escuro ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.06))

                Canvas {   // a lupa
                    id: lupa
                    x: 12
                    width: 16; height: 16
                    anchors.verticalCenter: parent.verticalCenter
                    onPaint: {
                        const c = getContext("2d");
                        c.reset();
                        c.strokeStyle = janela.texto;
                        c.lineWidth = 1.8;
                        c.lineCap = "round";
                        c.beginPath(); c.arc(6.5, 6.5, 4.8, 0, Math.PI * 2); c.stroke();
                        c.beginPath(); c.moveTo(10.2, 10.2); c.lineTo(14.5, 14.5); c.stroke();
                    }
                }
                TextField {
                    id: busca
                    anchors.left: lupa.right
                    anchors.leftMargin: 8
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    background: Item {}
                    color: janela.texto
                    font.pixelSize: 14
                    placeholderText: comando.modo === "clip" ? "Procurar no que copiou…" : "Pesquisar aplicativos..."
                    placeholderTextColor: janela.escuro ? Qt.rgba(0.93, 0.92, 0.97, 0.45) : Qt.rgba(0.14, 0.13, 0.23, 0.5)
                    selectByMouse: true
                    selectionColor: Qt.rgba(0.49, 0.30, 1, 0.35)
                    onTextChanged: { comando.procurar(text); janela.atual = 0; janela.emAcoes = false; }
                    Keys.onPressed: ev => {
                        const ctrl = ev.modifiers & Qt.ControlModifier;
                        if (janela.emAcoes) {
                            if (ev.key === Qt.Key_Down) { janela.acaoAtual = Math.min(janela.listaAcoes.length - 1, janela.acaoAtual + 1); ev.accepted = true; }
                            else if (ev.key === Qt.Key_Up) { janela.acaoAtual = Math.max(0, janela.acaoAtual - 1); ev.accepted = true; }
                            else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
                                if (comando.executarAcao(janela.atual, janela.listaAcoes[janela.acaoAtual].id)) janela.esconder();
                                janela.emAcoes = false; ev.accepted = true;
                            } else if (ev.key === Qt.Key_Escape || (ctrl && ev.key === Qt.Key_K)) { janela.emAcoes = false; ev.accepted = true; }
                            return;
                        }
                        if (ev.key === Qt.Key_Down) { janela.mover(1); ev.accepted = true; }
                        else if (ev.key === Qt.Key_Up) { janela.mover(-1); ev.accepted = true; }
                        else if (ev.key === Qt.Key_PageDown) { janela.mover(7); ev.accepted = true; }
                        else if (ev.key === Qt.Key_PageUp) { janela.mover(-7); ev.accepted = true; }
                        else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) { janela.executar(janela.atual); ev.accepted = true; }
                        else if (ctrl && ev.key === Qt.Key_K) { janela.abrirAcoes(); ev.accepted = true; }
                        else if (ev.key === Qt.Key_Tab && janela.atual < modelo.count && modelo.get(janela.atual).tipo === "ext"
                                 && modelo.get(janela.atual).descricao === "completar") { janela.executar(janela.atual); ev.accepted = true; }
                        else if (ev.key === Qt.Key_Tab && comando.correcoes.length > 0) { janela.usarCorrecao(comando.correcoes[0]); ev.accepted = true; }
                        else if (ctrl && ev.key >= Qt.Key_1 && ev.key <= Qt.Key_9) {
                            const i = ev.key - Qt.Key_1;
                            if (i < modelo.count) janela.executar(i);
                            ev.accepted = true;
                        } else if (ev.key === Qt.Key_Escape) {
                            if (comando.modo !== "") { comando.definirModo(""); busca.text = ""; }
                            else if (text !== "") text = "";
                            else janela.esconder();
                            ev.accepted = true;
                        } else if (ev.key === Qt.Key_Backspace && text === "" && comando.modo !== "") {
                            comando.definirModo(""); ev.accepted = true;
                        }
                    }
                }
            }

            // ---- correções (palavras parecidas com a última escrita) ------------------------------
            Row {
                visible: comando.correcoes.length > 0
                spacing: 6
                Repeater {
                    model: comando.correcoes
                    delegate: Rectangle {
                        required property string modelData
                        width: tc.implicitWidth + 20; height: 26; radius: 8
                        color: mc.containsMouse ? Qt.rgba(0.49, 0.30, 1, 0.18) : janela.vidro
                        Text { id: tc; anchors.centerIn: parent; text: parent.modelData; color: janela.texto; font.pixelSize: 13 }
                        MouseArea { id: mc; anchors.fill: parent; hoverEnabled: true; onClicked: janela.usarCorrecao(parent.modelData) }
                    }
                }
            }

            // ---- resultados --------------------------------------------------------------------
            ListView {
                id: lista
                width: parent.width
                height: Math.min(contentHeight, janela.height - 90)
                visible: modelo.count > 0
                clip: true
                model: modelo
                spacing: 2
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: Rectangle {
                    id: item
                    required property int index
                    required property var model
                    readonly property bool escolhido: index === janela.atual && model.tipo !== "nada"
                    readonly property bool cartao: model.tipo === "tempo" || model.tipo === "estado" || model.tipo === "rapido"
                    readonly property bool simples: model.tipo === "app"
                    width: lista.width
                    height: cabeca.height + (detalhe.visible ? detalhe.height + 10 : 0)
                    radius: 10
                    color: escolhido ? janela.escolha : (ma.containsMouse ? (janela.escuro ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(1, 1, 1, 0.55)) : "transparent")

                    MouseArea {
                        id: ma
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: ev => {
                            if (item.model.tipo === "nada") return;
                            if (ev.button === Qt.RightButton) { janela.atual = item.index; janela.abrirAcoes(); }
                            else if (janela.atual === item.index || item.model.controlo === "") janela.executar(item.index);
                            else janela.atual = item.index;
                        }
                    }

                    Item {
                        id: cabeca
                        width: parent.width
                        height: item.simples || item.model.sub === "" ? 42 : 50
                        Image {
                            id: ic
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: 30; height: 30
                            sourceSize: Qt.size(60, 60)
                            source: "image://icone/" + item.model.icone
                            asynchronous: true
                        }
                        Column {
                            anchors.left: ic.right
                            anchors.leftMargin: 14
                            anchors.right: botoes.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: item.model.titulo
                                color: janela.texto
                                font.pixelSize: item.model.tipo === "conta" ? 18 : 14
                                font.weight: item.model.tipo === "conta" ? Font.DemiBold : Font.Normal
                                textFormat: Text.PlainText
                            }
                            Text {
                                visible: !item.simples && item.model.sub !== ""
                                width: parent.width
                                elide: Text.ElideMiddle
                                text: item.model.sub
                                color: item.model.tipo === "acao" ? janela.realce : janela.suave
                                font.pixelSize: 11
                                textFormat: Text.PlainText
                            }
                        }
                        Row {
                            id: botoes
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4
                            visible: ma.containsMouse
                            Rectangle {
                                width: 28; height: 26; radius: 7
                                color: mais.containsMouse ? janela.vidroForte : "transparent"
                                Text { anchors.centerIn: parent; text: "···"; color: janela.texto; font.pixelSize: 14; font.weight: Font.Bold }
                                MouseArea { id: mais; anchors.fill: parent; hoverEnabled: true; onClicked: { janela.atual = item.index; janela.abrirAcoes(); } }
                            }
                        }
                    }

                    // ---- o cartão por baixo: controlo da ação, tempo, respostas rápidas, uso do PC ---------
                    Rectangle {
                        id: detalhe
                        visible: (item.escolhido && item.model.controlo !== "") || item.cartao
                        anchors.top: cabeca.bottom
                        anchors.topMargin: 2
                        x: 10
                        width: parent.width - 20
                        height: corpo.height + 24
                        radius: 10
                        color: janela.vidro
                        readonly property var d: {
                            try { return item.model.dados ? JSON.parse(item.model.dados) : ({}); } catch (e) { return ({}); }
                        }
                        Column {
                            id: corpo
                            x: 14; y: 12
                            width: parent.width - 28
                            spacing: 6

                            Text { visible: item.model.controlo !== ""; text: item.model.rotulo; color: janela.texto; font.pixelSize: 14; font.weight: Font.DemiBold }
                            Text { visible: item.model.descricao !== "" && item.model.controlo !== ""; width: parent.width; wrapMode: Text.WordWrap; text: item.model.descricao; color: janela.suave; font.pixelSize: 12 }
                            Slider {
                                id: desl
                                visible: item.model.controlo === "deslizante"
                                width: parent.width
                                height: 30
                                padding: 0
                                from: 0; to: 1
                                value: item.model.valor
                                onMoved: comando.definirValor(item.index, value)
                                background: Rectangle {
                                    x: desl.leftPadding
                                    y: desl.topPadding + desl.availableHeight / 2 - height / 2
                                    width: desl.availableWidth; height: 4; radius: 2
                                    color: Qt.rgba(0, 0, 0, 0.12)
                                    Rectangle { width: desl.visualPosition * parent.width; height: parent.height; radius: 2; color: janela.realce }
                                }
                                handle: Rectangle {
                                    x: desl.leftPadding + desl.visualPosition * (desl.availableWidth - width)
                                    y: desl.topPadding + desl.availableHeight / 2 - height / 2
                                    width: 18; height: 18; radius: 9
                                    color: "white"
                                    border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.15)
                                    Rectangle { anchors.centerIn: parent; width: desl.pressed ? 10 : 8; height: width; radius: width / 2; color: janela.realce }
                                }
                            }
                            Switch {
                                visible: item.model.controlo === "interruptor"
                                checked: item.model.valor > 0.5
                                text: checked ? "Ligado" : "Desligado"
                                onToggled: comando.definirValor(item.index, checked ? 1 : 0)
                            }

                            // cartão do tempo
                            Item {
                                visible: item.model.tipo === "tempo"
                                width: parent.width; height: 110
                                Column {
                                    spacing: 2
                                    Text { text: (detalhe.d.cidade || "") + " · " + (detalhe.d.hora || ""); color: janela.texto; font.pixelSize: 14; font.weight: Font.DemiBold }
                                    Row {
                                        spacing: 14
                                        Text { text: (detalhe.d.temp || "–") + "°"; color: janela.texto; font.pixelSize: 50; font.weight: Font.DemiBold }
                                        Column {
                                            anchors.verticalCenter: parent.verticalCenter
                                            Text { text: "Máx. " + (detalhe.d.max || "–") + "°  ·  Mín. " + (detalhe.d.min || "–") + "°"; color: janela.texto; font.pixelSize: 13 }
                                            Text { text: detalhe.d.desc || ""; color: janela.suave; font.pixelSize: 13 }
                                        }
                                    }
                                }
                                Image {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 76; height: 76
                                    sourceSize: Qt.size(152, 152)
                                    source: "image://icone/" + (/^(113)$/.test(detalhe.d.codigo || "") ? "weather-clear"
                                        : /^(116|119)$/.test(detalhe.d.codigo || "") ? "weather-few-clouds"
                                        : /^(122|143|248|260)$/.test(detalhe.d.codigo || "") ? "weather-overcast"
                                        : /^(2|3)/.test(detalhe.d.codigo || "") ? "weather-showers" : "weather-few-clouds")
                                }
                            }

                            // respostas rápidas: hora, país, moeda, código postal, endereço, jogos
                            Item {
                                visible: item.model.tipo === "rapido"
                                width: parent.width
                                height: Math.max(rapCol.height, 56)
                                Column {
                                    id: rapCol
                                    width: parent.width - 72
                                    spacing: 3
                                    Text { visible: text !== ""; text: detalhe.d.linha1 || ""; color: janela.suave; font.pixelSize: 12; textFormat: Text.PlainText }
                                    Text {
                                        width: parent.width
                                        wrapMode: Text.Wrap
                                        text: detalhe.d.grande || ""
                                        color: janela.texto
                                        font.pixelSize: (detalhe.d.modelo === "hora" || detalhe.d.modelo === "moeda") ? 32 : 22
                                        font.weight: Font.DemiBold
                                        textFormat: Text.PlainText
                                    }
                                    Text { visible: text !== ""; width: parent.width; wrapMode: Text.Wrap; text: detalhe.d.linha2 || ""
                                           color: janela.suave; font.pixelSize: 12; textFormat: Text.PlainText }
                                    Grid {
                                        visible: (detalhe.d.linhas || []).length > 0
                                        columns: 2
                                        columnSpacing: 14
                                        rowSpacing: 3
                                        topPadding: 4
                                        Repeater {
                                            model: (detalhe.d.linhas || []).reduce((a, l) => a.concat(l), [])
                                            delegate: Text {
                                                required property string modelData
                                                required property int index
                                                width: index % 2 ? rapCol.width - 134 : 120
                                                elide: Text.ElideRight
                                                text: modelData
                                                color: index % 2 ? janela.texto : janela.suave
                                                font.pixelSize: 12
                                                textFormat: Text.PlainText
                                            }
                                        }
                                    }
                                }
                                Image {
                                    visible: (detalhe.d.imagem || "") !== "" && status === Image.Ready
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    width: 56; height: 56
                                    sourceSize: Qt.size(112, 112)
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    source: detalhe.d.imagem || ""
                                }
                                Text {
                                    visible: (detalhe.d.imagem || "") === ""
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    text: detalhe.d.emoji || ""
                                    font.pixelSize: 40
                                }
                            }

                            // cartão do uso do computador
                            Row {
                                visible: item.model.tipo === "estado"
                                spacing: 22
                                Repeater {
                                    model: [["CPU", detalhe.d.cpu || "—", ""],
                                            ["Memória", detalhe.d.memoria || "—", detalhe.d.memoriaTotal || ""],
                                            ["Disco livre", detalhe.d.disco || "—", detalhe.d.discoTotal || ""]]
                                    delegate: Column {
                                        required property var modelData
                                        Text { text: parent.modelData[0]; color: janela.suave; font.pixelSize: 12 }
                                        Text { text: parent.modelData[1]; color: janela.texto; font.pixelSize: 22; font.weight: Font.DemiBold }
                                        Text { text: parent.modelData[2]; color: janela.suave; font.pixelSize: 11 }
                                    }
                                }
                            }
                            Text {
                                visible: item.model.tipo === "estado" && (detalhe.d.topCpu || []).length > 0
                                text: "A gastar mais agora: " + (detalhe.d.topCpu || []).map(p => p.nome + " " + p.valor).join(" · ")
                                color: janela.suave; font.pixelSize: 12; width: parent.width; elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
        }

        // ---- mais opções (··· ou Ctrl+K) ------------------------------------------------------------
        Rectangle {
            visible: janela.emAcoes
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.top: parent.top
            anchors.topMargin: 56
            width: 280
            height: colAcoes.height + 12
            radius: 12
            color: janela.escuro ? Qt.rgba(0.13, 0.12, 0.18, 0.98) : Qt.rgba(0.98, 0.98, 1, 0.98)
            border.width: 1
            border.color: janela.escuro ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08)
            Column {
                id: colAcoes
                x: 6; y: 6
                width: parent.width - 12
                Repeater {
                    model: janela.listaAcoes
                    delegate: Rectangle {
                        id: ac
                        required property var modelData
                        required property int index
                        width: colAcoes.width
                        height: 36
                        radius: 8
                        color: index === janela.acaoAtual ? janela.escolha : "transparent"
                        Image { id: aic; x: 10; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; sourceSize: Qt.size(32, 32); source: "image://icone/" + ac.modelData.icone }
                        Text { anchors.left: aic.right; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: ac.modelData.nome; color: janela.texto; font.pixelSize: 13 }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onEntered: janela.acaoAtual = ac.index
                            onClicked: {
                                if (comando.executarAcao(janela.atual, ac.modelData.id)) janela.esconder();
                                janela.emAcoes = false;
                            }
                        }
                    }
                }
            }
        }
    }
}
