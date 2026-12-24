import QtQuick 2.7
import Lomiri.Components 1.3
import Lomiri.Components.Popups 1.3
import "../core/time.js" as Time

Popover {
    id: popover

    property string published: ""
    contentWidth: units.gu(30)

    Label {
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
        }
        text: {
            var time = Time.parse(popover.published)
            return isFinite(time)
                ? Qt.formatDateTime(new Date(time), "d MMMM yyyy, HH:mm")
                : ""
        }
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
    }
}
