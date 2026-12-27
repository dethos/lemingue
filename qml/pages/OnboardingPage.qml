import QtQuick 2.7
import Lomiri.Components 1.3
import "../core/api.js" as Api
import "../core/accounts.js" as Accounts

Page {
    id: page
    property string error: ""
    property bool addingAccount: false
    signal instanceChosen(string instance)

    header: PageHeader {
        id: pageHeader
        title: page.addingAccount ? i18n.tr("Add account") : i18n.tr("Lemingue")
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
        model: Accounts.knownInstances

        header: Column {
            width: list.width
            spacing: units.gu(2)

            Item { width: 1; height: units.gu(1) }

            Label {
                width: parent.width - units.gu(4)
                anchors.horizontalCenter: parent.horizontalCenter
                text: page.addingAccount
                    ? i18n.tr("Pick the instance for the account you want to add.")
                    : i18n.tr("Log in to your instance, or pick a popular one below.")
                wrapMode: Text.Wrap
            }

            TextField {
                id: instanceField
                width: parent.width - units.gu(4)
                anchors.horizontalCenter: parent.horizontalCenter
                placeholderText: i18n.tr("Instance, e.g. lemmy.world")
                inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase
                onTextChanged: page.error = ""
            }

            Button {
                width: parent.width - units.gu(4)
                anchors.horizontalCenter: parent.horizontalCenter
                text: i18n.tr("Continue")
                enabled: instanceField.text.trim().length > 0
                onClicked: {
                    var problem = Api.instanceProblem(instanceField.text)
                    if (problem) {
                        page.error = problem
                        return
                    }
                    page.error = ""
                    page.instanceChosen(Api.normalizeInstance(instanceField.text))
                }
            }

            Label {
                width: parent.width - units.gu(4)
                anchors.horizontalCenter: parent.horizontalCenter
                visible: page.error !== ""
                text: Api.errorText(page.error)
                wrapMode: Text.Wrap
                color: Api.isNetworkError(page.error) ? theme.palette.normal.backgroundSecondaryText : theme.palette.normal.negative
            }

            Label {
                width: parent.width - units.gu(4)
                anchors.horizontalCenter: parent.horizontalCenter
                text: i18n.tr("Popular instances")
                fontSize: "small"
                color: theme.palette.normal.backgroundSecondaryText
            }
        }

        delegate: ListItem {
            divider.visible: true
            ListItemLayout {
                title.text: modelData
            }
            onClicked: page.instanceChosen(Api.normalizeInstance(modelData))
        }
    }
}
