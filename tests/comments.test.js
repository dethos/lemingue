const test = require("node:test")
const assert = require("node:assert")

const comments = require("../qml/core/comments.js")

test("toItem maps a CommentView to comment fields", () => {
    const item = comments.toItem({
        comment: {
            id: 7,
            content: "  A reply.  ",
            path: "0.3.7",
            published: "2024-06-02T10:00:00Z"
        },
        creator: { name: "bob", display_name: "Bob" },
        counts: { score: 4, child_count: 2 },
        my_vote: -1
    })

    assert.deepStrictEqual(item, {
        commentId: 7,
        body: "A reply.",
        creator: "Bob",
        creatorHandle: "bob",
        published: "2024-06-02T10:00:00Z",
        path: "0.3.7",
        depth: 1,
        score: 4,
        myVote: -1,
        voting: false
    })
})

test("toItem tolerates missing optional fields", () => {
    const item = comments.toItem({
        comment: { id: 9, content: null, path: "" },
        creator: { name: "alice" },
        counts: {},
        my_vote: null
    })

    assert.strictEqual(item.body, "")
    assert.strictEqual(item.creator, "alice")
    assert.strictEqual(item.published, "")
    assert.strictEqual(item.depth, 0)
    assert.strictEqual(item.score, 0)
    assert.strictEqual(item.myVote, 0)
})

test("toItem ignores unknown vote values", () => {
    assert.strictEqual(comments.toItem({ my_vote: 2 }).myVote, 0)
    assert.strictEqual(comments.toItem({ my_vote: 1 }).myVote, 1)
})

test("depthOf counts comment levels under the post", () => {
    assert.strictEqual(comments.depthOf("0.1"), 0)
    assert.strictEqual(comments.depthOf("0.1.2"), 1)
    assert.strictEqual(comments.depthOf("0.1.2.3"), 2)
    assert.strictEqual(comments.depthOf(""), 0)
    assert.strictEqual(comments.depthOf(null), 0)
})

test("parentId reads the previous comment from the path", () => {
    assert.strictEqual(comments.parentId("0.1"), 0)
    assert.strictEqual(comments.parentId("0.1.2"), 1)
    assert.strictEqual(comments.parentId("0.1.2.3"), 2)
    assert.strictEqual(comments.parentId(""), 0)
})

test("threaded keeps replies under their parent, sorted by score", () => {
    const ordered = comments.threaded([
        { commentId: 1, path: "0.1", depth: 0, score: 5 },
        { commentId: 2, path: "0.2", depth: 0, score: 9 },
        { commentId: 3, path: "0.2.3", depth: 1, score: 4 },
        { commentId: 4, path: "0.2.4", depth: 1, score: 8 },
        { commentId: 5, path: "0.2.4.5", depth: 2, score: 1 }
    ])

    assert.deepStrictEqual(ordered.map((item) => item.commentId), [2, 4, 5, 3, 1])
    assert.deepStrictEqual(ordered.map((item) => item.depth), [0, 1, 2, 1, 0])
})

test("threaded treats a missing parent as a root", () => {
    const ordered = comments.threaded([
        { commentId: 1, path: "0.99.1", depth: 1, score: 3 },
        { commentId: 2, path: "0.99.1.2", depth: 2, score: 2 },
        { commentId: 3, path: "0.3", depth: 0, score: 1 }
    ])

    assert.deepStrictEqual(ordered.map((item) => item.commentId), [1, 2, 3])
    assert.deepStrictEqual(ordered.map((item) => item.depth), [0, 1, 0])
})

test("threaded breaks score ties by comment id", () => {
    const ordered = comments.threaded([
        { commentId: 9, path: "0.9", depth: 0, score: 5 },
        { commentId: 4, path: "0.4", depth: 0, score: 5 }
    ])

    assert.deepStrictEqual(ordered.map((item) => item.commentId), [4, 9])
})

test("threaded returns an empty list for no comments", () => {
    assert.deepStrictEqual(comments.threaded([]), [])
})

test("threaded links a child that appears before its parent", () => {
    const ordered = comments.threaded([
        { commentId: 5, path: "0.1.5", depth: 1, score: 100 },
        { commentId: 1, path: "0.1", depth: 0, score: 1 }
    ])

    assert.deepStrictEqual(ordered.map((item) => item.commentId), [1, 5])
    assert.deepStrictEqual(ordered.map((item) => item.depth), [0, 1])
})

test("visible hides descendants of a collapsed comment", () => {
    const ordered = comments.threaded([
        { commentId: 1, path: "0.1", depth: 0, score: 5 },
        { commentId: 2, path: "0.2", depth: 0, score: 9 },
        { commentId: 3, path: "0.2.3", depth: 1, score: 4 },
        { commentId: 4, path: "0.2.4", depth: 1, score: 8 },
        { commentId: 5, path: "0.2.4.5", depth: 2, score: 1 }
    ])

    const shown = comments.visible(ordered, { 2: true })

    assert.deepStrictEqual(shown.map((item) => item.commentId), [2, 1])
    assert.strictEqual(shown[0].hiddenCount, 3)
    assert.strictEqual(shown[0].collapsed, true)
    assert.strictEqual(shown[1].collapsed, false)
})

test("visible keeps other branches when a child is collapsed", () => {
    const ordered = comments.threaded([
        { commentId: 2, path: "0.2", depth: 0, score: 9 },
        { commentId: 3, path: "0.2.3", depth: 1, score: 4 },
        { commentId: 4, path: "0.2.4", depth: 1, score: 8 },
        { commentId: 5, path: "0.2.4.5", depth: 2, score: 1 }
    ])

    const shown = comments.visible(ordered, { 4: true })

    assert.deepStrictEqual(shown.map((item) => item.commentId), [2, 4, 3])
    assert.strictEqual(shown[1].hiddenCount, 1)
    assert.strictEqual(shown[1].collapsed, true)
})
