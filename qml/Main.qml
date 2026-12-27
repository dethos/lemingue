import QtQuick 2.7
import Lomiri.Components 1.3
import Qt.labs.settings 1.0
import "core/accounts.js" as Accounts
import "pages"

MainView {
    id: app
    objectName: "mainView"
    applicationName: "lemingue.gv-ut"
    anchorToKeyboard: true

    width: units.gu(45)
    height: units.gu(75)

    property var accounts: []
    property int defaultIndex: 0
    readonly property var defaultAccount: accounts.length > 0
        ? accounts[Math.min(defaultIndex, accounts.length - 1)]
        : null

    // UT has no Secret Service/keyring available to confined apps, so the
    // platform boundary is AppArmor confinement: other confined apps cannot
    // read this settings file. Tokens never go into logs, URLs or the password
    // field, and sign-out removes them. At-rest protection beyond that is the
    // device's opt-in fscrypt encryption, not something the app can provide.
    // shortcut: plaintext app-private token storage; move to a platform
    // keyring if UT exposes one to confined apps.
    Settings {
        id: settings
        category: "lemingue"
        property string accountsJson: "[]"
        property int defaultAccount: 0
    }

    function start() {
        accounts = Accounts.parse(settings.accountsJson)
        defaultIndex = Accounts.clampIndex(settings.defaultAccount, accounts.length)
        if (defaultAccount) {
            pageStack.push(homeComponent)
        } else {
            pageStack.push(onboardingComponent)
        }
    }

    function persist() {
        settings.accountsJson = JSON.stringify(accounts)
        settings.defaultAccount = defaultIndex
    }

    function addAccount(account) {
        var result = Accounts.add(accounts, account)
        accounts = result.accounts
        defaultIndex = result.index
        persist()
    }

    function switchAccount(index) {
        if (!(index >= 0) || index >= accounts.length) return
        defaultIndex = index
        persist()
        resetToHome()
    }

    function removeAccount(index) {
        var wasActive = index === defaultIndex
        var result = Accounts.remove(accounts, index, defaultIndex)
        accounts = result.accounts
        defaultIndex = result.defaultIndex
        persist()
        if (accounts.length === 0) {
            Qt.callLater(app.resetToOnboarding)
        } else if (wasActive) {
            resetToHome()
        }
    }

    function resetToHome() {
        pageStack.clear()
        pageStack.push(homeComponent)
    }

    function resetToOnboarding() {
        pageStack.clear()
        pageStack.push(onboardingComponent)
    }

    function openProfile(username) {
        if (!username) return
        pageStack.push(profileComponent, {
            account: app.defaultAccount,
            username: username
        })
    }

    function openAccounts() {
        pageStack.push(accountsComponent)
    }

    function startAddAccount() {
        pageStack.push(onboardingComponent, { addingAccount: true })
    }

    PageStack {
        id: pageStack
        anchors.fill: parent

        Component.onCompleted: app.start()
    }

    Connections {
        target: pageStack
        onCurrentPageChanged: {
            var current = pageStack.currentPage
            if (current && current.refreshUnread) current.refreshUnread()
        }
    }

    Component {
        id: onboardingComponent
        OnboardingPage {
            onInstanceChosen: pageStack.push(loginComponent, { instance: instance })
        }
    }

    Component {
        id: loginComponent
        LoginPage {
            onLoggedIn: {
                app.addAccount(account)
                // Defer: the login page is destroyed by resetToHome().
                Qt.callLater(app.resetToHome)
            }
        }
    }

    Component {
        id: homeComponent
        HomePage {
            account: app.defaultAccount
            onAccountsRequested: app.openAccounts()
            onSearchRequested: pageStack.push(searchComponent, {
                account: app.defaultAccount
            })
            onInboxRequested: pageStack.push(inboxComponent, {
                account: app.defaultAccount
            })
            onCommunityRequested: pageStack.push(communityComponent, {
                account: app.defaultAccount,
                communityId: communityId
            })
            onUserRequested: app.openProfile(username)
            onCommentsRequested: pageStack.push(commentsComponent, {
                account: app.defaultAccount,
                postId: postId,
                postTitle: postTitle,
                postBody: postBody,
                postUrl: postUrl,
                postThumbnail: postThumbnail,
                postCreator: postCreator,
                postCreatorHandle: postCreatorHandle,
                postPublished: postPublished,
                postScore: postScore,
                postMyVote: postMyVote
            })
        }
    }

    Component {
        id: accountsComponent
        AccountsPage {
            accounts: app.accounts
            activeIndex: app.defaultIndex
            onAccountSelected: app.switchAccount(index)
            onAccountRemoved: app.removeAccount(index)
            onAddAccountRequested: app.startAddAccount()
        }
    }

    Component {
        id: searchComponent
        SearchPage {
            onCommunityRequested: pageStack.push(communityComponent, {
                account: app.defaultAccount,
                communityId: communityId
            })
        }
    }

    Component {
        id: inboxComponent
        InboxPage {
            onUserRequested: app.openProfile(username)
            onCommentsRequested: pageStack.push(commentsComponent, {
                account: app.defaultAccount,
                postId: postId,
                postTitle: postTitle,
                postBody: postBody,
                postUrl: postUrl,
                postVoteKnown: false,
                focusCommentId: commentId
            })
        }
    }

    Component {
        id: communityComponent
        CommunityPage {
            onUserRequested: app.openProfile(username)
            onCommentsRequested: pageStack.push(commentsComponent, {
                account: app.defaultAccount,
                postId: postId,
                postTitle: postTitle,
                postBody: postBody,
                postUrl: postUrl,
                postThumbnail: postThumbnail,
                postCreator: postCreator,
                postCreatorHandle: postCreatorHandle,
                postPublished: postPublished,
                postScore: postScore,
                postMyVote: postMyVote
            })
        }
    }

    Component {
        id: profileComponent
        ProfilePage {
            onCommunityRequested: pageStack.push(communityComponent, {
                account: app.defaultAccount,
                communityId: communityId
            })
            onCommentsRequested: pageStack.push(commentsComponent, {
                account: app.defaultAccount,
                postId: postId,
                postTitle: postTitle,
                postBody: postBody,
                postUrl: postUrl,
                postThumbnail: postThumbnail,
                postCreator: postCreator,
                postCreatorHandle: postCreatorHandle,
                postPublished: postPublished,
                postScore: postScore,
                postMyVote: postMyVote,
                postVoteKnown: postVoteKnown
            })
        }
    }

    Component {
        id: commentsComponent
        CommentsPage {
            onUserRequested: app.openProfile(username)
        }
    }
}
