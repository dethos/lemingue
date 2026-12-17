import QtQuick 2.7
import Lomiri.Components 1.3
import "../core/api.js" as Api

Page {
    id: page

    property string instance
    property bool busy: false
    property string error: ""

    signal loggedIn(var account)

    function submit() {
        if (page.busy) return
        if (usernameField.text.length === 0 || passwordField.text.length === 0) return
        page.busy = true
        page.error = ""
        Api.login(page.instance, usernameField.text, passwordField.text, function(loginError, token) {
            page.busy = false
            if (loginError) {
                page.error = loginError
                return
            }
            page.loggedIn({
                instance: Api.normalizeInstance(page.instance),
                username: usernameField.text,
                token: token
            })
        })
    }

    header: PageHeader {
        id: pageHeader
        title: i18n.tr("Log in")
        subtitle: Api.host(page.instance)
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
            width: parent.width - units.gu(4)
            anchors.horizontalCenter: parent.horizontalCenter
            y: units.gu(2)
            spacing: units.gu(2)

            TextField {
                id: usernameField
                width: parent.width
                placeholderText: i18n.tr("Username or email")
                inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
            }

            TextField {
                id: passwordField
                width: parent.width
                placeholderText: i18n.tr("Password")
                echoMode: TextInput.Password
            }

            Button {
                width: parent.width
                text: page.busy ? i18n.tr("Logging in…") : i18n.tr("Log in")
                enabled: !page.busy &&
                         usernameField.text.length > 0 &&
                         passwordField.text.length > 0
                onClicked: page.submit()
            }

            Label {
                width: parent.width
                visible: page.error !== ""
                text: Api.errorText(page.error)
                wrapMode: Text.Wrap
                color: Api.isNetworkError(page.error) ? theme.palette.normal.backgroundSecondaryText : theme.palette.normal.negative
            }

            Button {
                width: parent.width
                text: i18n.tr("Create an account")
                onClicked: Qt.openUrlExternally(Api.normalizeInstance(page.instance) + "/signup")
            }
        }
    }
}
