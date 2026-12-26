import QtQuick 2.7
import Lomiri.Components 1.3
import "../core/api.js" as Api
import "../core/posts.js" as Posts
import "../core/communities.js" as Communities
import "../components"

Page {
    id: page

    property var account
    property int communityId: 0

    property var communityData: null
    property var moderatorNames: []
    property string subscribed: "NotSubscribed"
    property bool subscribing: false
    property bool loading: false
    property bool loadingMore: false
    property string nextPage: ""
    property string error: ""
    property int requestId: 0

    readonly property string markdownBase: account
        ? Api.normalizeInstance(account.instance) + "/"
        : ""

    signal commentsRequested(int postId, string postTitle, string postBody, string postUrl, string postThumbnail, string postCreator, string postCreatorHandle, string postPublished, int postScore, int postMyVote)
    signal userRequested(string username)

    function load() {
        if (!account || !account.token || !communityId) return
        var id = ++page.requestId
        var remaining = 2

        page.loading = true
        page.error = ""
        page.nextPage = ""
        postModel.clear()

        function done() {
            if (id !== page.requestId) return
            remaining--
            if (remaining === 0) page.loading = false
        }

        Api.communityInfo(page.account.instance, page.account.token,
                          page.communityId, function(infoError, view, moderators) {
            if (id !== page.requestId) return
            if (infoError) {
                page.error = infoError
            } else {
                page.communityData = Communities.toItem(
                    view, Api.host(page.account.instance))
                page.moderatorNames = Communities.moderatorNames(moderators)
                page.subscribed = page.communityData.subscribed
            }
            done()
        })

        Api.communityPosts(page.account.instance, page.account.token,
                           page.communityId, function(postsError, posts, nextPage) {
            if (id !== page.requestId) return
            if (postsError) {
                page.error = postsError
            } else {
                page.nextPage = nextPage || ""
                for (var i = 0; i < posts.length; i++) {
                    var item = Posts.toItem(posts[i])
                    item.pageBreak = false
                    postModel.append(item)
                }
            }
            done()
        }, "")
    }

    function loadMore() {
        if (page.loading || page.loadingMore || !page.nextPage) return
        var id = page.requestId
        var cursor = page.nextPage
        page.loadingMore = true
        page.error = ""
        Api.communityPosts(page.account.instance, page.account.token,
                           page.communityId, function(postsError, posts, nextPage) {
            page.loadingMore = false
            if (id !== page.requestId) return
            if (postsError) {
                page.error = postsError
                return
            }
            page.nextPage = nextPage || ""
            for (var i = 0; i < posts.length; i++) {
                var item = Posts.toItem(posts[i])
                item.pageBreak = i === 0
                postModel.append(item)
            }
        }, cursor)
    }

    function vote(index, pressed) {
        if (index < 0 || index >= postModel.count) return
        var item = postModel.get(index)
        if (item.voting) return

        postModel.setProperty(index, "voting", true)
        Api.vote(page.account.instance, page.account.token, item.postId,
                 Posts.nextVote(item.myVote, pressed), function(voteError, view) {
            // The list may have been refreshed while the request was in flight.
            if (index >= postModel.count || postModel.get(index).postId !== item.postId) return
            if (voteError) {
                postModel.setProperty(index, "voting", false)
                page.error = voteError
                return
            }
            postModel.set(index, Posts.toItem(view))
        })
    }

    function toggleSubscription() {
        if (!page.communityData || page.subscribing || page.subscribed === "Pending") return
        var follow = page.subscribed !== "Subscribed"

        page.error = ""
        page.subscribing = true
        Api.followCommunity(page.account.instance, page.account.token,
                            page.communityData.communityId, follow,
                            function(followError, view) {
            page.subscribing = false
            if (followError) {
                page.error = followError
                return
            }
            page.communityData = Communities.toItem(
                view, Api.host(page.account.instance))
            page.subscribed = page.communityData.subscribed
        })
    }

    function actionText(value) {
        if (value === "Subscribed") return i18n.tr("Unsubscribe")
        if (value === "Pending") return i18n.tr("Pending")
        return i18n.tr("Subscribe")
    }

    // shortcut: article links open in the system browser until an in-app
    // post view exists.
    function openUrl(url) {
        if (url) Qt.openUrlExternally(url)
    }

    Component.onCompleted: page.load()

    header: PageHeader {
        id: pageHeader
        title: page.communityData ? page.communityData.title : i18n.tr("Community")
        subtitle: page.communityData
            ? "!" + page.communityData.name +
              (page.communityData.instance ? "@" + page.communityData.instance : "")
            : ""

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
            visible: page.error !== "" && (!Api.isNetworkError(page.error) || postModel.count > 0)
            text: Api.errorText(page.error)
            wrapMode: Text.Wrap
            color: Api.isNetworkError(page.error) ? theme.palette.normal.backgroundSecondaryText : theme.palette.normal.negative
        }

        ConnectionState {
            anchors.centerIn: parent
            width: parent.width - units.gu(8)
            visible: Api.isNetworkError(page.error) && postModel.count === 0
            text: Api.errorText(page.error)
            onRetryRequested: page.load()
        }

        ListModel { id: postModel }

        ListView {
            id: list
            anchors {
                top: errorLabel.visible ? errorLabel.bottom : parent.top
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            clip: true
            model: postModel

            header: Column {
                width: list.width

                Rectangle {
                    width: parent.width
                    height: sidebarColumn.height + units.gu(4)
                    visible: page.communityData !== null
                    color: theme.palette.normal.base

                    Column {
                        id: sidebarColumn
                        x: units.gu(2)
                        y: units.gu(2)
                        width: parent.width - units.gu(4)
                        spacing: units.gu(1)

                        Label {
                            width: parent.width
                            text: page.communityData
                                ? i18n.tr("%1 subscribers · %2 posts")
                                    .arg(page.communityData.subscribers)
                                    .arg(page.communityData.posts)
                                : ""
                            fontSize: "small"
                            color: theme.palette.normal.backgroundSecondaryText
                        }

                        Button {
                            width: units.gu(12)
                            text: page.actionText(page.subscribed)
                            // shortcut: a pending subscription cannot be cancelled here.
                            enabled: page.subscribed !== "Pending" && !page.subscribing
                            onClicked: page.toggleSubscription()
                        }

                        MarkdownLabel {
                            width: parent.width
                            visible: markdown !== ""
                            markdown: page.communityData ? page.communityData.description : ""
                            baseUrl: page.markdownBase
                        }

                        Label {
                            width: parent.width
                            visible: page.moderatorNames.length > 0
                            text: i18n.tr("Moderators: %1")
                                .arg(page.moderatorNames.join(", "))
                            wrapMode: Text.Wrap
                            fontSize: "small"
                            color: theme.palette.normal.backgroundSecondaryText
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: units.dp(1)
                    visible: page.communityData !== null
                    color: theme.palette.normal.backgroundSecondaryText
                    opacity: 0.2
                }
            }

            onAtYEndChanged: if (atYEnd) page.loadMore()

            footer: Item {
                width: list.width
                height: page.loadingMore
                    ? units.gu(8)
                    : (!page.loading && page.error === "" &&
                       postModel.count === 0
                        ? units.gu(12)
                        : (!page.loading && page.error === "" &&
                           postModel.count > 0 && page.nextPage === ""
                            ? units.gu(8) : 0))

                ActivityIndicator {
                    anchors.centerIn: parent
                    running: page.loadingMore
                    visible: running
                }

                Label {
                    anchors.centerIn: parent
                    width: parent.width - units.gu(8)
                    visible: !page.loadingMore && !page.loading &&
                             page.error === "" && postModel.count === 0
                    text: i18n.tr("No posts yet.")
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    color: theme.palette.normal.backgroundSecondaryText
                }

                Label {
                    anchors.centerIn: parent
                    visible: !page.loadingMore && !page.loading &&
                             page.error === "" && postModel.count > 0 &&
                             page.nextPage === ""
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
                creator: model.creator
                creatorHandle: model.creatorHandle
                published: model.published
                score: model.score
                myVote: model.myVote
                commentCount: model.comments
                voting: model.voting

                onVoteRequested: page.vote(index, pressed)
                onCommentsRequested: page.commentsRequested(model.postId, model.title, model.body, model.url, model.thumbnail, model.creator, model.creatorHandle, model.published, model.score, model.myVote)
                onUserRequested: page.userRequested(username)
                onLinkRequested: page.openUrl(url)
            }
        }

        ActivityIndicator {
            anchors.centerIn: parent
            running: page.loading && postModel.count === 0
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
                        communityId: newPostEdge.hostPage.communityId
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
