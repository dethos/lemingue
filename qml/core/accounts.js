// Account persistence helpers and the instance picker list.
// Accounts are plain objects: { instance, username, token }.

// shortcut: hard-coded list, update it manually until a maintained instance
// feed exists. Keep general-purpose instances first.
var knownInstances = [
    "lemmy.world",
    "lemmy.ml",
    "lemm.ee",
    "sh.itjust.works",
    "feddit.org",
    "lemmy.ca",
    "aussie.zone",
    "programming.dev",
    "beehaw.org",
    "mander.xyz",
    "discuss.tchncs.de",
    "lemmy.dbzer0.com",
    "infosec.pub",
    "blahaj.zone",
    "lemmy.zip",
    "slrpnk.net"
]

function parse(json) {
    var list
    try {
        list = JSON.parse(json)
    } catch (e) {
        return []
    }
    if (!Array.isArray(list)) return []
    var accounts = []
    for (var i = 0; i < list.length; i++) {
        var account = list[i]
        if (!account || typeof account.instance !== "string" || !account.instance) continue
        if (typeof account.username !== "string" || !account.username) continue
        // A saved account without a token cannot be used to act on the server.
        if (typeof account.token !== "string" || !account.token) continue
        accounts.push({
            instance: account.instance,
            username: account.username,
            token: account.token
        })
    }
    return accounts
}

function indexOf(accounts, account) {
    for (var i = 0; i < accounts.length; i++) {
        if (accounts[i].instance === account.instance &&
            accounts[i].username === account.username) {
            return i
        }
    }
    return -1
}

function clampIndex(index, length) {
    if (length <= 0) return 0
    if (!(index >= 0)) return 0
    return index >= length ? length - 1 : index
}

function add(accounts, account) {
    var next = (accounts || []).slice()
    var index = indexOf(next, account)
    if (index >= 0) {
        next[index] = account
    } else {
        next.push(account)
        index = next.length - 1
    }
    return { accounts: next, index: index }
}

function remove(accounts, index, activeIndex) {
    var next = (accounts || []).slice()
    if (!(index >= 0) || index >= next.length) {
        return {
            accounts: next,
            defaultIndex: clampIndex(activeIndex, next.length)
        }
    }
    next.splice(index, 1)
    var nextActive = activeIndex
    if (index < activeIndex) nextActive = activeIndex - 1
    else if (index === activeIndex) nextActive = index
    return {
        accounts: next,
        defaultIndex: clampIndex(nextActive, next.length)
    }
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        knownInstances: knownInstances,
        parse: parse,
        indexOf: indexOf,
        clampIndex: clampIndex,
        add: add,
        remove: remove
    }
}
