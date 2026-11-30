// CarinaeOS — Calendário: o mês inteiro, o dia escolhido e os eventos (a mesma agenda do relógio da barra)
import QtQuick
import QtQuick.Controls
import "file:///usr/local/share/carinaeos/comum/tema"

ApplicationWindow {
    id: janela
    width: 1180; height: 760
    minimumWidth: 900; minimumHeight: 600
    visible: true
    title: "Calendário"
    color: Tema.c("#0c0a14")
    font.family: "Inter"; font.pixelSize: 14

    readonly property color ambar: Tema.c("#ffb46e")
    readonly property color rosa: Tema.c("#ff6f91")
    readonly property color texto: Tema.c("#f6f2ff")
    readonly property color suave: Tema.c("#b9b0cc")
    readonly property color cartao: Tema.rgba(1, 1, 1, 0.05)

    property int ano: 2026
    property int mes: 0                  // 0 = janeiro
    property string diaEscolhido: agenda.inicial
    property var editando: null          // o evento no formulário (null = fechado)

    function irPara(d) {                 // "AAAA-MM-DD"
        const p = d.split("-");
        ano = +p[0]; mes = +p[1] - 1; diaEscolhido = d; editando = null;
    }
    function andar(n) {
        let m = mes + n, a = ano;
        while (m < 0) { m += 12; a--; }
        while (m > 11) { m -= 12; a++; }
        mes = m; ano = a;
    }
    function novoEvento(d) {
        editando = { id: "", titulo: "", data: d || diaEscolhido, hora: "", aviso: 0, repetir: "", nota: "" };
    }
    Component.onCompleted: irPara(agenda.inicial)

    // outra cópia foi aberta (o ícone outra vez): vem para a frente
    Connections {
        target: agenda
        function onMostrar(d) {
            if (d !== "") janela.irPara(d);
            janela.show(); janela.raise(); janela.requestActivate();
        }
    }

    // botão em pílula
    component Pilula: Rectangle {
        id: pil
        property string texto: ""
        property bool principal: false
        signal carregado()
        width: tPil.implicitWidth + 30; height: 34; radius: 17
        color: principal ? janela.ambar : Tema.rgba(1, 1, 1, mPil.containsMouse ? 0.14 : 0.08)
        Text { id: tPil; anchors.centerIn: parent; text: pil.texto; color: pil.principal ? Tema.c("#1a0f14") : janela.texto; font.weight: pil.principal ? Font.Bold : Font.Normal }
        MouseArea { id: mPil; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pil.carregado() }
    }
    // campo de texto escuro
    component Campo: TextField {
        color: janela.texto; placeholderTextColor: Tema.rgba(1, 1, 1, 0.35); selectByMouse: true
        background: Rectangle { radius: 10; color: Tema.rgba(1, 1, 1, 0.07); border.color: parent.activeFocus ? janela.ambar : Tema.rgba(1, 1, 1, 0.12) }
    }
    // escolha entre várias opções (pílulas), em vez de um ComboBox claro do estilo Basic
    component Escolha: Flow {
        id: esc
        property var opcoes: []          // [[valor, texto], …]
        property var valor
        signal escolhido(var v)
        spacing: 6
        Repeater {
            model: esc.opcoes
            delegate: Rectangle {
                required property var modelData
                readonly property bool sim: esc.valor === modelData[0]
                width: tEsc.implicitWidth + 20; height: 28; radius: 14
                color: sim ? Tema.rgba(1, 0.7, 0.43, 0.25) : Tema.rgba(1, 1, 1, mEsc.containsMouse ? 0.10 : 0.05)
                border.color: sim ? janela.ambar : "transparent"
                Text { id: tEsc; anchors.centerIn: parent; text: modelData[1]; color: sim ? janela.ambar : janela.texto; font.pixelSize: 12 }
                MouseArea { id: mEsc; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: esc.escolhido(modelData[0]) }
            }
        }
    }

    // ---- barra lateral: calendários ---------------------------------------------------------------
    Rectangle {
        id: lado
        width: 250; height: parent.height
        color: Tema.rgba(1, 1, 1, 0.035)
        Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Tema.rgba(1, 1, 1, 0.07) }
        Column {
            x: 18; y: 22; width: parent.width - 36; spacing: 14
            Row {
                spacing: 10
                Image { source: "image://icone/x-office-calendar"; width: 34; height: 34; sourceSize: Qt.size(68, 68) }
                Text { text: "Calendário"; color: janela.texto; font.pixelSize: 21; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
            }
            Pilula { texto: "+  Novo evento"; principal: true; onCarregado: janela.novoEvento() }
            Text { text: "CALENDÁRIOS"; color: janela.suave; font.pixelSize: 11; font.weight: Font.DemiBold; topPadding: 10 }
            Repeater {
                model: agenda.calendarios
                delegate: Rectangle {
                    required property var modelData
                    width: parent.width; height: 36; radius: 9
                    color: mCal.containsMouse ? Tema.rgba(1, 1, 1, 0.06) : "transparent"
                    Rectangle {          // a caixa: cheia com a cor quando o calendário está à vista
                        x: 8; anchors.verticalCenter: parent.verticalCenter
                        width: 16; height: 16; radius: 5
                        color: modelData.visivel ? modelData.cor : "transparent"
                        border.color: modelData.cor; border.width: 2
                        Text { anchors.centerIn: parent; visible: modelData.visivel; text: "✓"; color: Tema.c("#1a0f14"); font.pixelSize: 11; font.bold: true }
                    }
                    Text { x: 34; width: parent.width - 70; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight
                           text: modelData.nome; color: modelData.visivel ? janela.texto : janela.suave; font.pixelSize: 13 }
                    Text { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                           text: modelData.n; color: janela.suave; font.pixelSize: 11 }
                    MouseArea { id: mCal; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: agenda.mostrarCalendario(modelData.id, !modelData.visivel) }
                }
            }
            Text {
                text: "+ Adicionar um calendário (Google, iCloud…)"; color: janela.ambar; font.pixelSize: 12
                width: parent.width; wrapMode: Text.WordWrap
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: agenda.adicionarCalendario() }
            }
            Text {
                text: "↻ Atualizar os calendários"; color: janela.suave; font.pixelSize: 12
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: agenda.atualizar() }
            }
        }
    }

    // ---- o mês -------------------------------------------------------------------------------------
    Item {
        id: centro
        x: lado.width; width: parent.width - lado.width - painel.width; height: parent.height
        Row {
            id: cabeca
            x: 24; y: 20; spacing: 10; height: 40
            Text { text: agenda.tituloMes(janela.ano, janela.mes); color: janela.texto; font.pixelSize: 26; font.weight: Font.Bold
                   width: 260; anchors.verticalCenter: parent.verticalCenter }
            Pilula { texto: "‹"; anchors.verticalCenter: parent.verticalCenter; onCarregado: janela.andar(-1) }
            Pilula { texto: "Hoje"; anchors.verticalCenter: parent.verticalCenter; onCarregado: janela.irPara(agenda.hoje) }
            Pilula { texto: "›"; anchors.verticalCenter: parent.verticalCenter; onCarregado: janela.andar(1) }
        }
        Row {
            id: semana
            x: 24; y: cabeca.y + cabeca.height + 14
            Repeater {
                model: ["SEG", "TER", "QUA", "QUI", "SEX", "SÁB", "DOM"]
                delegate: Text { required property string modelData; width: grade.width / 7; horizontalAlignment: Text.AlignHCenter
                                 text: modelData; color: janela.suave; font.pixelSize: 11; font.weight: Font.DemiBold }
            }
        }
        Grid {
            id: grade
            x: 24; y: semana.y + 24
            width: centro.width - 48; height: centro.height - y - 20
            columns: 7; rows: 6
            readonly property real cw: width / 7
            readonly property real ch: height / 6
            Repeater {
                model: { agenda.versao; return agenda.mes(janela.ano, janela.mes) }
                delegate: Rectangle {
                    id: celula
                    required property var modelData
                    width: grade.cw; height: grade.ch
                    color: janela.diaEscolhido === modelData.data ? Tema.rgba(1, 0.7, 0.43, 0.10)
                         : mCel.containsMouse ? Tema.rgba(1, 1, 1, 0.04) : "transparent"
                    border.color: Tema.rgba(1, 1, 1, 0.06)
                    opacity: modelData.doMes ? 1 : 0.38
                    Rectangle {          // o número do dia (hoje: círculo âmbar/rosa)
                        x: 6; y: 6; width: 26; height: 26; radius: 13
                        gradient: celula.modelData.hoje ? fundoHoje : null
                        color: "transparent"
                        Text { anchors.centerIn: parent; text: celula.modelData.dia; font.pixelSize: 13
                               font.weight: celula.modelData.hoje ? Font.Bold : Font.Normal
                               color: celula.modelData.hoje ? Tema.c("#1a0f14") : (celula.modelData.fimDeSemana ? janela.suave : janela.texto) }
                    }
                    Column {
                        x: 4; y: 36; width: parent.width - 8; spacing: 2
                        Repeater {
                            model: celula.modelData.eventos
                            delegate: Rectangle {
                                required property var modelData
                                width: parent.width; height: 18; radius: 4
                                color: "transparent"
                                Rectangle { anchors.fill: parent; radius: 4; color: modelData.cor; opacity: 0.22 }
                                Rectangle { width: 3; height: parent.height; radius: 1.5; color: modelData.cor }
                                Text { x: 6; width: parent.width - 8; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight
                                       text: (modelData.hora ? modelData.hora + " " : "") + modelData.titulo; color: janela.texto; font.pixelSize: 11 }
                            }
                        }
                        Text { visible: celula.modelData.mais > 0; text: "+" + celula.modelData.mais + " mais"; color: janela.suave; font.pixelSize: 10; leftPadding: 4 }
                    }
                    MouseArea {
                        id: mCel; anchors.fill: parent; hoverEnabled: true
                        onClicked: { janela.diaEscolhido = celula.modelData.data; janela.editando = null; }
                        onDoubleClicked: { janela.diaEscolhido = celula.modelData.data; janela.novoEvento(celula.modelData.data); }
                    }
                }
            }
        }
        Gradient { id: fundoHoje; orientation: Gradient.Horizontal; GradientStop { position: 0; color: Tema.c("#ffb46e") } GradientStop { position: 1; color: Tema.c("#ff6f91") } }
    }

    // ---- o dia escolhido / o formulário ------------------------------------------------------------
    Rectangle {
        id: painel
        anchors.right: parent.right
        width: 340; height: parent.height
        color: Tema.rgba(1, 1, 1, 0.035)
        Rectangle { width: 1; height: parent.height; color: Tema.rgba(1, 1, 1, 0.07) }

        // o dia
        Flickable {
            visible: janela.editando === null
            anchors.fill: parent; anchors.margins: 20
            contentHeight: colDia.implicitHeight; clip: true
            Column {
                id: colDia
                width: painel.width - 40; spacing: 10
                Text { width: parent.width; wrapMode: Text.WordWrap; text: agenda.tituloDia(janela.diaEscolhido)
                       color: janela.texto; font.pixelSize: 18; font.weight: Font.DemiBold }
                Pilula { texto: "+ Evento neste dia"; onCarregado: janela.novoEvento(janela.diaEscolhido) }
                Text {
                    readonly property var l: { agenda.versao; return agenda.dia(janela.diaEscolhido) }
                    visible: l.length === 0
                    text: "Sem eventos neste dia.\nDuplo clique num dia do mês também cria um evento."
                    color: janela.suave; font.pixelSize: 12; width: parent.width; wrapMode: Text.WordWrap; topPadding: 6
                }
                Repeater {
                    model: { agenda.versao; return agenda.dia(janela.diaEscolhido) }
                    delegate: Rectangle {
                        id: ev
                        required property var modelData
                        width: colDia.width; height: colEv.implicitHeight + 22; radius: 12
                        color: mEv.containsMouse ? Tema.rgba(1, 1, 1, 0.09) : janela.cartao
                        Rectangle { width: 4; height: parent.height; radius: 2; color: ev.modelData.cor }
                        Column {
                            id: colEv
                            x: 16; y: 11; width: parent.width - 56; spacing: 3
                            Text { width: parent.width; wrapMode: Text.WordWrap; text: ev.modelData.titulo; color: janela.texto; font.pixelSize: 14; font.weight: Font.DemiBold }
                            Text { width: parent.width; wrapMode: Text.WordWrap; color: janela.suave; font.pixelSize: 12
                                   text: (ev.modelData.hora || "Dia todo") + (ev.modelData.textoRepetir ? "  ·  ↻ " + ev.modelData.textoRepetir : "")
                                         + "  ·  " + (ev.modelData.lembrete === false ? "" : "🔔 ") + ev.modelData.textoAviso }
                            Text { visible: !!ev.modelData.nota; width: parent.width; wrapMode: Text.WordWrap; text: ev.modelData.nota || ""; color: janela.suave; font.pixelSize: 12 }
                            Text { text: ev.modelData.calendario + (ev.modelData.soLeitura ? " (só para ver)" : ""); color: ev.modelData.cor; font.pixelSize: 11 }
                        }
                        MouseArea { id: mEv; anchors.fill: parent; hoverEnabled: true; cursorShape: ev.modelData.soLeitura ? Qt.ArrowCursor : Qt.PointingHandCursor
                                    onClicked: if (!ev.modelData.soLeitura) janela.editando = Object.assign({}, ev.modelData) }
                        Rectangle {      // apagar (só os nossos)
                            visible: !ev.modelData.soLeitura
                            anchors.right: parent.right; anchors.rightMargin: 8; anchors.top: parent.top; anchors.topMargin: 8
                            width: 28; height: 28; radius: 14
                            color: Tema.rgba(1, 0.43, 0.57, mApagar.containsMouse ? 0.35 : 0)
                            Text { anchors.centerIn: parent; text: "🗑"; font.pixelSize: 13; color: janela.texto }
                            MouseArea { id: mApagar; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: agenda.apagar(ev.modelData.id) }
                        }
                    }
                }
            }
        }

        // o formulário
        Flickable {
            visible: janela.editando !== null
            anchors.fill: parent; anchors.margins: 20
            contentHeight: colForm.implicitHeight; clip: true
            Column {
                id: colForm
                width: painel.width - 40; spacing: 10
                Text { text: (janela.editando && janela.editando.id) ? "Editar evento" : "Novo evento"; color: janela.texto; font.pixelSize: 18; font.weight: Font.DemiBold }
                Campo { id: fTitulo; width: parent.width; placeholderText: "Título (ex.: Dentista)"; text: janela.editando ? janela.editando.titulo : ""
                        onTextEdited: janela.editando.titulo = text }
                Row {
                    spacing: 8
                    Campo { id: fData; width: 150; placeholderText: "AAAA-MM-DD"; text: janela.editando ? janela.editando.data : ""
                            onTextEdited: janela.editando.data = text }
                    Campo { id: fHora; width: 110; placeholderText: "HH:MM"; text: janela.editando ? janela.editando.hora : ""
                            onTextEdited: janela.editando.hora = text }
                }
                Text { text: "Sem hora = o dia todo (o lembrete toca às 9:00)."; color: janela.suave; font.pixelSize: 11 }
                Text { text: "Lembrete"; color: janela.suave; font.pixelSize: 12; topPadding: 4 }
                Escolha { width: parent.width; opcoes: agenda.avisos; valor: janela.editando ? (janela.editando.aviso || 0) : 0
                          onEscolhido: (v) => { janela.editando.aviso = v; janela.editando = Object.assign({}, janela.editando); } }
                Text { text: "Repetir"; color: janela.suave; font.pixelSize: 12; topPadding: 4 }
                Escolha { width: parent.width; opcoes: agenda.repeticoes; valor: janela.editando ? (janela.editando.repetir || "") : ""
                          onEscolhido: (v) => { janela.editando.repetir = v; janela.editando = Object.assign({}, janela.editando); } }
                Campo { id: fNota; width: parent.width; placeholderText: "Nota (opcional)"; text: janela.editando ? (janela.editando.nota || "") : ""
                        onTextEdited: janela.editando.nota = text }
                Row {
                    spacing: 10; topPadding: 6
                    Pilula { texto: "Guardar"; principal: true
                             onCarregado: {
                                 const e = Object.assign({}, janela.editando, { titulo: fTitulo.text, data: fData.text, hora: fHora.text, nota: fNota.text });
                                 if (agenda.guardar(e)) { janela.irPara(e.data); }
                             } }
                    Pilula { texto: "Cancelar"; onCarregado: janela.editando = null }
                }
            }
        }
    }

    // ---- avisos ------------------------------------------------------------------------------------
    Rectangle {
        visible: agenda.mensagem !== ""
        z: 10
        anchors.bottom: parent.bottom; anchors.bottomMargin: 18
        x: lado.width + (centro.width - width) / 2
        width: Math.min(560, tAviso.implicitWidth + 60); height: 42; radius: 21
        color: Tema.c("#2a2140"); border.color: Tema.rgba(1, 0.7, 0.45, 0.4)
        Text { id: tAviso; anchors.centerIn: parent; text: agenda.mensagem; color: janela.texto; font.pixelSize: 13 }
        MouseArea { anchors.fill: parent; onClicked: agenda.esquecerMensagem() }
        Timer { running: agenda.mensagem !== "" && agenda.mensagem.indexOf("Não") !== 0; interval: 3500; onTriggered: agenda.esquecerMensagem() }
    }
}
