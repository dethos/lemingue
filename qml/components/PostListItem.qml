import QtQuick 2.7
import Lomiri.Components 1.3
import "../core/markdown.js" as Markdown
import "../core/posts.js" as Posts

ListItem {
    id: root

    property string title: ""
    property string body: ""
    property string url: ""
    property string thumbnail: ""
    property string community: ""
    property int communityId: 0
    property string creator: ""
    property string creatorHandle: ""
    property string published: ""
    property int score: 0
    property int myVote: 0
    property int commentCount: 0
    property bool voting: false
    property bool pageBreak: false

    signal voteRequested(int pressed)
    signal commentsRequested()
    signal communityRequested()
    signal userRequested(string username)
    signal linkRequested()

    height: postColumn.height + units.gu(4) + (root.pageBreak ? units.gu(2) : 0)
    divider.visible: true

    // A short line in its own strip above the row, so it never sits under the
    // title. The extra top space is only added on the first row of a page.
    Rectangle {
        anchors {
            top: parent.top
            horizontalCenter: parent.horizontalCenter
            topMargin: units.gu(0.75)
        }
        width: units.gu(6)
        height: units.dp(2)
        radius: height / 2
        visible: root.pageBreak
        color: theme.palette.normal.backgroundSecondaryText
        opacity: 0.6
    }

    onClicked: {
        if (root.url) root.linkRequested()
        else root.commentsRequested()
    }

    function escapeHtml(value) {
        return String(value === undefined || value === null ? "" : value)
            .replace(/&/g, "&amp;")
            .replace(/</g, "&lt;")
            .replace(/>/g, "&gt;")
    }

    function metaText() {
        var community = root.community
            ? (root.communityId
                ? "<a href=\"community\">" + escapeHtml(root.community) + "</a>"
                : escapeHtml(root.community))
            : ""
        var domain = escapeHtml(Posts.domain(root.url))
        var creator = root.creator
            ? (root.creatorHandle
                ? "<a href=\"user\">" + escapeHtml(root.creator) + "</a>"
                : escapeHtml(root.creator))
            : ""

        var text = community
        if (domain) text = text ? text + " (" + domain + ")" : domain
        if (creator) text = text ? text + " by " + creator : creator
        return text
    }

    Image {
        id: thumbnail
        anchors {
            top: postColumn.top
            bottom: postColumn.bottom
            left: parent.left
            leftMargin: units.gu(2)
        }
        width: Math.min(units.gu(14), root.width / 3)
        visible: root.thumbnail !== ""
        source: root.thumbnail
        sourceSize.width: width
        sourceSize.height: height
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        clip: true
    }

    Column {
        id: postColumn
        anchors {
            top: parent.top
            left: thumbnail.visible ? thumbnail.right : parent.left
            right: parent.right
            topMargin: units.gu(2) + (root.pageBreak ? units.gu(2) : 0)
            leftMargin: units.gu(2)
            rightMargin: units.gu(2)
        }
        spacing: units.gu(1)

        Label {
            width: parent.width
            text: root.title
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            font.weight: Font.DemiBold
        }

        Row {
            width: parent.width
            spacing: units.gu(0.35)

            Label {
                id: metaLabel
                width: Math.min(implicitWidth, parent.width -
                    (relativeTime.visible
                        ? relativeTime.width + parent.spacing : 0))
                visible: text !== ""
                text: metaText()
                textFormat: Text.StyledText
                linkColor: theme.palette.normal.backgroundText
                elide: Text.ElideRight
                fontSize: "small"
                color: theme.palette.normal.backgroundSecondaryText

                onLinkActivated: {
                    if (link === "user") root.userRequested(root.creatorHandle)
                    else root.communityRequested()
                }
            }

            RelativeTime {
                id: relativeTime
                published: root.published
            }
        }

        // shortcut: feed previews stay plain text to keep rows compact; the
        // full post renders Markdown on its page.
        Label {
            width: parent.width
            visible: text !== ""
            text: Markdown.preview(root.body)
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            fontSize: "small"
            color: theme.palette.normal.backgroundSecondaryText
        }

        Row {
            height: units.gu(4)
            spacing: units.gu(1)

            VoteButtons {
                score: root.score
                myVote: root.myVote
                interactive: !root.voting
                onUpvote: root.voteRequested(1)
                onDownvote: root.voteRequested(-1)
            }

            AbstractButton {
                width: units.gu(8)
                height: parent.height
                Accessible.name: i18n.tr("Comments")
                onClicked: root.commentsRequested()

                Row {
                    anchors.centerIn: parent
                    spacing: units.gu(0.5)

                    Icon {
                        width: units.gu(2.5)
                        height: width
                        name: "message"
                        color: theme.palette.normal.backgroundSecondaryText
                    }

                    Label {
                        text: root.commentCount
                        fontSize: "small"
                        color: theme.palette.normal.backgroundSecondaryText
                    }
                }
            }
        }
    }
}
