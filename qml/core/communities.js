// Turns raw Lemmy CommunityView data into the flat objects the community list
// uses.

function number(value) {
    var n = Number(value)
    return isFinite(n) ? n : 0
}

function instanceOf(community, fallback) {
    var actor = typeof community.actor_id === "string" ? community.actor_id : ""
    var match = /^[a-z][a-z0-9+.-]*:\/\/([^\/?#]+)/i.exec(actor)
    if (match) return match[1].toLowerCase()
    return community.local ? String(fallback || "").toLowerCase() : ""
}

function subscription(value) {
    if (value === "Subscribed" || value === "Pending") return value
    return "NotSubscribed"
}

function moderatorNames(moderators) {
    var names = []
    moderators = moderators || []
    for (var i = 0; i < moderators.length; i++) {
        var person = moderators[i] && moderators[i].moderator
        if (!person) continue
        var name = String(person.display_name || person.name || "").trim()
        if (name) names.push(name)
    }
    return names
}

function toItem(view, fallbackInstance) {
    view = view || {}
    var community = view.community || {}
    var counts = view.counts || {}

    return {
        communityId: community.id || 0,
        name: community.name || "",
        title: community.title || community.name || "",
        description: typeof community.description === "string"
            ? community.description.trim()
            : "",
        instance: instanceOf(community, fallbackInstance),
        subscribers: number(counts.subscribers),
        posts: number(counts.posts),
        subscribed: subscription(view.subscribed),
        busy: false
    }
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        toItem: toItem,
        subscription: subscription,
        moderatorNames: moderatorNames
    }
}
