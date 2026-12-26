import QtQuick 2.7
import Lomiri.Components 1.3
import Lomiri.Components.Popups 1.3
import "../core/api.js" as Api
import "../core/posts.js" as Posts
import "../components"

Page {
    id: page

    property var account
    property bool loading: false
    property string error: ""
    property bool ready: false
    property string nextPage: ""
    property bool loadingMore: false
    property int unread: 0

    signal signOutRequested()
    signal searchRequested()
    signal inboxRequested()
    signal communityRequested(int communityId)
    signal userRequested(string username)
    signal commentsRequested(int postId, string postTitle, string postBody, string postUrl, string postThumbnail, string postCreator, string postCreatorHandle, string postPublished, int postScore, int postMyVote)


    function load() {
        if (!account || !account.token) return
        page.loading = true
        page.error = ""
        page.nextPage = ""
        feedModel.clear()
        Api.feed(account.instance, account.token, function(feedError, posts, nextPage) {
            page.loading = false
            if (feedError) {
                page.error = feedError
                return
            }
            page.nextPage = nextPage || ""
            for (var i = 0; i < posts.length; i++) {
                var item = Posts.toItem(posts[i])
                item.pageBreak = false
                feedModel.append(item)
            }
        }, "")
    }

    function loadMore() {
        if (page.loading || page.loadingMore || !page.nextPage) return
        var cursor = page.nextPage
        page.loadingMore = true
        page.error = ""
        Api.feed(account.instance, account.token, function(feedError, posts, nextPage) {
            page.loadingMore = false
            if (page.nextPage !== cursor) return
            if (feedError) {
                page.error = feedError
                return
            }
            page.nextPage = nextPage || ""
            for (var i = 0; i < posts.length; i++) {
                var item = Posts.toItem(posts[i])
                item.pageBreak = i === 0
                feedModel.append(item)
            }
        }, cursor)
    }

    function vote(index, pressed) {
        if (index < 0 || index >= feedModel.count) return
        var item = feedModel.get(index)
        if (item.voting) return

        feedModel.setProperty(index, "voting", true)
        Api.vote(page.account.instance, page.account.token, item.postId,
                 Posts.nextVote(item.myVote, pressed), function(voteError, view) {
            // The list may have been refreshed while the request was in flight.
            if (index >= feedModel.count || feedModel.get(index).postId !== item.postId) return
            if (voteError) {
                feedModel.setProperty(index, "voting", false)
                page.error = voteError
                return
            }
            feedModel.set(index, Posts.toItem(view))
        })
    }

    // shortcut: article links open in the system browser until an in-app
    // post view exists.
    function openUrl(url) {
        if (url) Qt.openUrlExternally(url)
    }

    function refreshUnread() {
        if (!page.account || !page.account.token) {
            page.unread = 0
            return
        }
        Api.unreadCount(page.account.instance, page.account.token,
                        function(error, count) {
            if (!error) page.unread = count
        })
    }

    Timer {
        interval: 300000
        repeat: true
        running: page.account !== null && page.account !== undefined
        onTriggered: page.refreshUnread()
    }

    Component.onCompleted: {
        page.ready = true
        page.load()
        page.refreshUnread()
    }

    onAccountChanged: {
        if (page.ready) {
            page.load()
            page.refreshUnread()
        }
    }

    header: PageHeader {
        id: pageHeader
        title: i18n.tr("Subscribed")
        subtitle: page.account
            ? page.account.username + "@" + Api.host(page.account.instance) +
              (page.unread > 0 ? " · " + i18n.tr("%1 unread").arg(page.unread) : "")
            : ""

        trailingActionBar.actions: [
            Action {
                iconName: "system-log-out"
                text: i18n.tr("Sign out")
                onTriggered: PopupUtils.open(signOutDialogComponent)
            },
            Action {
                iconName: "reload"
                text: i18n.tr("Refresh")
                enabled: !page.loading
                onTriggered: page.load()
            },
            Action {
                iconName: "messages"
                text: i18n.tr("Inbox")
                visible: page.unread === 0
                onTriggered: page.inboxRequested()
            },
            Action {
                iconSource: Qt.resolvedUrl("../../assets/messages-unread.svg")
                text: i18n.tr("Inbox, %1 unread").arg(page.unread)
                visible: page.unread > 0
                onTriggered: page.inboxRequested()
            },
            Action {
                iconName: "find"
                text: i18n.tr("Search")
                onTriggered: page.searchRequested()
            }
        ]

        trailingActionBar.numberOfSlots: 4
    }

    Component {
        id: signOutDialogComponent

        Dialog {
            id: signOutDialog
            title: i18n.tr("Sign out?")
            text: i18n.tr("You will need to log in again to use this account.")

            Button {
                text: i18n.tr("Cancel")
                onClicked: PopupUtils.close(signOutDialog)
            }

            Button {
                text: i18n.tr("Sign out")
                color: theme.palette.normal.negative
                onClicked: {
                    PopupUtils.close(signOutDialog)
                    page.signOutRequested()
                }
            }
        }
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
            visible: page.error !== "" && (!Api.isNetworkError(page.error) || feedModel.count > 0)
            text: Api.errorText(page.error)
            wrapMode: Text.Wrap
            color: Api.isNetworkError(page.error) ? theme.palette.normal.backgroundSecondaryText : theme.palette.normal.negative
        }

        ConnectionState {
            anchors.centerIn: parent
            width: parent.width - units.gu(8)
            visible: Api.isNetworkError(page.error) && feedModel.count === 0
            text: Api.errorText(page.error)
            onRetryRequested: page.load()
        }

        ListModel { id: feedModel }

        ListView {
            id: list
            anchors {
                top: errorLabel.visible ? errorLabel.bottom : parent.top
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            clip: true
            model: feedModel

            onAtYEndChanged: if (atYEnd) page.loadMore()

            footer: Item {
                width: list.width
                height: page.loadingMore
                    ? units.gu(8)
                    : (!page.loading && feedModel.count > 0 && page.nextPage === ""
                        ? units.gu(8) : 0)

                ActivityIndicator {
                    anchors.centerIn: parent
                    running: page.loadingMore
                    visible: running
                }

                Label {
                    anchors.centerIn: parent
                    visible: !page.loadingMore && !page.loading &&
                             feedModel.count > 0 && page.nextPage === ""
                    text: i18n.tr("No more posts")
                    color: theme.palette.normal.backgroundSecondaryText
                }
            }

            delegate: PostListItem {
                width: list.width
                pageBreak: model.pageBreak === true
                title: model.title
                body: model.body
                url: model.url
                thumbnail: model.thumbnail
                community: model.community
                communityId: model.communityId
                creator: model.creator
                creatorHandle: model.creatorHandle
                published: model.published
                score: model.score
                myVote: model.myVote
                commentCount: model.comments
                voting: model.voting

                onVoteRequested: page.vote(index, pressed)
                onCommentsRequested: page.commentsRequested(model.postId, model.title, model.body, model.url, model.thumbnail, model.creator, model.creatorHandle, model.published, model.score, model.myVote)
                onCommunityRequested: page.communityRequested(model.communityId)
                onUserRequested: page.userRequested(username)
                onLinkRequested: page.openUrl(url)
            }
        }

        Column {
            anchors.centerIn: parent
            width: parent.width - units.gu(8)
            spacing: units.gu(2)
            visible: !page.loading && feedModel.count === 0 && page.error === ""

            Label {
                width: parent.width
                text: i18n.tr("No posts yet. Subscribe to communities on your instance, then refresh.")
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
                color: theme.palette.normal.backgroundSecondaryText
            }

            Button {
                width: parent.width
                text: i18n.tr("Refresh")
                onClicked: page.load()
            }
        }

        ActivityIndicator {
            anchors.centerIn: parent
            running: page.loading && feedModel.count === 0
            visible: running
        }
        BottomEdge {
            id: newPostEdge
            width: parent.width
            height: parent.height
            property var hostPage: page

            hint.text: i18n.tr("New post")
            hint.iconName: "compose"

            contentComponent: Component {
                Rectangle {
                    width: newPostEdge.width
                    height: newPostEdge.height
                    color: theme.palette.normal.background

                    SubmitPostPage {
                        anchors.fill: parent
                        account: newPostEdge.hostPage.account
                        onPosted: {
                            newPostEdge.collapse()
                            newPostEdge.hostPage.load()
                        }
                    }
                }
            }
        }

    }

}
