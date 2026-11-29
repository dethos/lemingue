import QtQuick 2.7
import Lomiri.Components 1.3

Row {
    id: voteRow

    property int score: 0
    property int myVote: 0
    property bool interactive: true

    signal upvote()
    signal downvote()

    height: units.gu(4)
    spacing: units.gu(1)

    AbstractButton {
        width: units.gu(5)
        height: parent.height
        enabled: voteRow.interactive
        Accessible.name: i18n.tr("Upvote")
        onClicked: voteRow.upvote()

        Icon {
            anchors.centerIn: parent
            width: units.gu(2.5)
            height: width
            name: "thumb-up"
            color: voteRow.myVote === 1
                ? theme.palette.normal.positive
                : theme.palette.normal.backgroundSecondaryText
        }
    }

    Label {
        anchors.verticalCenter: parent.verticalCenter
        text: voteRow.score
        font.weight: Font.DemiBold
        color: voteRow.myVote === 1
            ? theme.palette.normal.positive
            : voteRow.myVote === -1
                ? theme.palette.normal.negative
                : theme.palette.normal.backgroundSecondaryText
    }

    AbstractButton {
        width: units.gu(5)
        height: parent.height
        enabled: voteRow.interactive
        Accessible.name: i18n.tr("Downvote")
        onClicked: voteRow.downvote()

        Icon {
            anchors.centerIn: parent
            width: units.gu(2.5)
            height: width
            name: "thumb-down"
            color: voteRow.myVote === -1
                ? theme.palette.normal.negative
                : theme.palette.normal.backgroundSecondaryText
        }
    }
}
