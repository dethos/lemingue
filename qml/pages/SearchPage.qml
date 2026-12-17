import QtQuick 2.7
import Lomiri.Components 1.3
import "../core/api.js" as Api
import "../core/communities.js" as Communities
import "../components"

Page {
    id: page

    property var account
    property string query: ""

    property bool loading: false
    property string error: ""
    property int requestId: 0

    signal communityRequested(int communityId)

    // shortcut: one page of results; add paging when these lists get long.
    function load() {
        if (!account || !account.token) return
        var id = ++page.requestId
        var searched = page.query.trim()
        page.loading = true
        page.error = ""
        communityModel.clear()

        function apply(searchError, views) {
            // Ignore a response that arrived after the query changed.
            if (id !== page.requestId || searched !== page.query.trim()) return
            page.loading = false
            if (searchError) {
                page.error = searchError
                return
            }
            var fallback = Api.host(page.account.instance)
            for (var i = 0; i < views.length; i++) {
                communityModel.append(Communities.toItem(views[i], fallback))
            }
        }

        if (searched === "") {
            Api.subscriptions(page.account.instance, page.account.token, apply)
        } else {
            Api.searchCommunities(page.account.instance, page.account.token, searched, apply)
        }
    }

    function toggle(index) {
        if (index < 0 || index >= communityModel.count) return
        var item = communityModel.get(index)
        if (item.busy || item.subscribed === "Pending") return

        var follow = item.subscribed !== "Subscribed"
        page.error = ""
        communityModel.setProperty(index, "busy", true)
        Api.followCommunity(page.account.instance, page.account.token,
                            item.communityId, follow, function(followError, view) {
            // The list may have been refreshed while the request was in flight.
            if (index >= communityModel.count ||
                    communityModel.get(index).communityId !== item.communityId) return
            if (followError) {
                communityModel.setProperty(index, "busy", false)
                page.error = followError
                return
            }
            communityModel.set(index, Communities.toItem(
                view, Api.host(page.account.instance)))
        })
    }

    function actionText(subscribed) {
        if (subscribed === "Subscribed") return i18n.tr("Unsubscribe")
        if (subscribed === "Pending") return i18n.tr("Pending")
        return i18n.tr("Subscribe")
    }

    Component.onCompleted: page.load()

    header: PageHeader {
        id: pageHeader
        title: i18n.tr("Communities")

        trailingActionBar.actions: [
            Action {
                iconName: "reload"
                text: i18n.tr("Refresh")
                enabled: !page.loading
                onTriggered: {
                    searchTimer.stop()
                    page.load()
                }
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

        TextField {
            id: searchField
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: units.gu(2)
            }
            placeholderText: i18n.tr("Search communities")

            Timer {
                id: searchTimer
                interval: 350
                onTriggered: page.load()
            }

            onTextChanged: {
                page.query = text
                if (text.trim() === "") {
                    searchTimer.stop()
                    page.load()
                } else {
                    searchTimer.restart()
                }
            }
        }

        Label {
            id: errorLabel
            anchors {
                top: searchField.bottom
                left: parent.left
                right: parent.right
                leftMargin: units.gu(2)
                rightMargin: units.gu(2)
                topMargin: units.gu(1)
            }
            visible: page.error !== "" && (!Api.isNetworkError(page.error) || communityModel.count > 0)
            text: Api.errorText(page.error)
            wrapMode: Text.Wrap
            color: Api.isNetworkError(page.error) ? theme.palette.normal.backgroundSecondaryText : theme.palette.normal.negative
        }

        ConnectionState {
            anchors.centerIn: parent
            width: parent.width - units.gu(8)
            visible: Api.isNetworkError(page.error) && communityModel.count === 0
            text: Api.errorText(page.error)
            onRetryRequested: page.load()
        }

        ListModel { id: communityModel }

        ListView {
            id: list
            anchors {
                top: errorLabel.visible ? errorLabel.bottom : searchField.bottom
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                topMargin: units.gu(1)
            }
            clip: true
            model: communityModel

            delegate: ListItem {
                id: communityItem
                width: list.width
                height: Math.max(infoColumn.height, actionButton.height) + units.gu(4)
                divider.visible: true

                onClicked: page.communityRequested(model.communityId)

                Column {
                    id: infoColumn
                    anchors {
                        left: parent.left
                        right: actionButton.left
                        verticalCenter: parent.verticalCenter
                        leftMargin: units.gu(2)
                        rightMargin: units.gu(2)
                    }
                    spacing: units.dp(2)

                    Label {
                        width: parent.width
                        text: model.title
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        font.weight: Font.DemiBold
                    }

                    Label {
                        width: parent.width
                        text: "!" + model.name +
                              (model.instance ? "@" + model.instance : "")
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        fontSize: "small"
                        color: theme.palette.normal.backgroundSecondaryText
                    }

                    Label {
                        width: parent.width
                        text: i18n.tr("%1 subscribers").arg(model.subscribers)
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        fontSize: "small"
                        color: theme.palette.normal.backgroundSecondaryText
                    }
                }

                Button {
                    id: actionButton
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                        rightMargin: units.gu(2)
                    }
                    width: units.gu(12)
                    text: page.actionText(model.subscribed)
                    // shortcut: a pending subscription cannot be cancelled here.
                    enabled: model.subscribed !== "Pending" && !model.busy
                    onClicked: page.toggle(index)
                }
            }
        }

        Label {
            anchors.centerIn: parent
            width: parent.width - units.gu(8)
            visible: !page.loading && page.error === "" && communityModel.count === 0
            text: page.query.trim() === ""
                ? i18n.tr("No subscriptions yet. Search to find communities.")
                : i18n.tr("No communities found.")
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            color: theme.palette.normal.backgroundSecondaryText
        }

        ActivityIndicator {
            anchors.centerIn: parent
            running: page.loading && communityModel.count === 0
            visible: running
        }
    }
}
