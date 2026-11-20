import QtQuick 2.7
import Lomiri.Components 1.3
import "../core/api.js" as Api

Page {
    id: page

    property var account

    signal signOutRequested()

    header: PageHeader {
        title: i18n.tr("Lemingue")
        subtitle: page.account
            ? page.account.username + "@" + Api.host(page.account.instance)
            : ""
    }

    Column {
        anchors.centerIn: parent
        spacing: units.gu(2)

        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: i18n.tr("Account view coming next")
        }

        Button {
            anchors.horizontalCenter: parent.horizontalCenter
            text: i18n.tr("Sign out")
            onClicked: page.signOutRequested()
        }
    }
}
