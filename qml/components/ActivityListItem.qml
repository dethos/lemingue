import QtQuick 2.7
import Lomiri.Components 1.3
import "../core/markdown.js" as Markdown
import "../core/posts.js" as Posts

ListItem {
    id: root

    property string kind: "post"
    property string title: ""
    property string body: ""
    property string url: ""
    property string community: ""
    property int communityId: 0
    property string postTitle: ""
    property string published: ""
    property int score: 0
    property int myVote: 0
    property int commentCount: 0
    property bool voting: false
    property string baseUrl: ""

    readonly property bool isPost: kind === "post"

    signal voteRequested(int pressed)
    signal commentsRequested()
    signal communityRequested()
    signal linkRequested()

    height: content.height + units.gu(4)
    divider.visible: true

    onClicked: {
        if (root.isPost && root.url) root.linkRequested()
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
            ? "<a href=\"community\">" + escapeHtml(root.community) + "</a>"
            : ""
        if (!root.isPost) {
            return community ? "Comment in " + community : "Comment"
        }
        var domain = escapeHtml(Posts.domain(root.url))
        var text = community
        if (domain) text = text ? text + " (" + domain + ")" : domain
        return text
    }

    Column {
        id: content
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            topMargin: units.gu(2)
            leftMargin: units.gu(2)
            rightMargin: units.gu(2)
        }
        spacing: units.gu(1)

        Label {
            width: parent.width
            visible: root.isPost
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
                    (activityTime.visible
                        ? activityTime.width + parent.spacing : 0))
                visible: text !== ""
                text: root.metaText()
                textFormat: Text.StyledText
                linkColor: theme.palette.normal.backgroundText
                elide: Text.ElideRight
                fontSize: "small"
                color: theme.palette.normal.backgroundSecondaryText

                onLinkActivated: root.communityRequested()
            }

            RelativeTime {
                id: activityTime
                published: root.published
            }
        }

        Label {
            width: parent.width
            visible: !root.isPost && root.postTitle !== ""
            text: root.postTitle
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            font.weight: Font.DemiBold
        }

        // Post previews stay plain text to keep rows compact; comments render
        // Markdown like they do on the comments page.
        Label {
            width: parent.width
            visible: root.isPost && text !== ""
            text: Markdown.preview(root.body)
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            fontSize: "small"
            color: theme.palette.normal.backgroundSecondaryText
        }

        MarkdownLabel {
            width: parent.width
            visible: !root.isPost
            markdown: root.body
            baseUrl: root.baseUrl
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
                visible: root.isPost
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
