import QtQuick 2.7
import Lomiri.Components 1.3
import Lomiri.Components.Popups 1.3
import "../core/api.js" as Api

Page {
    id: page

    property var accounts: []
    property int activeIndex: 0
    property int pendingRemoveIndex: -1

    signal accountSelected(int index)
    signal accountRemoved(int index)
    signal addAccountRequested()

    function accountLabel(index) {
        if (!(index >= 0) || index >= page.accounts.length) return ""
        var account = page.accounts[index]
        return account.username + "@" + Api.host(account.instance)
    }

    function confirmRemove(index) {
        page.pendingRemoveIndex = index
        PopupUtils.open(removeDialogComponent)
    }

    header: PageHeader {
        id: pageHeader
        title: i18n.tr("Accounts")

        trailingActionBar.actions: [
            Action {
                iconName: "add"
                text: i18n.tr("Add account")
                onTriggered: page.addAccountRequested()
            }
        ]

        trailingActionBar.numberOfSlots: 1
    }

    ListView {
        id: list
        anchors {
            top: pageHeader.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        clip: true
        model: page.accounts

        delegate: ListItem {
            id: accountItem
            width: list.width
            height: row.height + units.gu(3)
            divider.visible: true
            onClicked: page.accountSelected(index)

            Item {
                id: row
                width: parent.width - removeButton.width - units.gu(3)
                height: Math.max(accountColumn.height, checkItem.height)
                anchors {
                    left: parent.left
                    leftMargin: units.gu(2)
                    verticalCenter: parent.verticalCenter
                }

                Item {
                    id: checkItem
                    width: units.gu(2.5)
                    height: units.gu(4)

                    Icon {
                        anchors.centerIn: parent
                        width: units.gu(2)
                        height: width
                        name: "ok"
                        opacity: index === page.activeIndex ? 1 : 0
                        color: theme.palette.normal.positive
                    }
                }

                Column {
                    id: accountColumn
                    anchors {
                        left: checkItem.right
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: units.gu(0.25)

                    Label {
                        width: parent.width
                        text: modelData.username
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Label {
                        width: parent.width
                        text: Api.host(modelData.instance)
                        fontSize: "small"
                        color: theme.palette.normal.backgroundSecondaryText
                        elide: Text.ElideRight
                    }

                    Label {
                        visible: index === page.activeIndex
                        text: i18n.tr("Active")
                        fontSize: "small"
                        font.weight: Font.DemiBold
                        color: theme.palette.normal.positive
                    }
                }
            }

            AbstractButton {
                id: removeButton
                anchors {
                    right: parent.right
                    rightMargin: units.gu(1)
                    verticalCenter: parent.verticalCenter
                }
                width: units.gu(5)
                height: units.gu(5)
                Accessible.name: i18n.tr("Remove %1").arg(modelData.username)
                onClicked: page.confirmRemove(index)

                Icon {
                    anchors.centerIn: parent
                    width: units.gu(2.5)
                    height: width
                    name: "delete"
                    color: theme.palette.normal.backgroundSecondaryText
                }
            }
        }
    }

    Component {
        id: removeDialogComponent

        Dialog {
            id: removeDialog
            title: i18n.tr("Remove account?")
            text: i18n.tr("Sign out of %1? Its session token will be removed from this device.")
                .arg(page.accountLabel(page.pendingRemoveIndex))

            Button {
                text: i18n.tr("Cancel")
                onClicked: PopupUtils.close(removeDialog)
            }

            Button {
                text: i18n.tr("Remove account")
                color: theme.palette.normal.negative
                onClicked: {
                    PopupUtils.close(removeDialog)
                    page.accountRemoved(page.pendingRemoveIndex)
                }
            }
        }
    }
}
