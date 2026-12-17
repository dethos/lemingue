import QtQuick 2.7
import Lomiri.Components 1.3
import "../core/api.js" as Api
import "../core/communities.js" as Communities
import "../core/posts.js" as Posts

Page {
    id: page

    property var account
    property int communityId: 0
    property var communityItems: []
    property var communityNames: []
    property bool loading: false
    property bool busy: false
    property string error: ""

    signal posted()

    readonly property bool linkMode: modeSelector.selectedIndex === 1
    readonly property bool canSubmit: !page.busy && !page.loading &&
        communitySelector.selectedIndex >= 0 &&
        titleField.text.trim() !== "" &&
        (page.linkMode ? urlField.text.trim() !== "" : bodyField.text.trim() !== "")

    function loadCommunities() {
        if (!account || !account.token) return
        page.loading = true
        page.error = ""
        Api.subscriptions(page.account.instance, page.account.token,
                          function(loadError, views) {
            page.loading = false
            if (loadError) {
                page.error = loadError
                return
            }
            var items = []
            var names = []
            var selected = 0
            for (var i = 0; i < views.length; i++) {
                var item = Communities.toItem(views[i], page.account.instance)
                if (item.communityId === page.communityId) selected = i
                items.push(item)
                names.push(item.title + " · " + item.name)
            }
            page.communityItems = items
            page.communityNames = names
            communitySelector.selectedIndex = items.length > 0 ? selected : -1
        })
    }

    function submit() {
        if (!page.canSubmit) return
        var item = page.communityItems[communitySelector.selectedIndex]
        if (!item) {
            page.error = i18n.tr("Choose a community")
            return
        }

        var url = page.linkMode ? Posts.externalUrl(urlField.text) : ""
        if (page.linkMode && !url) {
            page.error = i18n.tr("Enter a valid http(s) link")
            return
        }

        page.error = ""
        page.busy = true
        Api.createPost(page.account.instance, page.account.token,
                       item.communityId, titleField.text, url,
                       page.linkMode ? "" : bodyField.text,
                       function(postError) {
            page.busy = false
            if (postError) {
                page.error = postError
                return
            }
            page.posted()
        })
    }

    Component.onCompleted: page.loadCommunities()

    header: PageHeader {
        id: pageHeader
        title: i18n.tr("New post")

        trailingActionBar.actions: [
            Action {
                iconName: "ok"
                text: i18n.tr("Post")
                enabled: page.canSubmit
                onTriggered: page.submit()
            }
        ]
    }

    Flickable {
        anchors {
            top: pageHeader.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        contentHeight: form.height + units.gu(4)
        clip: true

        Column {
            id: form
            x: units.gu(2)
            y: units.gu(2)
            width: parent.width - units.gu(4)
            spacing: units.gu(1.5)

            Label {
                width: parent.width
                visible: page.loading
                text: i18n.tr("Loading communities…")
                color: theme.palette.normal.backgroundSecondaryText
            }

            Label {
                width: parent.width
                visible: !page.loading && page.communityNames.length === 0 &&
                         page.error === ""
                text: i18n.tr("Subscribe to a community before posting.")
                wrapMode: Text.Wrap
                color: theme.palette.normal.backgroundSecondaryText
            }

            Label {
                width: parent.width
                visible: page.error !== ""
                text: Api.errorText(page.error)
                wrapMode: Text.Wrap
                color: Api.isNetworkError(page.error) ? theme.palette.normal.backgroundSecondaryText : theme.palette.normal.negative
            }

            Label {
                width: parent.width
                text: i18n.tr("Community")
                fontSize: "small"
                color: theme.palette.normal.backgroundSecondaryText
            }

            OptionSelector {
                id: communitySelector
                width: parent.width
                model: page.communityNames
                selectedIndex: -1
            }

            Label {
                width: parent.width
                text: i18n.tr("Title")
                fontSize: "small"
                color: theme.palette.normal.backgroundSecondaryText
            }

            TextField {
                id: titleField
                width: parent.width
                placeholderText: i18n.tr("Title")
            }

            Label {
                width: parent.width
                text: i18n.tr("Type")
                fontSize: "small"
                color: theme.palette.normal.backgroundSecondaryText
            }

            OptionSelector {
                id: modeSelector
                width: parent.width
                model: [i18n.tr("Text"), i18n.tr("Link")]
                selectedIndex: 0
            }

            Label {
                width: parent.width
                visible: page.linkMode
                text: i18n.tr("Link")
                fontSize: "small"
                color: theme.palette.normal.backgroundSecondaryText
            }

            TextField {
                id: urlField
                width: parent.width
                visible: page.linkMode
                placeholderText: i18n.tr("https://")
                inputMethodHints: Qt.ImhUrlCharactersOnly
            }

            Label {
                width: parent.width
                visible: !page.linkMode
                text: i18n.tr("Text")
                fontSize: "small"
                color: theme.palette.normal.backgroundSecondaryText
            }

            TextArea {
                id: bodyField
                width: parent.width
                height: units.gu(20)
                visible: !page.linkMode
                placeholderText: i18n.tr("Write your post")
            }

            ActivityIndicator {
                anchors.horizontalCenter: parent.horizontalCenter
                running: page.busy
                visible: running
            }
        }
    }
}
