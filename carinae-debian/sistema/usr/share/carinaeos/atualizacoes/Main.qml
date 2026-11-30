// CarinaeOS - Atualizações (com ponto de restauro antes, e voltar atrás)
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "file:///usr/local/share/carinaeos/comum/tema"

ApplicationWindow {
    id: janela
    width: 820; height: 760
    minimumWidth: 640; minimumHeight: 520
    visible: true
    title: "Atualizações"
    color: Tema.c("#0f0c18")
    font.family: "Inter"; font.pixelSize: 14
    readonly property color texto: Tema.c("#f2ecfa")
    readonly property color suave: Tema.c("#b9b0cc")
    readonly property color ambar: Tema.c("#ffb46e")
    readonly property color cartao: Tema.rgba(1, 1, 1, 0.05)
    readonly property color linha: Tema.rgba(1, 1, 1, 0.08)
    property bool verLista: false
    property var aRestaurar: null
    property var aCopiar: null          // o ponto que se vai guardar num disco ou pen
    property string destino: ""
    property bool comCasa: true

    function gb(b) {
        if (!b || b <= 0) return "0 MB";
        if (b >= 1e9) return (b / 1073741824).toLocaleString(Qt.locale("pt_PT"), "f", 1) + " GB";
        return Math.max(1, Math.round(b / 1048576)) + " MB";
    }
    function abrirCopia(ponto) {
        janela.aCopiar = ponto; janela.destino = ""; janela.comCasa = true;
        senha1.text = ""; senha2.text = "";
        atu.prepararCopia();
    }

    component Botao: Rectangle {
        property string texto: ""
        property bool principal: false
        property bool ativo: true
        signal carregado()
        implicitWidth: tb.implicitWidth + 30; implicitHeight: 36; radius: 18
        opacity: ativo ? 1 : 0.45
        color: principal ? (mb.containsMouse && ativo ? Qt.lighter(janela.ambar, 1.08) : janela.ambar)
                         : (mb.containsMouse && ativo ? Tema.rgba(1, 1, 1, 0.14) : Tema.rgba(1, 1, 1, 0.08))
        Text { id: tb; anchors.centerIn: parent; text: parent.texto; color: parent.principal ? Tema.c("#1a1208") : janela.texto; font.pixelSize: 13; font.weight: Font.DemiBold }
        MouseArea { id: mb; anchors.fill: parent; hoverEnabled: true; enabled: parent.ativo; cursorShape: Qt.PointingHandCursor; onClicked: parent.carregado() }
    }

    ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth
        ColumnLayout {
            width: parent.width
            spacing: 18
            Item { Layout.preferredHeight: 6 }

            // ---- cabeçalho -------------------------------------------------------------------
            RowLayout {
                Layout.leftMargin: 28; Layout.rightMargin: 28
                spacing: 14
                Image { source: "image://icone/system-software-update"; Layout.preferredWidth: 52; Layout.preferredHeight: 52; sourceSize: Qt.size(104, 104) }
                ColumnLayout {
                    spacing: 2
                    Text { text: "Atualizações"; color: janela.texto; font.pixelSize: 24; font.weight: Font.Bold }
                    Text { text: "Antes de cada atualização, o CarinaeOS cria um ponto de restauro para poder voltar atrás. As correções de segurança do Debian já são instaladas sozinhas, todos os dias."
                           color: janela.suave; font.pixelSize: 13; wrapMode: Text.Wrap; Layout.fillWidth: true }
                }
            }

            // ---- estado -----------------------------------------------------------------------
            Rectangle {
                Layout.leftMargin: 28; Layout.rightMargin: 28; Layout.fillWidth: true
                implicitHeight: colEstado.implicitHeight + 40
                radius: 18; color: janela.cartao; border.width: 1; border.color: janela.linha
                ColumnLayout {
                    id: colEstado
                    x: 22; y: 20; width: parent.width - 44
                    spacing: 12
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 14
                        BusyIndicator { running: atu.lendo || atu.ocupado; visible: running; Layout.preferredWidth: 34; Layout.preferredHeight: 34 }
                        Text {
                            visible: !atu.lendo && !atu.ocupado
                            text: atu.lista.length === 0 ? "✓" : "↻"
                            color: atu.lista.length === 0 ? Tema.c("#7dffb0") : janela.ambar; font.pixelSize: 30; font.weight: Font.Bold
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                Layout.fillWidth: true; wrapMode: Text.Wrap
                                color: janela.texto; font.pixelSize: 18; font.weight: Font.DemiBold
                                text: atu.ocupado ? (atu.passo || "Trabalhando…")
                                    : atu.lendo ? "Procurando atualizações…"
                                    : atu.lista.length === 0 ? "O sistema está atualizado"
                                    : atu.lista.length + (atu.lista.length === 1 ? " atualização disponível" : " atualizações disponíveis")
                            }
                            Text {
                                Layout.fillWidth: true; wrapMode: Text.Wrap; color: janela.suave; font.pixelSize: 12
                                visible: text !== ""
                                text: atu.ocupado ? "Pode continuar a usar o computador. Não o desligue até acabar."
                                    : (!atu.lendo && atu.lista.length > 0)
                                      ? atu.lista.filter(a => a.origem === "Sistema").length + " do sistema · " + atu.lista.filter(a => a.origem === "Flatpak").length + " aplicativos Flatpak"
                                      : ""
                            }
                        }
                        Botao {
                            visible: !atu.ocupado && atu.lista.length > 0
                            texto: "Atualizar agora"; principal: true; ativo: !atu.lendo
                            onCarregado: atu.atualizar()
                        }
                        Botao { visible: !atu.ocupado && atu.lista.length === 0; texto: "Procurar de novo"; ativo: !atu.lendo; onCarregado: atu.ler() }
                    }
                    Text {
                        visible: atu.erro !== ""; Layout.fillWidth: true; wrapMode: Text.Wrap
                        text: atu.erro; color: Tema.c("#ff8a8a"); font.pixelSize: 13
                    }
                    RowLayout {
                        visible: atu.feito && !atu.ocupado
                        spacing: 12
                        Text {
                            Layout.fillWidth: true; wrapMode: Text.Wrap
                            text: atu.arquivoGuardado !== "" ? "Cópia guardada ✓ " + atu.arquivoGuardado + "\nGuarde também a senha: sem ela a cópia não abre."
                                : atu.reiniciar ? "Pronto ✓ Reinicie para acabar de aplicar as atualizações." : "Pronto ✓"
                            color: Tema.c("#7dffb0"); font.pixelSize: 14
                        }
                        Botao { visible: atu.reiniciar; texto: "Reiniciar agora"; principal: true; onCarregado: atu.reiniciarAgora() }
                    }
                    // o que está a acontecer (as últimas linhas)
                    Rectangle {
                        visible: atu.registo !== ""
                        Layout.fillWidth: true; implicitHeight: 150; radius: 10
                        color: Tema.rgba(0, 0, 0, 0.25)
                        ScrollView {
                            anchors.fill: parent; anchors.margins: 10
                            TextArea {
                                readOnly: true; text: atu.registo; color: janela.suave; wrapMode: Text.Wrap
                                font.family: "monospace"; font.pixelSize: 11; background: Item {}
                                onTextChanged: cursorPosition = length
                            }
                        }
                    }
                    // a lista do que vai ser atualizado
                    Text {
                        visible: !atu.ocupado && atu.lista.length > 0
                        text: janela.verLista ? "Esconder a lista ⌃" : "Ver o que vai ser atualizado ⌄"
                        color: janela.ambar; font.pixelSize: 13
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: janela.verLista = !janela.verLista }
                    }
                    Column {
                        visible: janela.verLista && !atu.ocupado
                        Layout.fillWidth: true
                        Repeater {
                            model: atu.lista
                            delegate: RowLayout {
                                required property var modelData
                                width: parent.width
                                Text { text: modelData.nome; color: janela.texto; font.pixelSize: 13; Layout.fillWidth: true; elide: Text.ElideRight }
                                Text { text: modelData.versao; color: janela.suave; font.pixelSize: 12 }
                                Text { text: modelData.origem; color: modelData.origem === "Flatpak" ? Tema.c("#9fb4ff") : janela.suave; font.pixelSize: 11; Layout.preferredWidth: 60; horizontalAlignment: Text.AlignRight }
                            }
                        }
                    }
                }
            }

            // ---- pontos de restauro ---------------------------------------------------------
            RowLayout {
                Layout.leftMargin: 28; Layout.rightMargin: 28; Layout.topMargin: 8
                Text { text: "Pontos de restauro"; color: janela.texto; font.pixelSize: 17; font.weight: Font.DemiBold; Layout.fillWidth: true }
                Botao { texto: "Criar um ponto agora"; ativo: !atu.ocupado && atu.temTimeshift; onCarregado: atu.criarPonto() }
            }
            Text {
                Layout.leftMargin: 28; Layout.rightMargin: 28; Layout.fillWidth: true; wrapMode: Text.Wrap
                color: janela.suave; font.pixelSize: 12
                text: atu.temTimeshift
                      ? "Voltar a um ponto devolve o sistema (programas e configurações do sistema) ao estado desse dia. Os seus arquivos e a sua pasta pessoal não mudam. São guardados os 5 mais recentes. Com «Guardar cópia» leva um ponto (e, se quiser, as suas pastas) num só arquivo com senha para um disco ou pen."
                      : "Falta o Timeshift para criar pontos de restauro: sudo apt install timeshift"
            }
            Rectangle {
                Layout.leftMargin: 28; Layout.rightMargin: 28; Layout.fillWidth: true; Layout.bottomMargin: 28
                implicitHeight: Math.max(64, colPontos.implicitHeight + 8)
                radius: 18; color: janela.cartao; border.width: 1; border.color: janela.linha
                Text {
                    visible: atu.pontosRestauro.length === 0
                    anchors.centerIn: parent
                    text: "Ainda não há pontos de restauro. O primeiro é criado na próxima atualização."
                    color: janela.suave; font.pixelSize: 13
                }
                Column {
                    id: colPontos
                    y: 4; width: parent.width
                    Repeater {
                        model: atu.pontosRestauro
                        delegate: Item {
                            id: pt
                            required property var modelData
                            required property int index
                            width: colPontos.width; height: colPt.implicitHeight + 28
                            Rectangle { visible: pt.index > 0; x: 18; width: parent.width - 36; height: 1; color: janela.linha }
                            ColumnLayout {
                                id: colPt
                                x: 20; y: 14; width: parent.width - 36
                                spacing: 10
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 12
                                    Image { source: "image://icone/document-revert"; Layout.preferredWidth: 26; Layout.preferredHeight: 26; Layout.alignment: Qt.AlignTop; sourceSize: Qt.size(52, 52) }
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 2
                                        Text { text: pt.modelData.comentario; color: janela.texto; font.pixelSize: 14; elide: Text.ElideRight; Layout.fillWidth: true }
                                        Text {
                                            text: pt.modelData.quando + "  ·  " + (pt.modelData.medido ? janela.gb(pt.modelData.bytes) : "a medir o tamanho…")
                                            color: janela.suave; font.pixelSize: 12
                                        }
                                        Text {
                                            Layout.fillWidth: true; wrapMode: Text.Wrap; color: janela.suave; font.pixelSize: 12; Layout.topMargin: 4
                                            text: pt.modelData.medido
                                                  ? "Contém o sistema todo como estava nesse dia: o Debian e o ambiente CarinaeOS, "
                                                    + pt.modelData.pacotes.toLocaleString(Qt.locale("pt_PT"), "f", 0) + " programas instalados, "
                                                    + pt.modelData.flatpaks + (pt.modelData.flatpaks === 1 ? " app Flatpak" : " apps Flatpak")
                                                    + " e as definições do sistema. Não contém as pastas pessoais (Documentos, Imagens…)."
                                                  : "Contém o sistema todo como estava nesse dia (programas, apps e definições). Não contém as pastas pessoais."
                                        }
                                    }
                                }
                                RowLayout {
                                    Layout.alignment: Qt.AlignRight; spacing: 8
                                    Botao { texto: "Guardar cópia…"; ativo: !atu.ocupado; onCarregado: janela.abrirCopia(pt.modelData) }
                                    Botao { texto: "Voltar a este ponto"; ativo: !atu.ocupado; onCarregado: janela.aRestaurar = pt.modelData }
                                    Botao { texto: "Apagar"; ativo: !atu.ocupado; onCarregado: atu.apagar(pt.modelData.nome) }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- confirmar antes de voltar atrás ------------------------------------------------------
    Rectangle {
        visible: janela.aRestaurar !== null
        anchors.fill: parent; z: 10
        color: Tema.rgba(0, 0, 0, 0.6)
        MouseArea { anchors.fill: parent }
        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width - 60, 520); height: colConf.implicitHeight + 48; radius: 20
            color: Tema.c("#211a33"); border.color: Tema.rgba(1, 0.7, 0.45, 0.4)
            ColumnLayout {
                id: colConf
                x: 26; y: 24; width: parent.width - 52; spacing: 12
                Text { text: "Voltar a este ponto de restauro?"; color: janela.texto; font.pixelSize: 19; font.weight: Font.DemiBold }
                Text {
                    Layout.fillWidth: true; wrapMode: Text.Wrap; color: janela.suave; font.pixelSize: 13
                    text: janela.aRestaurar ? ("O sistema volta ao estado de " + janela.aRestaurar.quando + " («" + janela.aRestaurar.comentario
                          + "»). Os seus arquivos não mudam. No fim o computador reinicia sozinho: salve o que estiver fazendo.") : ""
                }
                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    spacing: 10
                    Botao { texto: "Cancelar"; onCarregado: janela.aRestaurar = null }
                    Botao { texto: "Voltar e reiniciar"; principal: true; onCarregado: { const n = janela.aRestaurar.nome; janela.aRestaurar = null; atu.restaurar(n) } }
                }
            }
        }
    }

    // ---- guardar uma cópia num disco ou pen (cifrada com senha) ---------------------------------
    Rectangle {
        id: dlgCopia
        visible: janela.aCopiar !== null
        anchors.fill: parent; z: 11
        color: Tema.rgba(0, 0, 0, 0.6)
        MouseArea { anchors.fill: parent }
        readonly property var escolhido: atu.listaDestinos.find(d => d.pasta === janela.destino && d.montado) || null
        readonly property double total: (janela.aCopiar ? janela.aCopiar.bytes : 0) + (janela.comCasa && atu.tamanhoCasa > 0 ? atu.tamanhoCasa : 0)
        readonly property bool semEspaco: escolhido !== null && janela.aCopiar && janela.aCopiar.medido && escolhido.livre < total * 0.6
        readonly property bool senhaOk: senha1.text.length >= 6 && senha1.text === senha2.text
        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width - 40, 600); height: Math.min(parent.height - 40, colCopia.implicitHeight + 48); radius: 20
            color: Tema.c("#211a33"); border.color: Tema.rgba(1, 0.7, 0.45, 0.4)
            clip: true
            Flickable {
                anchors.fill: parent; anchors.margins: 24
                contentHeight: colCopia.implicitHeight; clip: true
                boundsBehavior: Flickable.StopAtBounds
                ColumnLayout {
                    id: colCopia
                    width: parent.width; spacing: 12
                    Text { text: "Guardar uma cópia deste ponto"; color: janela.texto; font.pixelSize: 19; font.weight: Font.DemiBold }
                    Text {
                        Layout.fillWidth: true; wrapMode: Text.Wrap; color: janela.suave; font.pixelSize: 13
                        text: janela.aCopiar ? ("Ponto de " + janela.aCopiar.quando + " («" + janela.aCopiar.comentario + "»). A cópia fica num só arquivo, cifrado com a senha que escolher, "
                              + "para pôr o computador como estava, mesmo noutro disco. Restaurar a partir do arranque da ISO chega com a próxima ISO do CarinaeOS.") : ""
                    }
                    Text { text: "Onde guardar"; color: janela.texto; font.pixelSize: 14; font.weight: Font.DemiBold; Layout.topMargin: 4 }
                    Text {
                        visible: atu.listaDestinos.length === 0; Layout.fillWidth: true; wrapMode: Text.Wrap
                        text: "Ligue um disco ou uma pen USB."; color: janela.suave; font.pixelSize: 13
                    }
                    Repeater {
                        model: atu.listaDestinos
                        delegate: Rectangle {
                            id: dst
                            required property var modelData
                            readonly property bool esta: modelData.montado && janela.destino === modelData.pasta
                            Layout.fillWidth: true; implicitHeight: 50; radius: 12
                            color: esta ? Tema.rgba(1, 0.7, 0.45, 0.16) : (md.containsMouse ? Tema.rgba(1, 1, 1, 0.08) : Tema.rgba(1, 1, 1, 0.04))
                            border.width: esta ? 1 : 0; border.color: janela.ambar
                            MouseArea { id: md; anchors.fill: parent; hoverEnabled: true; enabled: dst.modelData.montado; cursorShape: Qt.PointingHandCursor; onClicked: janela.destino = dst.modelData.pasta }
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 10; spacing: 12
                                Image {
                                    source: "image://icone/" + (dst.modelData.local ? "folder-download" : dst.modelData.removivel ? "drive-removable-media-usb" : "drive-harddisk")
                                    Layout.preferredWidth: 24; Layout.preferredHeight: 24; sourceSize: Qt.size(48, 48)
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 0
                                    Text { text: dst.modelData.nome || dst.modelData.dispositivo; color: janela.texto; font.pixelSize: 13; elide: Text.ElideRight; Layout.fillWidth: true }
                                    Text {
                                        color: janela.suave; font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true
                                        text: dst.modelData.local ? (janela.gb(dst.modelData.livre) + " livres, no mesmo disco do sistema: depois copie-a para outro sítio")
                                            : dst.modelData.montado ? (janela.gb(dst.modelData.livre) + " livres · " + dst.modelData.pasta + (dst.modelData.fs === "vfat" ? " · FAT32: a cópia fica em pedaços de 3,9 GB" : ""))
                                            : (janela.gb(dst.modelData.tamanho) + " · ainda não está ligado")
                                    }
                                }
                                Botao { visible: !dst.modelData.montado; texto: "Ligar"; onCarregado: atu.montar(dst.modelData.dispositivo) }
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true; Layout.topMargin: 4; spacing: 12
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 1
                            Text { text: "Incluir as pastas pessoais"; color: janela.texto; font.pixelSize: 14 }
                            Text {
                                Layout.fillWidth: true; wrapMode: Text.Wrap; color: janela.suave; font.pixelSize: 12
                                text: "Documentos, Imagens, definições dos apps… tal como estão agora ("
                                      + (atu.tamanhoCasa < 0 ? "a medir…" : janela.gb(atu.tamanhoCasa)) + "). Sem isto, a cópia leva só o sistema."
                            }
                        }
                        Switch { checked: janela.comCasa; onToggled: janela.comCasa = checked }
                    }
                    Text { text: "Senha da cópia"; color: janela.texto; font.pixelSize: 14; font.weight: Font.DemiBold; Layout.topMargin: 4 }
                    TextField { id: senha1; Layout.fillWidth: true; echoMode: TextInput.Password; placeholderText: "Pelo menos 6 caracteres"; color: janela.texto }
                    TextField { id: senha2; Layout.fillWidth: true; echoMode: TextInput.Password; placeholderText: "Repita a senha"; color: janela.texto }
                    Text {
                        Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: 12
                        color: dlgCopia.semEspaco || (senha2.text !== "" && senha1.text !== senha2.text) ? Tema.c("#ff8a8a") : janela.suave
                        text: dlgCopia.semEspaco ? ("Pode não caber: são cerca de " + janela.gb(dlgCopia.total) + " antes de comprimir e só há " + janela.gb(dlgCopia.escolhido.livre) + " livres.")
                            : (senha2.text !== "" && senha1.text !== senha2.text) ? "As duas senhas não são iguais."
                            : "Sem a senha ninguém abre a cópia, nem nós: guarde-a num sítio seguro. A guardar: cerca de " + janela.gb(dlgCopia.total) + " antes de comprimir."
                    }
                    RowLayout {
                        Layout.alignment: Qt.AlignRight; Layout.topMargin: 6
                        spacing: 10
                        Botao { texto: "Cancelar"; onCarregado: janela.aCopiar = null }
                        Botao {
                            texto: "Guardar cópia"; principal: true
                            ativo: dlgCopia.escolhido !== null && dlgCopia.senhaOk && !dlgCopia.semEspaco && !atu.ocupado
                            onCarregado: {
                                const n = janela.aCopiar.nome, s = senha1.text;
                                senha1.text = ""; senha2.text = ""; janela.aCopiar = null;
                                atu.exportar(n, janela.destino, janela.comCasa, s);
                            }
                        }
                    }
                }
            }
        }
    }
}
