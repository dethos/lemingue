import QtQuick 2.7
import Lomiri.Components 1.3

ListItem {
    id: root

    property string kind: ""
    property string key: ""
    property string creator: ""
    property string creatorHandle: ""
    property string community: ""
    property string title: ""
    property string body: ""
    property string published: ""
    property bool unread: false
    property bool hasPost: false
    property int score: 0
    property int myVote: 0
    property bool voting: false
    property bool marking: false
    property bool showComposer: false
    property bool posting: false
    property string baseUrl: ""

    signal voteRequested(int pressed)
    signal replyRequested()
    signal readRequested()
    signal openRequested()
    signal userRequested()
    signal submit(string text)
    signal cancelReply()
    signal composerOpened(var composer)

    height: content.height + units.gu(3)
    divider.visible: true
    color: root.unread ? theme.palette.normal.base : "transparent"

    onClicked: {
        if (root.hasPost) root.openRequested()
    }

    function escapeHtml(value) {
        return String(value === undefined || value === null ? "" : value)
            .replace(/&/g, "&amp;")
            .replace(/</g, "&lt;")
            .replace(/>/g, "&gt;")
    }

    function kindLabel() {
        if (root.kind === "reply") return i18n.tr("Reply")
        if (root.kind === "mention") return i18n.tr("Mention")
        return i18n.tr("Private message")
    }

    Column {
        id: content
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            topMargin: units.gu(1.5)
            leftMargin: units.gu(2)
            rightMargin: units.gu(2)
        }
        spacing: units.gu(1)

        Item {
            width: parent.width
            height: Math.max(headerRow.height, markRead.height)

            Row {
                id: headerRow
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - (markRead.visible
                    ? markRead.width + units.gu(1) : 0)
                spacing: units.gu(1)

                Item {
                    width: units.gu(1)
                    height: units.gu(2)

                    Rectangle {
                        anchors.centerIn: parent
                        width: units.gu(1)
                        height: width
                        radius: width / 2
                        color: theme.palette.normal.positive
                        opacity: root.unread ? 1 : 0
                    }
                }

                Label {
                    text: root.kindLabel()
                    fontSize: "small"
                    font.weight: Font.DemiBold
                    color: theme.palette.normal.backgroundSecondaryText
                }

                Label {
                    width: parent.width - x
                    text: root.creatorHandle
                        ? "<a href=\"user\">" + root.escapeHtml(root.creator) + "</a>"
                        : root.escapeHtml(root.creator)
                    textFormat: Text.StyledText
                    linkColor: theme.palette.normal.backgroundSecondaryText
                    fontSize: "small"
                    elide: Text.ElideRight
                    color: theme.palette.normal.backgroundSecondaryText
                    onLinkActivated: root.userRequested()
                }
            }

            AbstractButton {
                id: markRead
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: units.gu(5)
                height: units.gu(4)
                visible: root.unread
                enabled: !root.marking
                Accessible.name: i18n.tr("Mark as read")
                onClicked: root.readRequested()

                Icon {
                    anchors.centerIn: parent
                    width: units.gu(2)
                    height: width
                    name: "ok"
                    color: theme.palette.normal.backgroundSecondaryText
                }
            }
        }

        Label {
            width: parent.width
            visible: text !== ""
            text: root.title
            maximumLineCount: 2
            elide: Text.ElideRight
            font.weight: Font.DemiBold
        }

        Label {
            width: parent.width
            visible: text !== ""
            text: root.community
            elide: Text.ElideRight
            fontSize: "small"
            color: theme.palette.normal.backgroundSecondaryText
        }

        MarkdownLabel {
            width: parent.width
            markdown: root.body
            baseUrl: root.baseUrl
        }

        Row {
            height: units.gu(4)
            spacing: units.gu(1)

            VoteButtons {
                visible: root.kind !== "message"
                score: root.score
                myVote: root.myVote
                interactive: !root.voting
                onUpvote: root.voteRequested(1)
                onDownvote: root.voteRequested(-1)
            }

            AbstractButton {
                width: units.gu(5)
                height: parent.height
                enabled: !root.posting
                Accessible.name: i18n.tr("Reply")
                onClicked: root.replyRequested()

                Icon {
                    anchors.centerIn: parent
                    width: units.gu(2.5)
                    height: width
                    name: "message"
                    color: theme.palette.normal.backgroundSecondaryText
                }
            }
        }

        CommentComposer {
            id: composer
            width: parent.width
            visible: root.showComposer
            placeholderText: root.kind === "message"
                ? i18n.tr("Reply to %1").arg(root.creator)
                : i18n.tr("Reply to this comment")
            submitText: root.kind === "message" ? i18n.tr("Send") : i18n.tr("Post")
            busy: root.posting
            onSubmit: root.submit(text)
            onCancel: root.cancelReply()
            onOpened: root.composerOpened(composer)
        }
    }
}
