import QtQuick 2.7
import Lomiri.Components 1.3

MainView {
    id: root
    objectName: "mainView"
    applicationName: "lemingue.ut"

    width: units.gu(45)
    height: units.gu(75)

    Page {
        header: PageHeader {
            title: i18n.tr("Lemingue")
        }

        Label {
            anchors.centerIn: parent
            text: i18n.tr("Skeleton ready for the first feature")
        }
    }
}
