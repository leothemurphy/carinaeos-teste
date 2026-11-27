// CarinaeOS — o teclado no ecrã do ecrã de entrada (o teclado virtual do Qt, em português).
// Só é carregado quando se carrega em "⌨ Teclado"; precisa do qt6-virtualkeyboard-plugin.
import QtQuick
import QtQuick.VirtualKeyboard
import QtQuick.VirtualKeyboard.Settings

InputPanel {
    id: painel
    active: true
    visible: true
    Component.onCompleted: {
        VirtualKeyboardSettings.activeLocales = ["pt_PT", "en_US"];
        VirtualKeyboardSettings.locale = "pt_PT";
    }
}
