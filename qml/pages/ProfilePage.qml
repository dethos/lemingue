import QtQuick 2.7
import Lomiri.Components 1.3
import "../core/api.js" as Api
import "../core/posts.js" as Posts
import "../core/users.js" as Users
import "../components"

Page {
    id: page

    property var account
    property string username: ""

    property var profileData: null
    property bool loading: false
    property string error: ""
    property int requestId: 0

    readonly property string markdownBase: account
        ? Api.normalizeInstance(account.instance) + "/"
        : ""

    signal commentsRequested(int postId, string postTitle, string postBody, string postUrl, string postThumbnail, string postCreator, string postCreatorHandle, string postPublished, int postScore, int postMyVote, bool postVoteKnown)
    signal communityRequested(int communityId)

    function load() {
        if (!account || !account.token || !page.username) return
        var id = ++page.requestId
        page.loading = true
        page.error = ""
        page.profileData = null
        activityModel.clear()

        Api.userDetails(page.account.instance, page.account.token, page.username,
                        function(userError, view, posts, comments) {
            if (id !== page.requestId) return
            page.loading = false
            if (userError) {
                page.error = userError
                return
            }
            page.profileData = Users.profile(
                view, Api.host(page.account.instance))
            var items = Users.activity({ posts: posts, comments: comments })
            for (var i = 0; i < items.length; i++) activityModel.append(items[i])
            Qt.callLater(function() {
                list.positionViewAtBeginning()
                Qt.callLater(function() {
                    if (id === page.requestId) list.positionViewAtBeginning()
                })
            })
        })
    }

    function vote(index, pressed) {
        if (index < 0 || index >= activityModel.count) return
        var item = activityModel.get(index)
        if (item.voting) return

        activityModel.setProperty(index, "voting", true)
        var score = Posts.nextVote(item.myVote, pressed)
        function done(voteError, view) {
            // The list may have been refreshed while the request was in flight.
            if (index >= activityModel.count ||
                    activityModel.get(index).key !== item.key) return
            activityModel.setProperty(index, "voting", false)
            if (voteError) {
                page.error = voteError
                return
            }
            var updated = Users.vote(view)
            activityModel.setProperty(index, "score", updated.score)
            activityModel.setProperty(index, "myVote", updated.myVote)
        }

        if (item.kind === "comment") {
            Api.voteComment(page.account.instance, page.account.token,
                            item.commentId, score, done)
        } else {
            Api.vote(page.account.instance, page.account.token,
                     item.postId, score, done)
        }
    }

    function openComments(index) {
        if (index < 0 || index >= activityModel.count) return
        var item = activityModel.get(index)
        if (!item.postId) return
        var isPost = item.kind === "post"
        page.commentsRequested(
            item.postId,
            item.postTitle,
            isPost ? item.body : item.postBody,
            isPost ? item.url : item.postUrl,
            isPost ? item.thumbnail : item.postThumbnail,
            isPost ? item.creator : "",
            isPost ? item.creatorHandle : "",
            item.postPublished,
            isPost ? item.score : 0,
            isPost ? item.myVote : 0,
            isPost)
    }

    // shortcut: article links open in the system browser until an in-app
    // post view exists.
    function openUrl(url) {
        if (url) Qt.openUrlExternally(url)
    }

    Component.onCompleted: page.load()

    header: PageHeader {
        id: pageHeader
        title: page.profileData
            ? page.profileData.displayName
            : (page.username || i18n.tr("Profile"))
        subtitle: page.profileData && page.profileData.handle
            ? "@" + page.profileData.handle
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
            visible: page.error !== "" && (!Api.isNetworkError(page.error) || activityModel.count > 0)
            text: Api.errorText(page.error)
            wrapMode: Text.Wrap
            color: Api.isNetworkError(page.error) ? theme.palette.normal.backgroundSecondaryText : theme.palette.normal.negative
        }

        ConnectionState {
            anchors.centerIn: parent
            width: parent.width - units.gu(8)
            visible: Api.isNetworkError(page.error) && activityModel.count === 0
            text: Api.errorText(page.error)
            onRetryRequested: page.load()
        }

        ListModel { id: activityModel }

        ListView {
            id: list
            anchors {
                top: errorLabel.visible ? errorLabel.bottom : parent.top
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            clip: true
            model: activityModel

            header: Column {
                width: list.width

                Rectangle {
                    width: parent.width
                    height: detailsColumn.height + units.gu(4)
                    visible: page.profileData !== null
                    color: theme.palette.normal.base

                    Column {
                        id: detailsColumn
                        x: units.gu(2)
                        y: units.gu(2)
                        width: parent.width - units.gu(4)
                        spacing: units.gu(1)

                        Row {
                            width: parent.width
                            spacing: units.gu(1.5)

                            Image {
                                id: avatar
                                width: units.gu(10)
                                height: width
                                visible: page.profileData
                                    ? page.profileData.avatar !== ""
                                    : false
                                source: visible ? page.profileData.avatar : ""
                                sourceSize.width: width
                                sourceSize.height: height
                                asynchronous: true
                                fillMode: Image.PreserveAspectCrop
                                clip: true
                            }

                            Column {
                                width: parent.width - (avatar.visible
                                    ? avatar.width + parent.spacing : 0)
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: units.dp(2)

                                Label {
                                    width: parent.width
                                    text: page.profileData ? page.profileData.displayName : ""
                                    wrapMode: Text.Wrap
                                    font.weight: Font.DemiBold
                                }

                                Label {
                                    width: parent.width
                                    text: page.profileData && page.profileData.handle
                                        ? "@" + page.profileData.handle
                                        : ""
                                    elide: Text.ElideRight
                                    fontSize: "small"
                                    color: theme.palette.normal.backgroundSecondaryText
                                }
                            }
                        }

                        Label {
                            width: parent.width
                            text: page.profileData
                                ? i18n.tr("%1 posts · %2 comments")
                                    .arg(page.profileData.posts)
                                    .arg(page.profileData.comments)
                                : ""
                            fontSize: "small"
                            color: theme.palette.normal.backgroundSecondaryText
                        }

                        Row {
                            visible: page.profileData !== null &&
                                     page.profileData.joined !== ""
                            spacing: units.gu(0.5)

                            Label {
                                text: i18n.tr("Joined")
                                fontSize: "small"
                                color: theme.palette.normal.backgroundSecondaryText
                            }

                            RelativeTime {
                                published: page.profileData ? page.profileData.joined : ""
                            }
                        }

                        MarkdownLabel {
                            width: parent.width
                            visible: markdown !== ""
                            markdown: page.profileData ? page.profileData.bio : ""
                            baseUrl: page.markdownBase
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: units.dp(1)
                    visible: page.profileData !== null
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
                    visible: !page.loading && page.error === "" &&
                             activityModel.count === 0
                    text: i18n.tr("No recent activity.")
                    color: theme.palette.normal.backgroundSecondaryText
                }
            }

            delegate: ActivityListItem {
                width: list.width
                kind: model.kind
                title: model.title
                body: model.body
                url: model.url
                community: model.community
                communityId: model.communityId
                postTitle: model.postTitle
                published: model.published
                score: model.score
                myVote: model.myVote
                commentCount: model.comments
                voting: model.voting
                baseUrl: page.markdownBase

                onVoteRequested: page.vote(index, pressed)
                onCommentsRequested: page.openComments(index)
                onLinkRequested: page.openUrl(model.url)
                onCommunityRequested: page.communityRequested(model.communityId)
            }
        }

        ActivityIndicator {
            anchors.centerIn: parent
            running: page.loading && activityModel.count === 0
            visible: running
        }
    }
}
