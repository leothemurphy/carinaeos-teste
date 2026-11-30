// CarinaeOS - Casa: os painéis do Home Assistant, com o visual do próprio Home Assistant e
// cartões no estilo Mushroom. Os painéis são os separadores do topo, como as "vistas" do HA.
import QtQuick
import QtQuick.Controls
import "file:///usr/local/share/carinaeos/comum/tema"

ApplicationWindow {
    id: janela
    width: 1220; height: 800
    minimumWidth: 760; minimumHeight: 540
    visible: true
    title: "Carinae Casa"
    color: Tema.c("#111111")
    font.family: "Inter"; font.pixelSize: 14

    readonly property color primaria: Tema.c("#03a9f4")
    readonly property color texto: Tema.c("#e1e1e1")
    readonly property color textoSuave: Tema.c("#9b9b9b")
    readonly property color cartao: Tema.c("#1c1c1c")
    readonly property color divisor: Tema.rgba(1, 1, 1, 0.12)
    property string separador: "casa"
    property int painel: 0
    property bool editar: false
    readonly property var est: JSON.parse(casa.estadosJson)
    readonly property var extras: JSON.parse(casa.extrasJson)
    readonly property var todas: JSON.parse(casa.todasJson)
    readonly property var mdi: JSON.parse(casa.iconesJson)

    FontLoader { source: "mdi.ttf" }

    // ---- ícones, cores e textos dos estados (as mesmas regras do Home Assistant) ---------------------
    function ic(n) {
        const k = (n || "").replace("mdi:", "")
        return String.fromCodePoint(mdi[k] || mdi["help-circle-outline"])
    }
    function ligadoE(e) {
        return e !== null && e !== undefined && ["on", "open", "opening", "closing", "playing", "buffering", "unlocked", "unlocking", "home",
                "heat", "cool", "heat_cool", "auto", "dry", "fan_only", "cleaning", "armed_home", "armed_away",
                "armed_night", "armed_vacation", "triggered"].indexOf(e.estado) !== -1
    }
    function alternavel(e) {
        return e && ["light", "switch", "fan", "input_boolean", "lock", "cover", "scene", "script", "button",
                     "input_button", "automation", "media_player", "humidifier"].indexOf(e.dominio) !== -1
    }
    // a cor de um aparelho ligado; "" quando está desligado (o cartão fica cinzento)
    function tinta(e) {
        if (!e || e.estado === "unavailable" || e.estado === "unknown") return ""
        const d = e.dominio, s = e.estado
        if (d === "sensor") return ({ temperature: Tema.c("#ff7043"), humidity: Tema.c("#29b6f6"), power: Tema.c("#ffc107"), energy: Tema.c("#ffc107"), battery: Tema.c("#66bb6a"),
                                      illuminance: Tema.c("#ffc107"), carbon_dioxide: Tema.c("#9e9e9e"), pressure: Tema.c("#7e57c2") })[e.classe] || Tema.c("#03a9f4")
        if (d === "weather") return Tema.c("#ffb300")
        if (d === "lock") return s === "locked" ? Tema.c("#4caf50") : s === "unlocked" ? Tema.c("#f44336") : ""
        if (d === "climate") return ({ heat: Tema.c("#ff7043"), cool: Tema.c("#29b6f6"), heat_cool: Tema.c("#4caf50"), auto: Tema.c("#4caf50"), dry: Tema.c("#ff9800"), fan_only: Tema.c("#00bcd4") })[s] || ""
        if (d === "alarm_control_panel") return s === "disarmed" ? "" : s === "triggered" ? Tema.c("#f44336") : Tema.c("#4caf50")
        if (d === "person" || d === "device_tracker") return s === "home" ? Tema.c("#4caf50") : ""
        if (d === "sun") return s === "above_horizon" ? Tema.c("#ffb300") : Tema.c("#7e57c2")
        if (d === "update") return s === "on" ? Tema.c("#ff9800") : ""
        if (d === "timer") return s === "active" ? Tema.c("#03a9f4") : ""
        if (["scene", "script", "button", "input_button", "automation", "camera", "input_number", "number", "select", "input_select"].indexOf(d) !== -1) return Tema.c("#03a9f4")
        if (!ligadoE(e)) return ""
        if (d === "light" && e.rgb && e.rgb.length === 3) return rgbHex(e.rgb)     // a cor real da lâmpada, como no HA
        return ({ light: Tema.c("#ffc107"), switch: Tema.c("#ffc107"), input_boolean: Tema.c("#ffc107"), fan: Tema.c("#00bcd4"), cover: Tema.c("#ab47bc"), media_player: Tema.c("#03a9f4"),
                  binary_sensor: Tema.c("#ffc107"), vacuum: Tema.c("#4caf50"), humidifier: Tema.c("#29b6f6"), water_heater: Tema.c("#ff7043") })[d] || Tema.c("#03a9f4")
    }
    function rgbHex(r) { return "#" + r.map(v => ("0" + Math.round(v).toString(16)).slice(-2)).join("") }
    function temCor(e) { return !!e && !!e.modos && e.modos.some(m => ["hs", "rgb", "rgbw", "rgbww", "xy"].indexOf(m) !== -1) }
    function temBranco(e) { return !!e && !!e.modos && e.modos.indexOf("color_temp") !== -1 }
    function pctBranco(e) {      // quente (à esquerda) → frio (à direita)
        if (!e || !e.kelvin || e.kmax <= e.kmin) return 50
        return Math.max(0, Math.min(100, (e.kelvin - e.kmin) / (e.kmax - e.kmin) * 100))
    }
    function kelvinDe(e, pct) { return Math.round(e.kmin + pct / 100 * (e.kmax - e.kmin)) }
    function abrirLuz(eid) { dlgLuz.eid = eid; dlgLuz.open() }
    function escolher(titulo, opcoes, atual, feito) {
        dlgEscolha.titulo = titulo; dlgEscolha.opcoes = opcoes; dlgEscolha.atual = atual; dlgEscolha.feito = feito; dlgEscolha.open()
    }
    function tempoIcone(cond) {
        return "weather-" + (({ sunny: "sunny", "clear-night": "night", partlycloudy: "partly-cloudy", cloudy: "cloudy", rainy: "rainy",
                                 pouring: "pouring", lightning: "lightning", "lightning-rainy": "lightning-rainy", snowy: "snowy",
                                 "snowy-rainy": "snowy-rainy", fog: "fog", windy: "windy", "windy-variant": "windy-variant", hail: "hail" })[cond] || "cloudy")
    }
    function condicao(cond) {
        return ({ sunny: "Ensolarado", "clear-night": "Noite limpa", partlycloudy: "Parcialmente nublado", cloudy: "Nublado",
                  rainy: "Chuva", pouring: "Chuva forte", lightning: "Trovoadas", "lightning-rainy": "Trovoadas com chuva",
                  snowy: "Neve", "snowy-rainy": "Neve e chuva", fog: "Neblina", windy: "Vento", "windy-variant": "Vento e nuvens",
                  hail: "Granizo", exceptional: "Excepcional" })[cond] || cond
    }
    function iconeDe(e) {
        if (!e) return "help-circle-outline"
        if (e.icone) return e.icone
        const d = e.dominio, s = e.estado, on = ligadoE(e)
        switch (d) {
        case "light": return on ? "lightbulb" : "lightbulb-outline"
        case "switch": case "input_boolean": return on ? "toggle-switch-variant" : "toggle-switch-variant-off"
        case "fan": return on ? "fan" : "fan-off"
        case "cover": return e.classe === "garage" ? (on ? "garage-open" : "garage") : e.classe === "gate" ? (on ? "gate-open" : "gate")
                             : (on ? "window-shutter-open" : "window-shutter")
        case "lock": return s === "unlocked" ? "lock-open-variant" : "lock"
        case "climate": return "thermostat"
        case "media_player": return e.classe === "tv" ? "television" : "speaker"
        case "sensor": return ({ temperature: "thermometer", humidity: "water-percent", power: "flash", energy: "lightning-bolt",
                                 battery: "battery", illuminance: "brightness-5", carbon_dioxide: "molecule-co2", pressure: "gauge",
                                 voltage: "sine-wave", current: "current-ac" })[e.classe] || "eye"
        case "binary_sensor": return ({ door: on ? "door-open" : "door-closed", window: on ? "window-open" : "window-closed",
                                        motion: on ? "motion-sensor" : "motion-sensor-off", occupancy: on ? "home-account" : "home-outline",
                                        moisture: on ? "water" : "water-off", smoke: on ? "smoke-detector-alert" : "smoke-detector",
                                        connectivity: on ? "check-network" : "close-network" })[e.classe] || (on ? "checkbox-marked-circle" : "radiobox-blank")
        case "scene": return "palette"
        case "script": return "script-text-play"
        case "automation": return "robot"
        case "button": case "input_button": return "gesture-tap-button"
        case "camera": return "cctv"
        case "weather": return tempoIcone(s)
        case "person": return on ? "account" : "account-arrow-right"
        case "vacuum": return "robot-vacuum"
        case "alarm_control_panel": return s === "disarmed" ? "shield-off" : "shield-home"
        case "humidifier": return "air-humidifier"
        case "water_heater": return "water-boiler"
        case "input_number": case "number": return "ray-vertex"
        case "select": case "input_select": return "format-list-bulleted"
        case "device_tracker": return on ? "cellphone" : "cellphone-off"
        case "sun": return s === "above_horizon" ? "white-balance-sunny" : "weather-night"
        case "update": return on ? "package-up" : "package"
        case "counter": return "counter"
        case "timer": return "timer-outline"
        case "siren": return "bullhorn"
        case "valve": return "valve"
        case "input_text": case "text": return "form-textbox"
        case "input_datetime": return "calendar-clock"
        case "calendar": return "calendar"
        case "todo": return "clipboard-list"
        case "event": return "gesture-tap"
        case "image": return "image"
        case "zone": return "map-marker-radius"
        }
        return "help-circle-outline"
    }
    function num(v) {
        const n = parseFloat(v)
        if (isNaN(n) || String(v).trim() === "") return v
        const dec = Math.min(2, (String(v).split(".")[1] || "").length)
        return n.toLocaleString(Qt.locale("pt_BR"), "f", dec)
    }
    function estadoTexto(e) {
        if (!e) return "Não encontrado"
        if (e.dominio === "sensor") return num(e.estado) + (e.unidade ? " " + e.unidade : "")
        if (e.dominio === "weather") return condicao(e.estado)
        const t = ({ on: "Ligado", off: "Desligado", open: "Aberto", closed: "Fechado", opening: "Abrindo", closing: "Fechando",
                     playing: "Tocando", paused: "Em pausa", idle: "Parado", standby: "Em espera", buffering: "Carregando",
                     locked: "Trancado", unlocked: "Destrancado", locking: "Trancando", unlocking: "Destrancando", jammed: "Encravado",
                     unavailable: "Indisponível", unknown: "Desconhecido", home: "Em casa", not_home: "Fora",
                     heat: "Aquecendo", cool: "Resfriando", heat_cool: "Automático", auto: "Automático", dry: "Desumidificando",
                     fan_only: "Só ventilação", cleaning: "Limpando", docked: "Na base", returning: "Voltando à base",
                     disarmed: "Desarmado", armed_home: "Armado em casa", armed_away: "Armado fora", armed_night: "Armado à noite",
                     triggered: "Disparado", above_horizon: "Acima do horizonte", below_horizon: "Abaixo do horizonte",
                     active: "Ativo" })[e.estado]
        if (e.dominio === "update") return e.estado === "on" ? "Atualização disponível" : "Atualizado"
        if (t) {
            if (e.dominio === "timer" && e.estado === "idle") return "Parado"
            if (e.dominio === "light" && e.estado === "on") return "Acesa"
            if (e.dominio === "light" && e.estado === "off") return "Apagada"
            if (e.dominio === "cover") return ({ open: "Aberta", closed: "Fechada" })[e.estado] || t
            if (e.dominio === "binary_sensor") {
                const on = e.estado === "on"
                return ({ door: on ? "Aberta" : "Fechada", window: on ? "Aberta" : "Fechada", motion: on ? "Movimento" : "Sem movimento",
                          occupancy: on ? "Ocupado" : "Livre", moisture: on ? "Molhado" : "Seco", smoke: on ? "Fumaça!" : "Normal",
                          connectivity: on ? "Conectado" : "Desconectado" })[e.classe] || t
            }
            return t
        }
        if (["scene", "script", "button", "input_button", "automation"].indexOf(e.dominio) !== -1) return "Toque para ativar"
        return e.estado
    }
    function saudar(t) {
        const h = new Date().getHours()
        return t.replace("{saudacao}", h < 5 ? "Boa noite" : h < 12 ? "Bom dia" : h < 19 ? "Boa tarde" : "Boa noite")
                .replace("{nome}", casa.usuario)
    }

    // ---- ligar ao Home Assistant -------------------------------------------------------------------
    Rectangle {
        visible: !casa.ligado
        anchors.centerIn: parent
        width: Math.min(460, parent.width - 60); height: ligar.implicitHeight + 64
        radius: 16; color: janela.cartao; border.color: Tema.rgba(1, 1, 1, 0.07)
        Column {
            id: ligar
            x: 32; y: 32; width: parent.width - 64
            spacing: 14
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: janela.ic("home-assistant"); font.family: "Material Design Icons"; font.pixelSize: 64; color: janela.primaria }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Conectar ao Home Assistant"; color: janela.texto; font.pixelSize: 22; font.weight: Font.DemiBold }
            Text {
                width: parent.width; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter; color: janela.textoSuave; font.pixelSize: 13
                text: "No Home Assistant, abra o seu perfil › Segurança › “Tokens de acesso de longa duração” › Criar token, e cole-o aqui."
            }
            Campo { id: campoUrl; width: parent.width; placeholderText: "Endereço (ex.: homeassistant.local ou 192.168.1.20)"; text: casa.url }
            Campo { id: campoToken; width: parent.width; placeholderText: "Token de acesso"; echoMode: TextInput.Password
                    onAccepted: casa.conectar(campoUrl.text, campoToken.text) }
            Text { visible: casa.erro !== ""; width: parent.width; wrapMode: Text.WordWrap; text: casa.erro; color: Tema.c("#ef5350"); font.pixelSize: 13 }
            Botao { anchors.right: parent.right; texto: casa.ocupado ? "Conectando…" : "Conectar"; principal: true; onClicado: casa.conectar(campoUrl.text, campoToken.text) }
        }
    }

    // ---- a casa ---------------------------------------------------------------------------------------
    Item {
        visible: casa.ligado
        anchors.fill: parent

        // barra lateral, como a do Home Assistant
        Rectangle {
            id: lado
            width: janela.width < 960 ? 64 : 236; height: parent.height
            readonly property bool estreita: width < 100
            color: janela.cartao
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Tema.rgba(1, 1, 1, 0.06) }
            Item {
                width: parent.width; height: 56
                Text { x: 20; anchors.verticalCenter: parent.verticalCenter; text: janela.ic("home-assistant"); font.family: "Material Design Icons"; font.pixelSize: 26; color: janela.primaria }
                Text { x: 64; anchors.verticalCenter: parent.verticalCenter; visible: !lado.estreita; text: casa.nome; color: janela.texto; font.pixelSize: 19; width: parent.width - 76; elide: Text.ElideRight }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Tema.rgba(1, 1, 1, 0.06) }
            }
            Column {
                y: 64; width: parent.width
                Repeater {
                    model: [{ id: "casa", i: "view-dashboard", n: "Visão geral" },
                            { id: "pc", i: "monitor", n: "Este computador" },
                            { id: "copiar", i: "content-copy", n: "Copiar do Home Assistant" },
                            { id: "web", i: "open-in-new", n: "Home Assistant" }]
                    delegate: Item {
                        required property var modelData
                        readonly property bool ativo: janela.separador === modelData.id
                        width: parent.width; height: 48
                        Rectangle {
                            x: 8; width: parent.width - 16; height: 40; anchors.verticalCenter: parent.verticalCenter; radius: 8
                            color: parent.ativo ? Tema.rgba(0.012, 0.663, 0.957, 0.14) : ml.containsMouse ? Tema.rgba(1, 1, 1, 0.05) : "transparent"
                        }
                        Text { x: 20; anchors.verticalCenter: parent.verticalCenter; text: janela.ic(modelData.i); font.family: "Material Design Icons"; font.pixelSize: 24
                               color: parent.ativo ? janela.primaria : janela.textoSuave }
                        Text { x: 64; anchors.verticalCenter: parent.verticalCenter; visible: !lado.estreita; text: modelData.n; font.pixelSize: 14; font.weight: Font.DemiBold
                               color: parent.ativo ? janela.primaria : janela.texto; width: parent.width - 76; elide: Text.ElideRight }
                        MouseArea { id: ml; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: modelData.id === "web" ? casa.abrirNoNavegador() : modelData.id === "copiar" ? dlgImportar.abrir() : janela.separador = modelData.id }
                        ToolTip.visible: lado.estreita && ml.containsMouse; ToolTip.text: modelData.n
                    }
                }
            }
            Row {
                anchors.bottom: parent.bottom; anchors.bottomMargin: 18; x: 22; spacing: 10
                Rectangle { width: 10; height: 10; radius: 5; anchors.verticalCenter: parent.verticalCenter; color: casa.erro !== "" ? Tema.c("#ef5350") : Tema.c("#4caf50") }
                Text { visible: !lado.estreita; text: casa.erro !== "" ? "Sem conexão" : "Conectado"; color: janela.textoSuave; font.pixelSize: 12 }
            }
        }

        // barra do topo: título, os painéis em separadores e o lápis de editar
        Rectangle {
            id: topo
            x: lado.width; width: parent.width - lado.width; height: 56
            color: janela.editar ? Tema.c("#2b2b2b") : Tema.c("#111111")
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Tema.rgba(1, 1, 1, 0.06) }
            Text {
                id: tituloTopo
                x: 20; anchors.verticalCenter: parent.verticalCenter
                text: janela.separador === "pc" ? "Este computador" : janela.editar ? "Editar painel" : casa.nome
                color: janela.texto; font.pixelSize: 20
            }
            ListView {
                id: abas
                visible: janela.separador === "casa"
                x: tituloTopo.x + tituloTopo.width + 28; width: parent.width - x - direita.width - 24; height: parent.height
                orientation: ListView.Horizontal; clip: true; boundsBehavior: Flickable.StopAtBounds
                model: casa.paineis.length + (janela.editar ? 1 : 0)
                delegate: Item {
                    required property int index
                    readonly property bool mais: index >= casa.paineis.length
                    readonly property bool ativo: !mais && janela.painel === index
                    width: mais ? 48 : rot.implicitWidth + 32; height: abas.height
                    Text {
                        id: rot
                        anchors.centerIn: parent
                        text: parent.mais ? janela.ic("plus") : casa.paineis[index].nome
                        font.family: parent.mais ? "Material Design Icons" : "Inter"; font.pixelSize: parent.mais ? 22 : 14; font.weight: Font.DemiBold
                        color: parent.ativo ? janela.primaria : janela.textoSuave
                    }
                    Rectangle { visible: parent.ativo; anchors.bottom: parent.bottom; x: 8; width: parent.width - 16; height: 2; color: janela.primaria }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: parent.mais ? dlgPainel.abrir(-1) : (janela.editar && parent.ativo ? dlgPainel.abrir(index) : janela.painel = index)
                    }
                    ToolTip.visible: janela.editar && ativo && hov.hovered; ToolTip.text: "Clique para renomear"
                    HoverHandler { id: hov }
                }
            }
            Row {
                id: direita
                visible: janela.separador === "casa"
                anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                Botao { visible: janela.editar && casa.paineis.length > 1; texto: "Apagar painel"; perigo: true
                        onClicado: { casa.apagarPainel(janela.painel); janela.painel = 0 } }
                Botao { visible: janela.editar; texto: "Concluído"; principal: true; onClicado: janela.editar = false }
                Rectangle {
                    visible: !janela.editar
                    width: 40; height: 40; radius: 20; color: lp.containsMouse ? Tema.rgba(1, 1, 1, 0.08) : "transparent"
                    Text { anchors.centerIn: parent; text: janela.ic("pencil"); font.family: "Material Design Icons"; font.pixelSize: 22; color: janela.texto }
                    MouseArea { id: lp; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: janela.editar = true }
                    ToolTip.visible: lp.containsMouse; ToolTip.text: "Editar painel"
                }
            }
        }

        // os cartões, em colunas como a vista "alvenaria" do Home Assistant
        Flickable {
            id: rolar
            visible: janela.separador === "casa"
            x: lado.width; y: topo.height; width: parent.width - lado.width; height: parent.height - topo.height
            contentHeight: Math.max(height, grade.height + 110); clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            readonly property var cartoes: casa.paineis.length > janela.painel ? casa.paineis[janela.painel].cartoes : []

            Item {
                id: grade
                x: 16; y: 16; width: rolar.width - 32; height: altura
                property real altura: 0
                property int arrastado: -1
                property int alvo: -1
                // o cartão que fica por baixo de um ponto (para largar o que se arrasta)
                function indiceEm(px, py, fora) {
                    let melhor = -1, dist = Infinity
                    for (let i = 0; i < rep.count; i++) {
                        const it = rep.itemAt(i)
                        if (!it || i === fora) continue
                        if (px >= it.x && px <= it.x + it.width && py >= it.y && py <= it.y + it.height) return i
                        const dx = px - (it.x + it.width / 2), dy = py - (it.y + it.height / 2), d = dx * dx + dy * dy
                        if (d < dist) { dist = d; melhor = i }
                    }
                    return melhor
                }
                readonly property int colunas: Math.max(1, Math.min(4, Math.floor((width + 8) / 318)))
                readonly property real col: (width - (colunas - 1) * 8) / colunas
                onColunasChanged: Qt.callLater(arrumar)
                onWidthChanged: Qt.callLater(arrumar)
                // cada cartão vai para a coluna mais baixa (os largos ocupam várias, onde ficam mais acima)
                function arrumar() {
                    const h = []
                    for (let j = 0; j < colunas; j++) h.push(0)
                    for (let i = 0; i < rep.count; i++) {
                        const it = rep.itemAt(i)
                        if (!it || i === arrastado) continue
                        const w = Math.min(colunas, it.largura)
                        let melhor = 0, melhorY = Infinity
                        for (let j = 0; j + w <= colunas; j++) {
                            const y = Math.max.apply(null, h.slice(j, j + w))
                            if (y < melhorY - 0.5) { melhorY = y; melhor = j }
                        }
                        it.x = melhor * (col + 8); it.y = melhorY; it.width = w * col + (w - 1) * 8
                        for (let j = melhor; j < melhor + w; j++) h[j] = melhorY + it.height + 8
                    }
                    altura = Math.max.apply(null, h)
                }
                Repeater {
                    id: rep
                    model: rolar.cartoes
                    onItemAdded: Qt.callLater(grade.arrumar)
                    onItemRemoved: Qt.callLater(grade.arrumar)
                    delegate: Cartao {
                        id: ct
                        required property var modelData
                        required property int index
                        dados: modelData; indice: index; editar: janela.editar
                        alvo: grade.alvo === index && grade.arrastado !== index
                        height: implicitHeight
                        onHeightChanged: Qt.callLater(grade.arrumar)
                        onPedirApagar: casa.apagarCartao(janela.painel, index)
                        onPedirMover: (para) => casa.moverCartao(janela.painel, index, para)
                        onPedirDuplicar: casa.duplicarCartao(janela.painel, index)
                        onPedirEditar: dlgCartao.abrir(index)
                        // no modo de edição, arrasta-se o cartão para onde se quiser
                        MouseArea {
                            anchors.fill: parent; z: 10
                            enabled: janela.editar
                            cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                            drag.target: ct; drag.threshold: 6
                            onPressed: { ct.z = 100; ct.opacity = 0.85; grade.arrastado = ct.index }
                            onPositionChanged: if (drag.active) grade.alvo = grade.indiceEm(ct.x + ct.width / 2, ct.y + Math.min(ct.height / 2, 60), ct.index)
                            onReleased: {
                                const de = ct.index, para = grade.alvo
                                ct.z = 0; ct.opacity = 1; grade.arrastado = -1; grade.alvo = -1
                                if (para >= 0 && para !== de) casa.moverPara(janela.painel, de, para)
                                else grade.arrumar()
                            }
                            onCanceled: { ct.z = 0; ct.opacity = 1; grade.arrastado = -1; grade.alvo = -1; grade.arrumar() }
                        }
                    }
                }
            }

            Column {
                visible: rolar.cartoes.length === 0
                anchors.horizontalCenter: parent.horizontalCenter; y: 90; spacing: 14
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: janela.ic("view-dashboard-outline"); font.family: "Material Design Icons"; font.pixelSize: 56; color: janela.textoSuave }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: janela.todas.length ? "Este painel está vazio" : "Carregando a casa…"; color: janela.texto; font.pixelSize: 20 }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Monte-o como quiser: luzes, chips, gráficos, câmeras, clima, cenas…"; color: janela.textoSuave }
                Row {
                    visible: janela.todas.length > 0
                    anchors.horizontalCenter: parent.horizontalCenter; spacing: 10
                    Botao { texto: "Adicionar cartão"; icone: "plus"; principal: true; onClicado: { janela.editar = true; dlgCartao.abrir(-1) } }
                    Botao { texto: "Sugerir um painel"; icone: "auto-fix"; onClicado: casa.sugerirPainel(janela.painel) }
                }
            }
        }

        // o botão flutuante de adicionar, como no Home Assistant
        Rectangle {
            visible: janela.editar && janela.separador === "casa"
            anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 24
            width: fab.implicitWidth + 40; height: 56; radius: 16; color: fabM.pressed ? Tema.c("#0288d1") : janela.primaria
            Row {
                id: fab
                anchors.centerIn: parent; spacing: 10
                Text { text: janela.ic("plus"); font.family: "Material Design Icons"; font.pixelSize: 24; color: Tema.c("#ffffff"); anchors.verticalCenter: parent.verticalCenter }
                Text { text: "Adicionar cartão"; color: Tema.c("#ffffff"); font.pixelSize: 14; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
            }
            MouseArea { id: fabM; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: dlgCartao.abrir(-1) }
        }

        // ---- este computador no Home Assistant ----------------------------------------------------------
        Flickable {
            visible: janela.separador === "pc"
            x: lado.width; y: topo.height; width: parent.width - lado.width; height: parent.height - topo.height
            contentHeight: pcCol.height + 60; clip: true
            Column {
                id: pcCol
                x: 24; y: 24; width: Math.min(680, parent.width - 48); spacing: 16
                Rectangle {
                    width: parent.width; height: pcInt.implicitHeight + 40; radius: 12; color: janela.cartao; border.color: Tema.rgba(1, 1, 1, 0.07)
                    Column {
                        id: pcInt
                        x: 20; y: 20; width: parent.width - 40; spacing: 12
                        Row {
                            spacing: 12
                            Forma { icone: janela.ic("monitor"); tinta: casa.agente ? Tema.c("#4caf50") : "" }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                Text { text: "Este computador no Home Assistant"; color: janela.texto; font.pixelSize: 16; font.weight: Font.DemiBold }
                                Text { text: casa.agente ? "Conectado pelo MQTT" : "Desligado"; color: casa.agente ? Tema.c("#66bb6a") : janela.textoSuave; font.pixelSize: 12 }
                            }
                        }
                        Text {
                            width: parent.width; wrapMode: Text.WordWrap; color: janela.textoSuave; font.pixelSize: 13
                            text: "Com o MQTT (Mosquitto) do Home Assistant, este computador aparece como um dispositivo: processador, memória, disco, volume e bateria, e botões para desligar, reiniciar, suspender, bloquear a tela ou silenciar — para usar em automações. Também pode mandar avisos para a tela."
                        }
                        Campo { id: mHost; width: parent.width; placeholderText: "Servidor MQTT (normalmente o endereço do Home Assistant)"; text: casa.mqttHost }
                        Campo { id: mUser; width: parent.width; placeholderText: "Usuário MQTT"; text: casa.mqttUsuario }
                        Campo { id: mSenha; width: parent.width; placeholderText: "Senha MQTT"; echoMode: TextInput.Password }
                        Row {
                            spacing: 10; anchors.right: parent.right
                            Botao { visible: casa.agente; texto: "Desligar"; onClicado: casa.definirAgente(false, "", "", "") }
                            Botao { texto: casa.agente ? "Salvar e reconectar" : "Conectar este computador"; principal: true; onClicado: casa.definirAgente(true, mHost.text, mUser.text, mSenha.text) }
                        }
                        Text { visible: casa.agente; width: parent.width; wrapMode: Text.WordWrap; text: "Procure “CarinaeOS” em Configurações › Dispositivos e serviços › MQTT, no Home Assistant."; color: janela.textoSuave; font.pixelSize: 12 }
                    }
                }
                Rectangle {
                    width: parent.width; height: 76; radius: 12; color: janela.cartao; border.color: Tema.rgba(1, 1, 1, 0.07)
                    Column {
                        x: 20; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 220
                        Text { text: "Conectado a " + casa.nome; color: janela.texto; font.pixelSize: 14; font.weight: Font.DemiBold; width: parent.width; elide: Text.ElideRight }
                        Text { text: casa.url; color: janela.textoSuave; font.pixelSize: 12; width: parent.width; elide: Text.ElideRight }
                    }
                    Botao { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; texto: "Desconectar"; perigo: true; onClicado: casa.desconectar() }
                }
            }
        }
    }

    // ---- novo painel / renomear --------------------------------------------------------------------------
    Popup {
        id: dlgPainel
        property int indice: -1
        function abrir(i) { indice = i; nomeP.text = i >= 0 ? casa.paineis[i].nome : ""; open(); nomeP.forceActiveFocus() }
        function salvar() {
            if (indice >= 0) casa.renomearPainel(indice, nomeP.text)
            else { casa.novoPainel(nomeP.text); janela.painel = casa.paineis.length - 1; janela.editar = true }
            close()
        }
        modal: true; anchors.centerIn: parent; width: 400; padding: 24
        Overlay.modal: Rectangle { color: Tema.rgba(0, 0, 0, 0.55) }
        background: Rectangle { radius: 24; color: Tema.c("#262626") }
        contentItem: Column {
            spacing: 18
            Text { text: dlgPainel.indice >= 0 ? "Renomear painel" : "Novo painel"; color: janela.texto; font.pixelSize: 22 }
            Campo { id: nomeP; width: parent.width; placeholderText: "Ex.: Sala, Quarto, Energia"; onAccepted: dlgPainel.salvar() }
            Row {
                anchors.right: parent.right; spacing: 8
                Botao { texto: "Cancelar"; plano: true; onClicado: dlgPainel.close() }
                Botao { texto: "Salvar"; plano: true; onClicado: dlgPainel.salvar() }
            }
        }
    }

    // ---- os ajustes de uma luz (a janela "mais informações" do Home Assistant) ------------------------------------
    Popup {
        id: dlgLuz
        objectName: "dlgLuz"
        property string eid: ""
        readonly property var e: janela.est[eid] || null
        readonly property bool on: janela.ligadoE(e)
        readonly property string cor: janela.tinta(e) !== "" ? janela.tinta(e) : Tema.c("#ffc107")
        modal: true; anchors.centerIn: parent
        width: 420; height: Math.min(parent.height - 40, lcol.implicitHeight + 48); padding: 24
        Overlay.modal: Rectangle { color: Tema.rgba(0, 0, 0, 0.55) }
        background: Rectangle { radius: 24; color: Tema.c("#262626") }
        contentItem: Flickable {
            contentHeight: lcol.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
            Column {
                id: lcol
                width: parent.width; spacing: 16
                Item {
                    width: parent.width; height: 44
                    Forma { anchors.verticalCenter: parent.verticalCenter; tamanho: 44; icone: janela.ic(janela.iconeDe(dlgLuz.e)); tinta: janela.tinta(dlgLuz.e) }
                    Column {
                        x: 58; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 58 - 56
                        Text { text: dlgLuz.e ? dlgLuz.e.nome : ""; color: janela.texto; font.pixelSize: 18; width: parent.width; elide: Text.ElideRight }
                        Text { text: dlgLuz.e ? (dlgLuz.on && dlgLuz.e.brilho > 0 ? dlgLuz.e.brilho + "%" : janela.estadoTexto(dlgLuz.e)) : ""; color: janela.textoSuave; font.pixelSize: 13 }
                    }
                    Interruptor { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; ligado: dlgLuz.on; onAlternado: casa.alternar(dlgLuz.eid) }
                }
                Barra {
                    width: parent.width; implicitHeight: 56; radius: 16; tinta: dlgLuz.cor; ativa: dlgLuz.e !== null
                    valor: dlgLuz.e && dlgLuz.on ? Math.max(1, dlgLuz.e.brilho) : 0
                    rotulo: "Brilho"
                    onSoltou: (v) => { if (v < 1) { if (dlgLuz.on) casa.alternar(dlgLuz.eid) } else casa.brilho(dlgLuz.eid, v) }
                }
                Barra {
                    visible: janela.temBranco(dlgLuz.e)
                    width: parent.width; implicitHeight: 56; radius: 16; paleta: "branco"; ativa: dlgLuz.on
                    valor: janela.pctBranco(dlgLuz.e)
                    rotulo: dlgLuz.e && dlgLuz.e.kelvin ? "Branco · " + dlgLuz.e.kelvin + " K" : "Branco"
                    onSoltou: (v) => casa.brancoLuz(dlgLuz.eid, janela.kelvinDe(dlgLuz.e, v))
                }
                Roda {
                    visible: janela.temCor(dlgLuz.e)
                    anchors.horizontalCenter: parent.horizontalCenter; width: 240; height: 240; ativa: dlgLuz.e !== null
                    h: dlgLuz.e && dlgLuz.e.hs.length ? dlgLuz.e.hs[0] : 0
                    s: dlgLuz.e && dlgLuz.e.hs.length && dlgLuz.e.modo_cor !== "color_temp" ? dlgLuz.e.hs[1] : 0
                    onEscolheu: (h, sat) => casa.corLuz(dlgLuz.eid, h, sat)
                }
                Flow {    // as cores favoritas, como no Home Assistant
                    visible: janela.temCor(dlgLuz.e) || janela.temBranco(dlgLuz.e)
                    width: parent.width; spacing: 10
                    Repeater {
                        model: (janela.temBranco(dlgLuz.e) ? [{ k: 2700, c: Tema.c("#ffb46b") }, { k: 4000, c: Tema.c("#ffe2c0") }, { k: 6500, c: Tema.c("#e6efff") }] : [])
                               .concat(janela.temCor(dlgLuz.e) ? [{ h: 0, s: 100 }, { h: 30, s: 100 }, { h: 55, s: 100 }, { h: 120, s: 100 },
                                                                   { h: 185, s: 100 }, { h: 230, s: 100 }, { h: 275, s: 100 }, { h: 320, s: 80 }] : [])
                        delegate: Rectangle {
                            required property var modelData
                            width: 34; height: 34; radius: 17
                            color: modelData.c ? modelData.c : Qt.hsla(modelData.h / 360, modelData.s / 100, 0.5, 1)
                            border.width: 2; border.color: fv.containsMouse ? Tema.c("#ffffff") : Tema.rgba(1, 1, 1, 0.2)
                            MouseArea {
                                id: fv; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: modelData.k ? casa.brancoLuz(dlgLuz.eid, Math.max(dlgLuz.e.kmin, Math.min(dlgLuz.e.kmax, modelData.k)))
                                                       : casa.corLuz(dlgLuz.eid, modelData.h, modelData.s)
                            }
                            ToolTip.visible: fv.containsMouse; ToolTip.text: modelData.k ? modelData.k + " K" : "Cor"
                        }
                    }
                }
                Text { visible: dlgLuz.e !== null && (dlgLuz.e.efeitos || []).length > 0; text: "Efeitos"; color: janela.textoSuave; font.pixelSize: 13 }
                Flow {
                    visible: dlgLuz.e !== null && (dlgLuz.e.efeitos || []).length > 0
                    width: parent.width; spacing: 8
                    Repeater {
                        model: dlgLuz.e ? (dlgLuz.e.efeitos || []).slice(0, 40) : []
                        delegate: BotaoM {
                            required property string modelData
                            implicitHeight: 36; texto: modelData; tinta: dlgLuz.e && dlgLuz.e.efeito === modelData ? dlgLuz.cor : ""
                            onClicado: casa.efeitoLuz(dlgLuz.eid, modelData)
                        }
                    }
                }
                Botao { anchors.right: parent.right; texto: "Fechar"; plano: true; onClicado: dlgLuz.close() }
            }
        }
    }

    // ---- escolher uma opção (a fonte do som e TV) ------------------------------------------------------------------
    Popup {
        id: dlgEscolha
        property string titulo: ""
        property var opcoes: []
        property string atual: ""
        property var feito: null
        modal: true; anchors.centerIn: parent
        width: 360; height: Math.min(parent.height - 60, 120 + opcoes.length * 48); padding: 0
        Overlay.modal: Rectangle { color: Tema.rgba(0, 0, 0, 0.55) }
        background: Rectangle { radius: 24; color: Tema.c("#262626") }
        contentItem: Item {
            Text { x: 24; y: 22; width: parent.width - 48; elide: Text.ElideRight; text: dlgEscolha.titulo; color: janela.texto; font.pixelSize: 20 }
            ListView {
                x: 8; y: 64; width: parent.width - 16; height: parent.height - 64 - 12; clip: true
                model: dlgEscolha.opcoes
                ScrollBar.vertical: ScrollBar {}
                delegate: Rectangle {
                    required property string modelData
                    readonly property bool sel: dlgEscolha.atual === modelData
                    width: ListView.view.width; height: 48; radius: 12
                    color: sel ? Tema.rgba(0.012, 0.663, 0.957, 0.16) : eo.containsMouse ? Tema.rgba(1, 1, 1, 0.05) : "transparent"
                    Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: janela.ic(parent.sel ? "radiobox-marked" : "radiobox-blank")
                           font.family: "Material Design Icons"; font.pixelSize: 22; color: parent.sel ? janela.primaria : janela.textoSuave }
                    Text { x: 52; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 64; elide: Text.ElideRight; text: modelData; color: janela.texto }
                    MouseArea { id: eo; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { if (dlgEscolha.feito) dlgEscolha.feito(modelData); dlgEscolha.close() } }
                }
            }
        }
    }

    // ---- adicionar / editar cartão (o seletor de cartões do Home Assistant) -----------------------------------
    Popup {
        id: dlgCartao
        objectName: "dlgCartao"
        property int indice: -1
        property string tipo: "botao"
        property var escolhidas: []
        property int largura: 1
        property string estilo: ""
        property string alinhar: ""
        readonly property var info: casa.tipos.find(t => t.id === tipo) || casa.tipos[0]
        function abrir(i) {
            indice = i
            if (i >= 0) {
                const c = casa.paineis[janela.painel].cartoes[i]
                tipo = c.tipo; escolhidas = c.ents.slice(); largura = c.largura; tituloC.text = c.titulo
                estilo = c.estilo || ""; alinhar = c.alinhar || ""
                minC.text = c.minimo !== undefined ? String(c.minimo) : ""; maxC.text = c.maximo !== undefined ? String(c.maximo) : ""
            } else { tipo = "botao"; escolhidas = []; largura = 1; tituloC.text = ""; estilo = ""; alinhar = ""; minC.text = ""; maxC.text = "" }
            procura.text = ""
            open()
        }
        function opcoes() {
            const o = { estilo: estilo, alinhar: alinhar }
            if (tipo === "medidor") {
                if (minC.text !== "" && !isNaN(parseFloat(minC.text))) o.minimo = parseFloat(minC.text.replace(",", "."))
                if (maxC.text !== "" && !isNaN(parseFloat(maxC.text))) o.maximo = parseFloat(maxC.text.replace(",", "."))
            }
            return o
        }
        function alternarEnt(eid) {
            const l = escolhidas.slice(), k = l.indexOf(eid)
            if (k >= 0) l.splice(k, 1)
            else if (info.max === 1) { l.length = 0; l.push(eid) }
            else if (info.max === 0 || l.length < info.max) l.push(eid)
            escolhidas = l
        }
        modal: true; anchors.centerIn: parent
        width: Math.min(parent.width - 60, 900); height: Math.min(parent.height - 60, 660); padding: 0
        Overlay.modal: Rectangle { color: Tema.rgba(0, 0, 0, 0.55) }
        background: Rectangle { radius: 24; color: Tema.c("#262626") }
        contentItem: Item {
            Text { x: 24; y: 22; text: dlgCartao.indice >= 0 ? "Editar cartão" : "Adicionar cartão"; color: janela.texto; font.pixelSize: 22 }
            // os tipos de cartão
            ListView {
                id: colTipos
                x: 12; y: 66; width: 270; height: parent.height - 66 - 12; clip: true; spacing: 2
                model: casa.tipos
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool sel: dlgCartao.tipo === modelData.id
                    width: 262; height: 52; radius: 12
                    color: sel ? Tema.rgba(0.012, 0.663, 0.957, 0.16) : (tm.containsMouse ? Tema.rgba(1, 1, 1, 0.05) : "transparent")
                    Text { x: 12; anchors.verticalCenter: parent.verticalCenter; text: janela.ic(modelData.icone); font.family: "Material Design Icons"; font.pixelSize: 22
                           color: parent.sel ? janela.primaria : janela.textoSuave }
                    Column {
                        x: 48; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 56
                        Text { text: modelData.nome; color: parent.parent.sel ? janela.primaria : janela.texto; font.pixelSize: 14; font.weight: Font.DemiBold }
                        Text { text: modelData.desc; color: janela.textoSuave; font.pixelSize: 11; width: parent.width; elide: Text.ElideRight }
                    }
                    MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (dlgCartao.tipo !== modelData.id) dlgCartao.estilo = modelData.estilos ? modelData.estilos[0][0] : ""
                                    dlgCartao.tipo = modelData.id
                                    if (modelData.max === 1 && dlgCartao.escolhidas.length > 1) dlgCartao.escolhidas = dlgCartao.escolhidas.slice(0, 1)
                                } }
                }
            }
            Rectangle { x: 294; y: 66; width: 1; height: parent.height - 78; color: Tema.rgba(1, 1, 1, 0.08) }
            // entidades e opções
            Item {
                x: 312; y: 66; width: parent.width - 336; height: parent.height - 66 - 20
                Column {
                    id: opc
                    width: parent.width; spacing: 12
                    Campo { id: tituloC; width: parent.width
                            placeholderText: dlgCartao.tipo === "texto" ? "Texto: {saudacao}, {nome} ou modelos do HA como {{ states('sensor.x') }}"
                                           : dlgCartao.tipo === "imagem" ? "Endereço da imagem (https://… ou /local/foto.jpg do HA)"
                                           : dlgCartao.tipo === "relogio" ? "Legenda (opcional)" : "Nome ou título (opcional)" }
                    Row {
                        visible: !!dlgCartao.info.estilos || dlgCartao.tipo === "texto" || dlgCartao.tipo === "chips"
                        spacing: 8
                        Text { text: "Modelo"; color: janela.textoSuave; anchors.verticalCenter: parent.verticalCenter; rightPadding: 4 }
                        Repeater {
                            model: dlgCartao.info.estilos || []
                            delegate: Pilula { required property var modelData; texto: modelData[1]; sel: dlgCartao.estilo === modelData[0]; onClicado: dlgCartao.estilo = modelData[0] }
                        }
                        Item { width: 12; height: 1; visible: dlgCartao.tipo === "texto" || dlgCartao.tipo === "chips" }
                        Repeater {
                            model: dlgCartao.tipo === "texto" || dlgCartao.tipo === "chips" ? [["", "format-align-left"], ["centro", "format-align-center"], ["direita", "format-align-right"]] : []
                            delegate: Pilula { required property var modelData; icone: modelData[1]; sel: dlgCartao.alinhar === modelData[0]; onClicado: dlgCartao.alinhar = modelData[0] }
                        }
                    }
                    Row {
                        visible: dlgCartao.tipo === "medidor"; spacing: 8; width: parent.width
                        Campo { id: minC; width: (parent.width - 8) / 2; placeholderText: "Mínimo (0)" }
                        Campo { id: maxC; width: (parent.width - 8) / 2; placeholderText: "Máximo (automático)" }
                    }
                    Row {
                        spacing: 8
                        Text { text: "Largura"; color: janela.textoSuave; anchors.verticalCenter: parent.verticalCenter; rightPadding: 4 }
                        Repeater {
                            model: [1, 2, 3, 4]
                            delegate: Rectangle {
                                required property int modelData
                                readonly property bool sel: dlgCartao.largura === modelData
                                width: 48; height: 32; radius: 16
                                color: sel ? Tema.rgba(0.012, 0.663, 0.957, 0.2) : Tema.rgba(1, 1, 1, 0.06)
                                border.width: sel ? 1 : 0; border.color: janela.primaria
                                Text { anchors.centerIn: parent; text: modelData + "×"; color: parent.sel ? janela.primaria : janela.texto; font.weight: Font.DemiBold }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: dlgCartao.largura = modelData }
                            }
                        }
                    }
                    Campo { id: procura; visible: dlgCartao.info.max !== 0; width: parent.width; placeholderText: "Procurar aparelho ou sensor…" }
                    Text {
                        visible: dlgCartao.info.max !== 0; color: janela.textoSuave; font.pixelSize: 12
                        text: dlgCartao.info.max === 1 ? "Escolha um." : "Escolha até " + dlgCartao.info.max + " (" + dlgCartao.escolhidas.length + " escolhidos)."
                    }
                }
                ListView {
                    visible: dlgCartao.info.max !== 0
                    anchors.top: opc.bottom; anchors.topMargin: 6; anchors.bottom: botoes.top; anchors.bottomMargin: 12
                    width: parent.width; clip: true; spacing: 2
                    ScrollBar.vertical: ScrollBar {}
                    model: janela.todas.filter(e => (dlgCartao.info.dominios.length === 0 || dlgCartao.info.dominios.indexOf(e.dominio) !== -1)
                                              && (procura.text === "" || (e.nome + " " + e.id).toLowerCase().indexOf(procura.text.toLowerCase()) !== -1))
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool marcado: dlgCartao.escolhidas.indexOf(modelData.id) !== -1
                        width: ListView.view.width - 12; height: 48; radius: 10
                        color: marcado ? Tema.rgba(0.012, 0.663, 0.957, 0.16) : (em.containsMouse ? Tema.rgba(1, 1, 1, 0.05) : "transparent")
                        Text { x: 12; anchors.verticalCenter: parent.verticalCenter; text: janela.ic(marcado ? "checkbox-marked" : "checkbox-blank-outline")
                               font.family: "Material Design Icons"; font.pixelSize: 22; color: marcado ? janela.primaria : janela.textoSuave }
                        Column {
                            x: 46; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 56
                            Text { text: modelData.nome; color: janela.texto; width: parent.width; elide: Text.ElideRight }
                            Text { text: modelData.id; color: janela.textoSuave; font.pixelSize: 11; width: parent.width; elide: Text.ElideRight }
                        }
                        MouseArea { id: em; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: dlgCartao.alternarEnt(modelData.id) }
                    }
                }
                Row {
                    id: botoes
                    anchors.bottom: parent.bottom; anchors.right: parent.right; spacing: 8
                    Botao { texto: "Cancelar"; plano: true; onClicado: dlgCartao.close() }
                    Botao {
                        texto: dlgCartao.indice >= 0 ? "Salvar" : "Adicionar"; principal: true
                        ativo: dlgCartao.info.semTexto || (dlgCartao.info.max === 0 ? tituloC.text !== "" : dlgCartao.escolhidas.length > 0)
                        onClicado: {
                            if (dlgCartao.indice >= 0) casa.editarCartao(janela.painel, dlgCartao.indice, dlgCartao.tipo, tituloC.text, dlgCartao.escolhidas, dlgCartao.largura, dlgCartao.opcoes())
                            else casa.adicionarCartao(janela.painel, dlgCartao.tipo, tituloC.text, dlgCartao.escolhidas, dlgCartao.largura, dlgCartao.opcoes())
                            dlgCartao.close()
                        }
                    }
                }
            }
        }
    }

    // ---- copiar um painel do Home Assistant (só o visual; o HA continua a mandar nos aparelhos) -------------------
    Popup {
        id: dlgImportar
        objectName: "dlgImportar"
        function abrir() { substituir.ligado = false; casa.listarHA(); open() }
        modal: true; anchors.centerIn: parent
        width: Math.min(parent.width - 60, 520); height: Math.min(parent.height - 60, impCol.implicitHeight + 48); padding: 24
        Overlay.modal: Rectangle { color: Tema.rgba(0, 0, 0, 0.55) }
        background: Rectangle { radius: 24; color: Tema.c("#262626") }
        contentItem: Column {
            id: impCol
            spacing: 14
            Text { text: "Copiar do Home Assistant"; color: janela.texto; font.pixelSize: 22 }
            Text {
                width: parent.width; wrapMode: Text.WordWrap; color: janela.textoSuave; font.pixelSize: 13
                text: "Traz os separadores e os cartões de um painel do Home Assistant para o Casa, onde pode mudá-los à vontade. Só a parte visual é copiada: aparelhos, automações e o painel original continuam iguais no Home Assistant."
            }
            Repeater {
                model: casa.haPaineis
                delegate: Rectangle {
                    required property var modelData
                    width: impCol.width; height: 56; radius: 12; color: Tema.rgba(1, 1, 1, 0.04)
                    Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: janela.ic("view-dashboard"); font.family: "Material Design Icons"; font.pixelSize: 22; color: janela.primaria }
                    Text { x: 50; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 50 - cp.width - 24; elide: Text.ElideRight
                           text: modelData.titulo; color: janela.texto; font.pixelSize: 15 }
                    Botao { id: cp; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                            texto: "Copiar"; icone: "content-copy"; onClicado: casa.importarHA(modelData.url || "", substituir.ligado) }
                }
            }
            Row {
                spacing: 12
                Interruptor { id: substituir; anchors.verticalCenter: parent.verticalCenter; onAlternado: ligado = !ligado }
                Text { anchors.verticalCenter: parent.verticalCenter; text: "Substituir os painéis do Casa (em vez de acrescentar)"; color: janela.texto; font.pixelSize: 13 }
            }
            Text { visible: casa.haMsg !== ""; width: parent.width; wrapMode: Text.WordWrap; text: casa.haMsg; font.pixelSize: 13
                   color: casa.haMsg.startsWith("✓") ? Tema.c("#66bb6a") : casa.haMsg.startsWith("Não") ? Tema.c("#ef5350") : janela.textoSuave }
            Botao { anchors.right: parent.right; texto: "Fechar"; plano: true; onClicado: { dlgImportar.close(); janela.painel = Math.min(janela.painel, casa.paineis.length - 1) } }
        }
    }

    // ---- peças comuns ---------------------------------------------------------------------------------------
    component Pilula: Rectangle {
        id: pl
        property string texto: ""
        property string icone: ""
        property bool sel: false
        signal clicado()
        width: (icone !== "" ? 44 : lp2.implicitWidth + 28); height: 32; radius: 16
        color: sel ? Tema.rgba(0.012, 0.663, 0.957, 0.2) : Tema.rgba(1, 1, 1, 0.06)
        border.width: sel ? 1 : 0; border.color: janela.primaria
        Text { id: lp2; anchors.centerIn: parent; text: pl.icone !== "" ? janela.ic(pl.icone) : pl.texto
               font.family: pl.icone !== "" ? "Material Design Icons" : "Inter"; font.pixelSize: pl.icone !== "" ? 18 : 13; font.weight: Font.DemiBold
               color: pl.sel ? janela.primaria : janela.texto }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pl.clicado() }
    }
    component Campo: TextField {
        color: janela.texto; placeholderTextColor: janela.textoSuave; selectByMouse: true
        leftPadding: 14; rightPadding: 14; topPadding: 14; bottomPadding: 14
        background: Rectangle {
            radius: 8; color: Tema.rgba(1, 1, 1, 0.05)
            Rectangle { anchors.bottom: parent.bottom; x: 0; width: parent.width; height: parent.parent.activeFocus ? 2 : 1
                        color: parent.parent.activeFocus ? janela.primaria : Tema.rgba(1, 1, 1, 0.3) }
        }
    }
    component Botao: Rectangle {
        id: bo
        property string texto: ""
        property string icone: ""
        property bool principal: false
        property bool plano: false
        property bool perigo: false
        property bool ativo: true
        signal clicado()
        implicitWidth: lb.implicitWidth + 32; implicitHeight: 40; radius: 20
        opacity: ativo ? 1 : 0.4
        color: principal ? (mb.pressed ? Tema.c("#0288d1") : janela.primaria)
             : plano ? (mb.containsMouse ? Tema.rgba(0.012, 0.663, 0.957, 0.1) : "transparent")
             : (mb.containsMouse ? Tema.rgba(1, 1, 1, 0.1) : Tema.rgba(1, 1, 1, 0.06))
        border.width: !principal && !plano ? 1 : 0; border.color: perigo ? Tema.rgba(0.94, 0.33, 0.31, 0.5) : Tema.rgba(1, 1, 1, 0.15)
        Row {
            id: lb
            anchors.centerIn: parent; spacing: 6
            Text { visible: bo.icone !== ""; text: janela.ic(bo.icone); font.family: "Material Design Icons"; font.pixelSize: 18; anchors.verticalCenter: parent.verticalCenter
                   color: bo.principal ? Tema.c("#ffffff") : janela.primaria }
            Text { text: bo.texto; font.pixelSize: 14; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter
                   color: bo.principal ? Tema.c("#ffffff") : bo.perigo ? Tema.c("#ef5350") : bo.plano ? janela.primaria : janela.texto }
        }
        MouseArea { id: mb; anchors.fill: parent; enabled: bo.ativo; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: bo.clicado() }
    }
}
