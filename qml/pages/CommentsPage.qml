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
    property string postThumbnail: ""
    property string postCreator: ""
    property string postCreatorHandle: ""
    property string postPublished: ""
    property int postScore: 0
    property int postMyVote: 0
    property bool postVoting: false
    property bool postVoteKnown: true
    property int focusCommentId: 0

    property int replyTarget: -1
    property bool posting: false
    property var allComments: []
    property var collapsed: ({})
    property var activeComposer: null
    property bool loading: false
    property string error: ""

    readonly property string markdownBase: account ? Api.normalizeInstance(account.instance) + "/" : ""

    signal userRequested(string username)

    function escapeHtml(value) {
        return String(value === undefined || value === null ? "" : value)
            .replace(/&/g, "&amp;")
            .replace(/</g, "&lt;")
            .replace(/>/g, "&gt;")
    }

    // Root comments sit one step in from the post; deeper replies indent
    // further, capped so the text keeps a usable width.
    // shortcut: deeper replies share the deepest indent once the cap is reached.
    readonly property int maxIndent: 6
    readonly property int commentIndent: units.gu(4)

    function postMeta() {
        var domain = page.escapeHtml(Posts.domain(page.postUrl))
        var creator = page.postCreator
            ? (page.postCreatorHandle
                ? "<a href=\"user\">" + page.escapeHtml(page.postCreator) + "</a>"
                : page.escapeHtml(page.postCreator))
            : ""
        if (!creator) return domain
        return domain ? domain + " by " + creator : creator
    }

    function indentFor(depth) {
        return page.commentIndent + Math.min(depth, page.maxIndent) * units.gu(2.5)
    }

    function rebuildComments(focusId) {
        var shown = Comments.visible(page.allComments, page.collapsed)
        var focusIndex = -1
        commentModel.clear()
        for (var i = 0; i < shown.length; i++) {
            commentModel.append(shown[i])
            if (focusId !== undefined && shown[i].commentId === focusId) {
                focusIndex = i
            }
        }
        return focusIndex
    }

    function modelIndex(commentId) {
        for (var i = 0; i < commentModel.count; i++) {
            if (commentModel.get(i).commentId === commentId) return i
        }
        return -1
    }

    // Keep everything above and including the toggled comment in place, then
    // replace only the rows below it.
    function updateCommentModel(commentId) {
        var shown = Comments.visible(page.allComments, page.collapsed)
        var currentIndex = page.modelIndex(commentId)
        var shownIndex = -1
        for (var i = 0; i < shown.length; i++) {
            if (shown[i].commentId === commentId) {
                shownIndex = i
                break
            }
        }
        if (currentIndex < 0 || shownIndex < 0) {
            page.rebuildComments()
            return -1
        }

        while (commentModel.count > currentIndex + 1) {
            commentModel.remove(commentModel.count - 1)
        }
        commentModel.set(currentIndex, shown[shownIndex])
        for (var j = shownIndex + 1; j < shown.length; j++) {
            commentModel.append(shown[j])
        }
        return currentIndex
    }

    function toggleComment(commentId) {
        var index = page.modelIndex(commentId)
        var item = index >= 0 ? list.itemAtIndex(index) : null
        var anchor = item ? item.mapToItem(list, 0, 0).y : -1

        var key = String(commentId)
        var next = {}
        for (var id in page.collapsed) next[id] = page.collapsed[id]
        if (next[key]) delete next[key]
        else next[key] = true
        page.collapsed = next

        var newIndex = page.updateCommentModel(commentId)
        if (anchor >= 0 && newIndex >= 0) {
            Qt.callLater(function() {
                var newItem = list.itemAtIndex(newIndex)
                if (newItem) {
                    list.contentY += newItem.mapToItem(list, 0, 0).y - anchor
                }
            })
        }
    }

    function replaceComment(item) {
        for (var i = 0; i < page.allComments.length; i++) {
            if (page.allComments[i].commentId === item.commentId) {
                page.allComments[i] = item
                return
            }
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
            page.allComments = Comments.threaded(items)
            var focusIndex = page.rebuildComments(page.focusCommentId)
            if (focusIndex >= 0) {
                page.focusCommentId = 0
                Qt.callLater(function() {
                    list.positionViewAtIndex(focusIndex, ListView.Beginning)
                })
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
        page.allComments.push(extra)
        page.allComments = Comments.threaded(page.allComments)
        var addedIndex = page.rebuildComments(extra.commentId)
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
            var updated = Comments.toItem(view)
            var current = commentModel.get(index)
            updated.hiddenCount = current.hiddenCount
            updated.collapsed = current.collapsed
            page.replaceComment(updated)
            commentModel.set(index, updated)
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
            text: Api.errorText(page.error)
            wrapMode: Text.Wrap
            color: Api.isNetworkError(page.error) ? theme.palette.normal.backgroundSecondaryText : theme.palette.normal.negative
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

                        Row {
                            width: parent.width
                            spacing: units.gu(0.75)

                            Label {
                                id: postMetaLabel
                                width: Math.min(implicitWidth, parent.width -
                                    (postTime.visible
                                        ? postTime.width + parent.spacing : 0))
                                visible: text !== ""
                                text: page.postMeta()
                                textFormat: Text.StyledText
                                linkColor: theme.palette.normal.backgroundText
                                fontSize: "small"
                                elide: Text.ElideRight
                                color: theme.palette.normal.backgroundSecondaryText
                                onLinkActivated: page.userRequested(page.postCreatorHandle)
                            }

                            RelativeTime {
                                id: postTime
                                published: page.postPublished
                            }
                        }

                        Image {
                            width: parent.width
                            visible: page.postThumbnail !== ""
                            source: page.postThumbnail
                            sourceSize.width: width
                            asynchronous: true
                            fillMode: Image.PreserveAspectFit
                            height: implicitWidth > 0
                                ? width * implicitHeight / implicitWidth
                                : 0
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
                                visible: page.postVoteKnown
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

                    Item {
                        id: commentHeader
                        width: parent.width
                        height: Math.max(headerColumn.height, disclosure.visible ? disclosure.height : 0)

                        Column {
                            id: headerColumn
                            width: parent.width - (disclosure.visible
                                ? disclosure.width + units.gu(0.5) : 0)
                            spacing: units.gu(0.25)

                            Row {
                                width: parent.width
                                spacing: units.gu(0.5)

                                Label {
                                    id: creatorLabel
                                    width: Math.min(implicitWidth, parent.width -
                                        (commentTime.visible
                                            ? commentTime.width + parent.spacing : 0))
                                    text: model.creatorHandle
                                        ? "<a href=\"user\">" + page.escapeHtml(model.creator) + "</a>"
                                        : page.escapeHtml(model.creator)
                                    textFormat: Text.StyledText
                                    linkColor: theme.palette.normal.backgroundText
                                    fontSize: "small"
                                    elide: Text.ElideRight
                                    font.weight: Font.DemiBold
                                    onLinkActivated: page.userRequested(model.creatorHandle)
                                }

                                RelativeTime {
                                    id: commentTime
                                    published: model.published
                                }
                            }

                            Label {
                                width: parent.width
                                visible: model.collapsed
                                text: model.hiddenCount === 1
                                    ? i18n.tr("1 reply hidden")
                                    : i18n.tr("%1 replies hidden").arg(model.hiddenCount)
                                fontSize: "small"
                                color: theme.palette.normal.backgroundSecondaryText
                            }
                        }

                        Icon {
                            id: disclosure
                            anchors {
                                top: parent.top
                                right: parent.right
                            }
                            width: units.gu(1.75)
                            height: width
                            visible: model.hiddenCount > 0
                            name: "down"
                            rotation: model.collapsed ? -90 : 0
                            color: theme.palette.normal.backgroundSecondaryText

                            Behavior on rotation {
                                NumberAnimation {
                                    duration: 120
                                    easing.type: Easing.InOutQuad
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            z: -1
                            enabled: model.hiddenCount > 0
                            onClicked: page.toggleComment(model.commentId)
                        }
                    }

                    MarkdownLabel {
                        width: parent.width
                        visible: !model.collapsed
                        markdown: model.body
                        baseUrl: page.markdownBase
                    }

                    Row {
                        height: units.gu(4)
                        visible: !model.collapsed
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
                        visible: !model.collapsed && page.replyTarget === model.commentId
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
