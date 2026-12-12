import QtQuick 2.7
import Lomiri.Components 1.3

Column {
    id: composer

    property string placeholderText: ""
    property string submitText: i18n.tr("Post")
    property bool busy: false

    signal submit(string text)
    signal cancel()
    signal opened()

    spacing: units.gu(1)

    onVisibleChanged: {
        if (!visible) return
        input.text = ""
        input.forceActiveFocus()
        composer.opened()
    }

    TextArea {
        id: input
        width: parent.width
        height: units.gu(12)
        placeholderText: composer.placeholderText
        enabled: !composer.busy
    }

    Row {
        anchors.right: parent.right
        spacing: units.gu(1)

        Button {
            text: i18n.tr("Cancel")
            enabled: !composer.busy
            onClicked: composer.cancel()
        }

        Button {
            text: composer.submitText
            enabled: !composer.busy && input.text.trim() !== ""
            onClicked: composer.submit(input.text)
        }
    }
}
