// Turns raw Lemmy CommentView data into the flat, indented list the comments
// page renders.

function number(value) {
    var n = Number(value)
    return isFinite(n) ? n : 0
}

function depthOf(path) {
    if (typeof path !== "string" || path === "") return 0
    // Lemmy paths look like "0.<root>.<child>..."; the leading 0 is the post.
    return Math.max(0, path.split(".").length - 2)
}

function creatorHandle(creator) {
    creator = creator || {}
    var name = typeof creator.name === "string" ? creator.name : ""
    var match = /^[a-z][a-z0-9+.-]*:\/\/([^\/?#]+)/i.exec(String(creator.actor_id || ""))
    return name && match ? name + "@" + match[1].toLowerCase() : name
}

function parentId(path) {
    if (typeof path !== "string") return 0
    var parts = path.split(".")
    if (parts.length < 3) return 0
    return number(parts[parts.length - 2])
}

function toItem(view) {
    view = view || {}
    var comment = view.comment || {}
    var counts = view.counts || {}
    var creator = view.creator || {}
    var body = typeof comment.content === "string" ? comment.content.trim() : ""
    var path = typeof comment.path === "string" ? comment.path : ""

    return {
        commentId: comment.id || 0,
        body: body,
        creator: creator.display_name || creator.name || "",
        creatorHandle: creatorHandle(creator),
        published: comment.published || "",
        path: path,
        depth: depthOf(path),
        score: number(counts.score),
        myVote: view.my_vote === 1 || view.my_vote === -1 ? view.my_vote : 0,
        voting: false
    }
}

function byScore(a, b) {
    var diff = b.item.score - a.item.score
    return diff !== 0 ? diff : a.item.commentId - b.item.commentId
}

// Returns the comments visible with the given collapsed comment ids, adding
// the visible hidden-reply count and collapsed state to each returned item.
function visible(items, collapsed) {
    collapsed = collapsed || {}
    var result = []
    for (var i = 0; i < items.length; i++) {
        var item = items[i]
        if (hiddenByAncestor(item.path, collapsed)) continue
        var copy = {}
        for (var key in item) copy[key] = item[key]
        copy.hiddenCount = descendantCount(items, item.path)
        copy.collapsed = copy.hiddenCount > 0 &&
            collapsed[String(item.commentId)] === true
        result.push(copy)
    }
    return result
}

function hiddenByAncestor(path, collapsed) {
    if (typeof path !== "string") return false
    var parts = path.split(".")
    for (var i = 1; i < parts.length - 1; i++) {
        if (collapsed[parts[i]] === true) return true
    }
    return false
}

function descendantCount(items, path) {
    if (typeof path !== "string" || path === "") return 0
    var prefix = path + "."
    var count = 0
    for (var i = 0; i < items.length; i++) {
        if (typeof items[i].path === "string" &&
                items[i].path.indexOf(prefix) === 0) count++
    }
    return count
}

// Sorts each sibling group by score, then flattens depth-first so replies stay
// under their parent. Comments whose parent is not in the response become roots.
function threaded(items) {
    var nodes = []
    var byId = {}
    var i

    for (i = 0; i < items.length; i++) {
        var node = { item: items[i], children: [] }
        nodes.push(node)
        if (items[i].commentId) byId[String(items[i].commentId)] = node
    }

    var roots = []
    for (i = 0; i < nodes.length; i++) {
        var parent = byId[String(parentId(nodes[i].item.path))]
        if (parent && parent !== nodes[i]) {
            parent.children.push(nodes[i])
        } else {
            roots.push(nodes[i])
        }
    }

    var ordered = []
    function append(list, depth) {
        list.sort(byScore)
        for (var j = 0; j < list.length; j++) {
            list[j].item.depth = depth
            ordered.push(list[j].item)
            append(list[j].children, depth + 1)
        }
    }
    append(roots, 0)
    return ordered
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        depthOf: depthOf,
        creatorHandle: creatorHandle,
        parentId: parentId,
        toItem: toItem,
        visible: visible,
        threaded: threaded
    }
}
