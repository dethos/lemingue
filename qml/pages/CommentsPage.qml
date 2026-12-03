import QtQuick 2.7
import Lomiri.Components 1.3
import "../core/api.js" as Api
import "../core/comments.js" as Comments
import "../core/posts.js" as Posts
import "../components"

Page {
    id: page

    property var account
    property int postId: 0
    property string postTitle: ""
    property string postBody: ""
    property string postUrl: ""
    property int postScore: 0
    property int postMyVote: 0
    property bool postVoting: false

    property int replyTarget: -1
    property bool posting: false
    property var activeComposer: null
    property bool loading: false
    property string error: ""

    readonly property string markdownBase: account ? Api.normalizeInstance(account.instance) + "/" : ""

    // Root comments sit one step in from the post; deeper replies indent
    // further, capped so the text keeps a usable width.
    // shortcut: deeper replies share the deepest indent once the cap is reached.
    readonly property int maxIndent: 6
    readonly property int commentIndent: units.gu(4)

    function indentFor(depth) {
        return page.commentIndent + Math.min(depth, page.maxIndent) * units.gu(2.5)
    }

    // ListModel rows are live objects; copy them before clearing the model.
    function commentData(item) {
        return {
            commentId: item.commentId,
            body: item.body,
            creator: item.creator,
            path: item.path,
            depth: item.depth,
            score: item.score,
            myVote: item.myVote,
            voting: item.voting === true
        }
    }

    function load() {
        if (!account || !account.token) return
        page.loading = true
        page.error = ""
        commentModel.clear()
        Api.comments(page.account.instance, page.account.token, page.postId,
                     function(commentsError, views) {
            page.loading = false
            if (commentsError) {
                page.error = commentsError
                return
            }
            var items = []
            for (var i = 0; i < views.length; i++) {
                items.push(Comments.toItem(views[i]))
            }
            var ordered = Comments.threaded(items)
            for (var j = 0; j < ordered.length; j++) {
                commentModel.append(ordered[j])
            }
        })
    }

    function votePost(pressed) {
        if (page.postVoting || !page.postId) return

        page.error = ""
        page.postVoting = true
        Api.vote(page.account.instance, page.account.token, page.postId,
                 Posts.nextVote(page.postMyVote, pressed),
                 function(voteError, view) {
            page.postVoting = false
            if (voteError) {
                page.error = voteError
                return
            }
            var item = Posts.toItem(view)
            page.postScore = item.score
            page.postMyVote = item.myVote
        })
    }

    function openReply(target) {
        if (page.posting) return
        page.error = ""
        page.activeComposer = null
        page.replyTarget = target
        if (target === 0) {
            Qt.callLater(function() {
                page.revealComposer(postComposer)
            })
        }
    }

    function closeReply() {
        if (page.posting) return
        page.replyTarget = -1
        page.activeComposer = null
    }

    function centerComposer() {
        var composer = page.activeComposer
        if (!composer || !composer.visible) return
        // The post composer is in the list header; use its header offset
        // directly so its position does not depend on the current scroll.
        var top = composer === postComposer
                ? postColumn.y + postComposer.y
                : composer.mapToItem(list.contentItem, 0, 0).y
        var target = top - (list.height - composer.height) / 2
        var limit = Math.max(0, list.contentHeight - list.height)
        list.contentY = Math.max(0, Math.min(target, limit))
    }

    function revealComposer(item) {
        if (item) page.activeComposer = item
        if (!page.activeComposer) return
        Qt.callLater(page.centerComposer)
        settleTimer.restart()
    }

    Timer {
        id: settleTimer
        interval: 250
        onTriggered: page.centerComposer()
    }

    Connections {
        target: Qt.inputMethod
        onVisibleChanged: {
            if (Qt.inputMethod.visible) page.revealComposer()
        }
    }

    function submitComment(text) {
        if (page.posting) return
        var content = String(text === undefined || text === null ? "" : text).trim()
        if (!content) return

        page.error = ""
        page.posting = true
        Api.createComment(page.account.instance, page.account.token, page.postId,
                          page.replyTarget > 0 ? page.replyTarget : 0, content,
                          function(commentError, view) {
            page.posting = false
            if (commentError) {
                page.error = commentError
                return
            }
            page.replyTarget = -1
            page.activeComposer = null
            page.addComment(Comments.toItem(view))
        })
    }

    function addComment(extra) {
        var items = []
        for (var i = 0; i < commentModel.count; i++) {
            items.push(page.commentData(commentModel.get(i)))
        }
        items.push(extra)

        var ordered = Comments.threaded(items)
        var addedIndex = -1
        commentModel.clear()
        for (var j = 0; j < ordered.length; j++) {
            commentModel.append(ordered[j])
            if (ordered[j].commentId === extra.commentId) addedIndex = j
        }
        if (addedIndex >= 0) {
            Qt.callLater(function() {
                list.positionViewAtIndex(addedIndex, ListView.Contain)
            })
        }
    }

    function vote(index, pressed) {
        if (index < 0 || index >= commentModel.count) return
        var item = commentModel.get(index)
        if (item.voting) return

        commentModel.setProperty(index, "voting", true)
        Api.voteComment(page.account.instance, page.account.token, item.commentId,
                        item.myVote === pressed ? 0 : pressed,
                        function(voteError, view) {
            // The list may have been refreshed while the request was in flight.
            if (index >= commentModel.count ||
                    commentModel.get(index).commentId !== item.commentId) return
            if (voteError) {
                commentModel.setProperty(index, "voting", false)
                page.error = voteError
                return
            }
            commentModel.set(index, Comments.toItem(view))
        })
    }

    Component.onCompleted: page.load()

    header: PageHeader {
        id: pageHeader
        title: i18n.tr("Comments")

        trailingActionBar.actions: [
            Action {
                iconName: "reload"
                text: i18n.tr("Refresh")
                enabled: !page.loading
                onTriggered: page.load()
            }
        ]
    }

    Item {
        anchors {
            top: pageHeader.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }

        Label {
            id: errorLabel
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: units.gu(2)
            }
            visible: page.error !== ""
            text: page.error
            wrapMode: Text.Wrap
            color: theme.palette.normal.negative
        }

        ListModel { id: commentModel }

        ListView {
            id: list
            anchors {
                top: errorLabel.visible ? errorLabel.bottom : parent.top
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            clip: true
            model: commentModel
            onHeightChanged: {
                if (page.activeComposer) page.revealComposer()
            }

            header: Column {
                width: list.width

                Rectangle {
                    width: parent.width
                    height: postColumn.height + units.gu(4)
                    color: theme.palette.normal.base

                    Column {
                        id: postColumn
                        x: units.gu(2)
                        y: units.gu(2)
                        width: parent.width - units.gu(4)
                        spacing: units.gu(1)

                        Label {
                            width: parent.width
                            text: i18n.tr("Post")
                            fontSize: "small"
                            font.weight: Font.DemiBold
                            color: theme.palette.normal.backgroundSecondaryText
                        }

                        Label {
                            width: parent.width
                            text: page.postTitle
                            textSize: Label.Large
                            wrapMode: Text.Wrap
                            font.weight: Font.DemiBold

                            MouseArea {
                                anchors.fill: parent
                                enabled: page.postUrl !== ""
                                onClicked: Qt.openUrlExternally(page.postUrl)
                            }
                        }

                        MarkdownLabel {
                            width: parent.width
                            visible: page.postBody !== ""
                            markdown: page.postBody
                            baseUrl: page.markdownBase
                            color: theme.palette.normal.backgroundSecondaryText
                        }

                        Row {
                            height: units.gu(4)
                            spacing: units.gu(1)

                            VoteButtons {
                                score: page.postScore
                                myVote: page.postMyVote
                                interactive: !page.postVoting
                                onUpvote: page.votePost(1)
                                onDownvote: page.votePost(-1)
                            }

                            AbstractButton {
                                width: units.gu(5)
                                height: parent.height
                                Accessible.name: i18n.tr("Comment")
                                onClicked: page.openReply(0)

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
                            id: postComposer
                            width: parent.width
                            visible: page.replyTarget === 0
                            placeholderText: i18n.tr("Write a comment")
                            busy: page.posting
                            onSubmit: page.submitComment(text)
                            onCancel: page.closeReply()
                            onOpened: page.revealComposer(postComposer)
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: units.dp(1)
                    color: theme.palette.normal.backgroundSecondaryText
                    opacity: 0.2
                }
            }

            footer: Item {
                width: list.width
                height: emptyLabel.visible ? emptyLabel.height + units.gu(4) : 0

                Label {
                    id: emptyLabel
                    anchors.centerIn: parent
                    visible: !page.loading && commentModel.count === 0 && page.error === ""
                    text: i18n.tr("No comments yet")
                    color: theme.palette.normal.backgroundSecondaryText
                }
            }

            delegate: ListItem {
                id: commentItem
                width: list.width
                height: commentColumn.height + units.gu(3)
                divider.visible: true

                Rectangle {
                    x: page.indentFor(model.depth) - units.gu(1)
                    y: units.gu(1.5)
                    width: units.dp(1)
                    height: commentColumn.height
                    visible: model.depth > 0
                    color: theme.palette.normal.backgroundSecondaryText
                    opacity: 0.3
                }

                Column {
                    id: commentColumn
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        topMargin: units.gu(1.5)
                        leftMargin: page.indentFor(model.depth)
                        rightMargin: units.gu(2)
                    }
                    spacing: units.gu(1)

                    Label {
                        width: parent.width
                        text: model.creator
                        fontSize: "small"
                        elide: Text.ElideRight
                        font.weight: Font.DemiBold
                    }

                    MarkdownLabel {
                        width: parent.width
                        markdown: model.body
                        baseUrl: page.markdownBase
                    }

                    Row {
                        height: units.gu(4)
                        spacing: units.gu(1)

                        VoteButtons {
                            score: model.score
                            myVote: model.myVote
                            interactive: !model.voting
                            onUpvote: page.vote(index, 1)
                            onDownvote: page.vote(index, -1)
                        }

                        AbstractButton {
                            width: units.gu(5)
                            height: parent.height
                            Accessible.name: i18n.tr("Reply")
                            onClicked: page.openReply(model.commentId)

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
                        id: commentComposer
                        width: parent.width
                        visible: page.replyTarget === model.commentId
                        placeholderText: i18n.tr("Reply to %1").arg(model.creator)
                        busy: page.posting
                        onSubmit: page.submitComment(text)
                        onCancel: page.closeReply()
                        onOpened: page.revealComposer(commentComposer)
                    }
                }
            }
        }

        ActivityIndicator {
            anchors.centerIn: parent
            running: page.loading && commentModel.count === 0
            visible: running
            z: 1
        }
    }
}
