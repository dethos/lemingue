// Turns Lemmy person details and activity into the flat objects the profile
// page renders.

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

function instanceOf(person, fallbackInstance) {
    var actor = typeof person.actor_id === "string" ? person.actor_id : ""
    var match = /^[a-z][a-z0-9+.-]*:\/\/([^\/?#]+)/i.exec(actor)
    if (match) return match[1].toLowerCase()
    return person.local ? String(fallbackInstance || "").toLowerCase() : ""
}

function creatorHandle(creator) {
    creator = creator || {}
    var name = typeof creator.name === "string" ? creator.name : ""
    var match = /^[a-z][a-z0-9+.-]*:\/\/([^\/?#]+)/i.exec(String(creator.actor_id || ""))
    return name && match ? name + "@" + match[1].toLowerCase() : name
}

function handle(person, fallbackInstance) {
    person = person || {}
    var name = text(person.name)
    var instance = instanceOf(person, fallbackInstance)
    if (!name) return ""
    return instance ? name + "@" + instance : name
}

function profile(view, fallbackInstance) {
    view = view || {}
    var person = view.person || {}
    var counts = view.counts || {}
    var name = text(person.name)

    return {
        personId: number(person.id),
        name: name,
        displayName: text(person.display_name) || name,
        handle: handle(person, fallbackInstance),
        instance: instanceOf(person, fallbackInstance),
        avatar: externalUrl(person.avatar),
        bio: text(person.bio),
        posts: number(counts.post_count),
        comments: number(counts.comment_count),
        joined: person.published || "",
        busy: false
    }
}

function postItem(view) {
    view = view || {}
    var post = view.post || {}
    var community = view.community || {}
    var creator = view.creator || {}
    var counts = view.counts || {}
    var title = text(post.name)
    var body = text(post.body)
    var url = externalUrl(post.url)

    return {
        kind: "post",
        key: "post-" + number(post.id),
        postId: number(post.id),
        commentId: 0,
        title: title,
        postTitle: title,
        postBody: body,
        postUrl: url,
        postThumbnail: externalUrl(post.thumbnail_url),
        postPublished: post.published || "",
        body: body,
        url: url,
        thumbnail: externalUrl(post.thumbnail_url),
        communityId: number(community.id),
        community: text(community.title) || text(community.name),
        creator: text(creator.display_name) || text(creator.name),
        creatorHandle: creatorHandle(creator),
        published: post.published || "",
        score: number(counts.score),
        comments: number(counts.comments),
        myVote: view.my_vote === 1 || view.my_vote === -1 ? view.my_vote : 0,
        voting: false
    }
}

function commentItem(view) {
    view = view || {}
    var comment = view.comment || {}
    var post = view.post || {}
    var community = view.community || {}
    var creator = view.creator || {}
    var counts = view.counts || {}
    var title = text(post.name)
    var postBody = text(post.body)
    var postUrl = externalUrl(post.url)
    var postThumbnail = externalUrl(post.thumbnail_url)

    return {
        kind: "comment",
        key: "comment-" + number(comment.id),
        postId: number(post.id),
        commentId: number(comment.id),
        title: title,
        postTitle: title,
        postBody: postBody,
        postUrl: postUrl,
        postThumbnail: postThumbnail,
        postPublished: post.published || "",
        body: text(comment.content),
        url: "",
        thumbnail: "",
        communityId: number(community.id),
        community: text(community.title) || text(community.name),
        creator: text(creator.display_name) || text(creator.name),
        creatorHandle: creatorHandle(creator),
        published: comment.published || "",
        score: number(counts.score),
        comments: 0,
        myVote: view.my_vote === 1 || view.my_vote === -1 ? view.my_vote : 0,
        voting: false
    }
}

function byNewest(a, b) {
    var left = String(a.published)
    var right = String(b.published)
    if (left !== right) return left < right ? 1 : -1
    return String(a.key) < String(b.key) ? -1 : 1
}

function activity(data) {
    data = data || {}
    var items = []
    var i
    for (i = 0; i < (data.posts || []).length; i++) {
        items.push(postItem(data.posts[i]))
    }
    for (i = 0; i < (data.comments || []).length; i++) {
        items.push(commentItem(data.comments[i]))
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
        creatorHandle: creatorHandle,
        handle: handle,
        profile: profile,
        activity: activity,
        vote: vote
    }
}
