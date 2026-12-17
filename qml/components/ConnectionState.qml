import QtQuick 2.7
import Lomiri.Components 1.3

// Calm, non-blocking empty state for connection and server problems.
Column {
    id: root

    property string text: ""

    signal retryRequested()

    z: 1
    spacing: units.gu(2)

    Item {
        width: root.width
        height: units.gu(10)

        Icon {
            anchors.centerIn: parent
            width: parent.height
            height: width
            name: "network-wired-error"
            color: theme.palette.normal.backgroundSecondaryText
        }
    }

    Item {
        width: root.width
        height: message.height

        Label {
            id: message
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.width, units.gu(35))
            text: root.text
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            color: theme.palette.normal.backgroundSecondaryText
        }
    }

    Item {
        width: root.width
        height: retry.height

        Button {
            id: retry
            anchors.horizontalCenter: parent.horizontalCenter
            text: i18n.tr("Try again")
            onClicked: root.retryRequested()
        }
    }
}
