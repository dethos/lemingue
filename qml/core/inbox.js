// Turns Lemmy reply, mention and private-message views into one inbox list.

function number(value) {
    var n = Number(value)
    return isFinite(n) ? n : 0
}

function text(value) {
    return typeof value === "string" ? value.trim() : ""
}

function externalUrl(value) {
    var s = text(value)
    return /^https?:\/\/[^\s]+$/i.test(s) ? s : ""
}

function creatorName(creator) {
    creator = creator || {}
    return creator.display_name || creator.name || ""
}

function creatorHandle(creator) {
    creator = creator || {}
    var name = typeof creator.name === "string" ? creator.name : ""
    var match = /^[a-z][a-z0-9+.-]*:\/\/([^\/?#]+)/i.exec(String(creator.actor_id || ""))
    return name && match ? name + "@" + match[1].toLowerCase() : name
}

function commentItem(view, kind) {
    view = view || {}
    var note = kind === "reply" ? view.comment_reply : view.person_mention
    note = note || {}
    var comment = view.comment || {}
    var post = view.post || {}
    var community = view.community || {}
    var counts = view.counts || {}
    var creator = view.creator || {}

    return {
        kind: kind,
        key: kind + "-" + number(note.id),
        notificationId: number(note.id),
        commentId: number(comment.id),
        postId: number(post.id),
        postTitle: text(post.name),
        postBody: text(post.body),
        postUrl: externalUrl(post.url),
        body: text(comment.content),
        creator: creatorName(creator),
        creatorHandle: creatorHandle(creator),
        creatorId: number(creator.id),
        community: text(community.title) || text(community.name),
        published: note.published || comment.published || "",
        read: note.read === true,
        score: number(counts.score),
        myVote: view.my_vote === 1 || view.my_vote === -1 ? view.my_vote : 0,
        hasPost: number(post.id) > 0,
        voting: false,
        marking: false
    }
}

function messageItem(view) {
    view = view || {}
    var message = view.private_message || {}
    var creator = view.creator || {}

    return {
        kind: "message",
        key: "message-" + number(message.id),
        notificationId: number(message.id),
        commentId: 0,
        postId: 0,
        postTitle: "",
        postBody: "",
        postUrl: "",
        body: text(message.content),
        creator: creatorName(creator),
        creatorHandle: creatorHandle(creator),
        creatorId: number(creator.id),
        community: "",
        published: message.published || "",
        read: message.read === true,
        score: 0,
        myVote: 0,
        hasPost: false,
        voting: false,
        marking: false
    }
}

function byNewest(a, b) {
    var left = String(a.published)
    var right = String(b.published)
    if (left !== right) return left < right ? 1 : -1
    return b.notificationId - a.notificationId
}

function toItems(data) {
    data = data || {}
    var items = []
    var i

    for (i = 0; i < (data.replies || []).length; i++) {
        items.push(commentItem(data.replies[i], "reply"))
    }
    for (i = 0; i < (data.mentions || []).length; i++) {
        items.push(commentItem(data.mentions[i], "mention"))
    }
    for (i = 0; i < (data.privateMessages || []).length; i++) {
        items.push(messageItem(data.privateMessages[i]))
    }
    items.sort(byNewest)
    return items
}

function vote(view) {
    view = view || {}
    var counts = view.counts || {}
    return {
        score: number(counts.score),
        myVote: view.my_vote === 1 || view.my_vote === -1 ? view.my_vote : 0
    }
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        toItems: toItems,
        vote: vote
    }
}
