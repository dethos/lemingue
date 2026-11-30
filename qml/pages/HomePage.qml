import QtQuick 2.7
import Lomiri.Components 1.3
import "../core/api.js" as Api
import "../core/posts.js" as Posts
import "../core/markdown.js" as Markdown
import "../components"

Page {
    id: page

    property var account
    property bool loading: false
    property string error: ""
    property bool ready: false

    signal signOutRequested()
    signal searchRequested()
    signal commentsRequested(int postId, string postTitle, string postBody)

    function load() {
        if (!account || !account.token) return
        page.loading = true
        page.error = ""
        feedModel.clear()
        Api.feed(account.instance, account.token, function(feedError, posts) {
            page.loading = false
            if (feedError) {
                page.error = feedError
                return
            }
            for (var i = 0; i < posts.length; i++) {
                feedModel.append(Posts.toItem(posts[i]))
            }
        })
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

    Component.onCompleted: {
        page.ready = true
        page.load()
    }

    onAccountChanged: {
        if (page.ready) page.load()
    }

    header: PageHeader {
        id: pageHeader
        title: i18n.tr("Subscribed")
        subtitle: page.account
            ? page.account.username + "@" + Api.host(page.account.instance)
            : ""

        trailingActionBar.actions: [
            Action {
                iconName: "find"
                text: i18n.tr("Search")
                onTriggered: page.searchRequested()
            },
            Action {
                iconName: "reload"
                text: i18n.tr("Refresh")
                enabled: !page.loading
                onTriggered: page.load()
            },
            Action {
                iconName: "system-log-out"
                text: i18n.tr("Sign out")
                onTriggered: page.signOutRequested()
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

            delegate: ListItem {
                id: postItem
                width: list.width
                height: postColumn.height + units.gu(4)
                divider.visible: true

                onClicked: {
                    if (model.url) page.openUrl(model.url)
                    else page.commentsRequested(model.postId, model.title, model.body)
                }

                Column {
                    id: postColumn
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        margins: units.gu(2)
                    }
                    spacing: units.gu(1)

                    Label {
                        width: parent.width
                        text: model.title
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        font.weight: Font.DemiBold
                    }

                    // shortcut: feed previews stay plain text to keep rows
                    // compact; the full post renders Markdown on its page.
                    Label {
                        width: parent.width
                        visible: text !== ""
                        text: Markdown.preview(model.body)
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        fontSize: "small"
                        color: theme.palette.normal.backgroundSecondaryText
                    }

                    Label {
                        width: parent.width
                        text: model.community + " · " + model.creator
                        fontSize: "small"
                        elide: Text.ElideRight
                        color: theme.palette.normal.backgroundSecondaryText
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
                            width: units.gu(8)
                            height: parent.height
                            Accessible.name: i18n.tr("Comments")
                            onClicked: page.commentsRequested(model.postId, model.title, model.body)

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
                                    text: model.comments
                                    fontSize: "small"
                                    color: theme.palette.normal.backgroundSecondaryText
                                }
                            }
                        }
                    }
                }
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
    }
}
