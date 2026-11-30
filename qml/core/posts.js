// Turns raw Lemmy PostView data into the flat objects the feed list uses.

function externalUrl(value) {
    if (typeof value !== "string") return ""
    var s = value.trim()
    return /^https?:\/\/[^\s]+$/i.test(s) ? s : ""
}

function number(value) {
    var n = Number(value)
    return isFinite(n) ? n : 0
}

function toItem(view) {
    view = view || {}
    var post = view.post || {}
    var counts = view.counts || {}
    var community = view.community || {}
    var creator = view.creator || {}
    var body = typeof post.body === "string" ? post.body.trim() : ""
    var myVote = view.my_vote === 1 || view.my_vote === -1 ? view.my_vote : 0

    return {
        postId: post.id || 0,
        title: post.name || "",
        body: body,
        url: externalUrl(post.url),
        communityId: community.id || 0,
        community: community.title || community.name || "",
        creator: creator.display_name || creator.name || "",
        score: number(counts.score),
        comments: number(counts.comments),
        myVote: myVote,
        voting: false
    }
}

function nextVote(current, pressed) {
    return current === pressed ? 0 : pressed
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        externalUrl: externalUrl,
        toItem: toItem,
        nextVote: nextVote
    }
}
