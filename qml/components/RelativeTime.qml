import QtQuick 2.7
import Lomiri.Components 1.3
import Lomiri.Components.Popups 1.3
import "../core/time.js" as Time

Label {
    id: root

    property string published: ""

    text: Time.relative(published)
    visible: text !== ""
    fontSize: "small"
    color: theme.palette.normal.backgroundSecondaryText

    MouseArea {
        anchors.fill: parent
        onClicked: PopupUtils.open(Qt.resolvedUrl("ExactTimePopover.qml"),
                                   root, { published: root.published })
    }
}
