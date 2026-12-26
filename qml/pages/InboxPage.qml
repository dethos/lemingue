import QtQuick 2.7
import Lomiri.Components 1.3
import "../core/api.js" as Api
import "../core/inbox.js" as Inbox
import "../core/posts.js" as Posts
import "../components"

Page {
    id: page

    property var account
    property bool loading: false
    property string error: ""
    property string replyKey: ""
    property bool posting: false
    property var activeComposer: null

    readonly property string markdownBase: account ? Api.normalizeInstance(account.instance) + "/" : ""

    signal commentsRequested(int postId, string postTitle, string postBody, string postUrl, int commentId)
    signal userRequested(string username)

    function load() {
        if (!account || !account.token) return
        page.loading = true
        page.error = ""
        page.replyKey = ""
        page.activeComposer = null
        inboxModel.clear()
        Api.notifications(page.account.instance, page.account.token,
                          function(inboxError, data) {
            page.loading = false
            if (inboxError) {
                page.error = inboxError
                return
            }
            var items = Inbox.toItems(data)
            for (var i = 0; i < items.length; i++) inboxModel.append(items[i])
        })
    }

    function vote(index, pressed) {
        if (index < 0 || index >= inboxModel.count) return
        var item = inboxModel.get(index)
        if (item.voting || item.kind === "message") return

        inboxModel.setProperty(index, "voting", true)
        Api.voteComment(page.account.instance, page.account.token, item.commentId,
                        Posts.nextVote(item.myVote, pressed),
                        function(voteError, view) {
            // The list may have been refreshed while the request was in flight.
            if (index >= inboxModel.count || inboxModel.get(index).key !== item.key) return
            inboxModel.setProperty(index, "voting", false)
            if (voteError) {
                page.error = voteError
                return
            }
            var updated = Inbox.vote(view)
            inboxModel.setProperty(index, "score", updated.score)
            inboxModel.setProperty(index, "myVote", updated.myVote)
        })
    }

    function markRead(index) {
        if (index < 0 || index >= inboxModel.count) return
        var item = inboxModel.get(index)
        if (item.marking || item.read) return

        inboxModel.setProperty(index, "marking", true)
        Api.markNotificationRead(page.account.instance, page.account.token,
                                 item.kind, item.notificationId, true,
                                 function(readError) {
            if (index >= inboxModel.count || inboxModel.get(index).key !== item.key) return
            inboxModel.setProperty(index, "marking", false)
            if (readError) {
                page.error = readError
                return
            }
            inboxModel.setProperty(index, "read", true)
        })
    }

    function indexForKey(key) {
        for (var i = 0; i < inboxModel.count; i++) {
            if (inboxModel.get(i).key === key) return i
        }
        return -1
    }

    function openReply(index) {
        if (page.posting || index < 0 || index >= inboxModel.count) return
        var key = inboxModel.get(index).key
        if (page.replyKey === key) return
        page.error = ""
        page.activeComposer = null
        page.replyKey = key
    }

    function closeReply() {
        if (page.posting) return
        page.replyKey = ""
        page.activeComposer = null
    }

    function centerComposer() {
        var composer = page.activeComposer
        if (!composer || !composer.visible) return
        var top = composer.mapToItem(list.contentItem, 0, 0).y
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

    function submitReply(text) {
        if (page.posting) return
        var content = String(text === undefined || text === null ? "" : text).trim()
        var index = page.indexForKey(page.replyKey)
        if (!content || index < 0) return

        var item = inboxModel.get(index)
        page.error = ""
        page.posting = true
        function done(replyError) {
            page.posting = false
            if (replyError) {
                page.error = replyError
                return
            }
            page.replyKey = ""
            page.activeComposer = null
        }

        if (item.kind === "message") {
            Api.createPrivateMessage(page.account.instance, page.account.token,
                                     item.creatorId, content,
                                     function(messageError) {
                done(messageError)
            })
        } else {
            Api.createComment(page.account.instance, page.account.token,
                              item.postId, item.commentId, content,
                              function(commentError) {
                done(commentError)
            })
        }
    }

    Component.onCompleted: page.load()

    header: PageHeader {
        id: pageHeader
        title: i18n.tr("Inbox")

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
            visible: page.error !== "" && (!Api.isNetworkError(page.error) || inboxModel.count > 0)
            text: Api.errorText(page.error)
            wrapMode: Text.Wrap
            color: Api.isNetworkError(page.error) ? theme.palette.normal.backgroundSecondaryText : theme.palette.normal.negative
        }

        ConnectionState {
            anchors.centerIn: parent
            width: parent.width - units.gu(8)
            visible: Api.isNetworkError(page.error) && inboxModel.count === 0
            text: Api.errorText(page.error)
            onRetryRequested: page.load()
        }

        ListModel { id: inboxModel }

        ListView {
            id: list
            anchors {
                top: errorLabel.visible ? errorLabel.bottom : parent.top
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            clip: true
            model: inboxModel
            onHeightChanged: {
                if (page.activeComposer) page.revealComposer()
            }

            footer: Item {
                width: list.width
                height: emptyLabel.visible ? emptyLabel.height + units.gu(6) : 0

                Label {
                    id: emptyLabel
                    anchors.centerIn: parent
                    visible: !page.loading && inboxModel.count === 0 && page.error === ""
                    text: i18n.tr("No messages yet")
                    color: theme.palette.normal.backgroundSecondaryText
                }
            }

            delegate: InboxListItem {
                width: list.width
                kind: model.kind
                key: model.key
                creator: model.creator
                creatorHandle: model.creatorHandle
                community: model.community
                title: model.postTitle
                body: model.body
                published: model.published
                unread: !model.read
                hasPost: model.hasPost
                score: model.score
                myVote: model.myVote
                voting: model.voting
                marking: model.marking
                posting: page.posting
                baseUrl: page.markdownBase
                showComposer: page.replyKey === model.key

                onVoteRequested: page.vote(index, pressed)
                onReplyRequested: page.openReply(index)
                onReadRequested: page.markRead(index)
                onOpenRequested: page.commentsRequested(model.postId, model.postTitle,
                                                        model.postBody, model.postUrl,
                                                        model.commentId)
                onUserRequested: page.userRequested(model.creatorHandle)
                onSubmit: page.submitReply(text)
                onCancelReply: page.closeReply()
                onComposerOpened: page.revealComposer(composer)
            }
        }

        ActivityIndicator {
            anchors.centerIn: parent
            running: page.loading && inboxModel.count === 0
            visible: running
            z: 1
        }
    }
}
