const test = require("node:test")
const assert = require("node:assert")

const inbox = require("../qml/core/inbox.js")

const replyView = {
    comment_reply: { id: 11, read: false, published: "2024-06-02T10:00:00Z" },
    comment: { id: 21, content: "A reply", path: "0.21", post_id: 42 },
    creator: { id: 9, name: "bob" },
    post: {
        id: 42,
        name: "Hello Lemmy",
        body: "Post body",
        url: "https://example.com/article"
    },
    community: { id: 12, name: "test", title: "Test" },
    counts: { score: 4 },
    my_vote: 1
}

const mentionView = {
    person_mention: { id: 12, read: true, published: "2024-06-01T10:00:00Z" },
    comment: { id: 22, content: "Hello @alice", path: "0.22", post_id: 42 },
    creator: { id: 9, name: "bob" },
    post: { id: 42, name: "Hello Lemmy", body: "Post body" },
    community: { id: 12, name: "test", title: "Test" },
    counts: { score: 2 },
    my_vote: -1
}

const messageView = {
    private_message: {
        id: 31,
        content: "Hi there",
        read: false,
        published: "2024-06-03T10:00:00Z"
    },
    creator: { id: 10, name: "carol" },
    recipient: { id: 1, name: "alice" }
}

test("toItems merges replies, mentions and messages newest first", () => {
    const items = inbox.toItems({
        replies: [replyView],
        mentions: [mentionView],
        privateMessages: [messageView]
    })

    assert.deepStrictEqual(items.map((item) => item.kind),
                       ["message", "reply", "mention"])
    assert.deepStrictEqual(items.map((item) => item.key),
                           ["message-31", "reply-11", "mention-12"])
})

test("toItems maps a reply with its post, comment and vote", () => {
    const item = inbox.toItems({ replies: [replyView] })[0]

    assert.strictEqual(item.notificationId, 11)
    assert.strictEqual(item.commentId, 21)
    assert.strictEqual(item.postId, 42)
    assert.strictEqual(item.postTitle, "Hello Lemmy")
    assert.strictEqual(item.postBody, "Post body")
    assert.strictEqual(item.postUrl, "https://example.com/article")
    assert.strictEqual(item.body, "A reply")
    assert.strictEqual(item.creator, "bob")
    assert.strictEqual(item.community, "Test")
    assert.strictEqual(item.read, false)
    assert.strictEqual(item.score, 4)
    assert.strictEqual(item.myVote, 1)
    assert.strictEqual(item.hasPost, true)
})

test("toItems maps a private message without a post or vote", () => {
    const item = inbox.toItems({ privateMessages: [messageView] })[0]

    assert.strictEqual(item.kind, "message")
    assert.strictEqual(item.notificationId, 31)
    assert.strictEqual(item.creatorId, 10)
    assert.strictEqual(item.body, "Hi there")
    assert.strictEqual(item.read, false)
    assert.strictEqual(item.hasPost, false)
    assert.strictEqual(item.postId, 0)
    assert.strictEqual(item.commentId, 0)
    assert.strictEqual(item.score, 0)
})

test("toItems keeps read mentions marked read", () => {
    const item = inbox.toItems({ mentions: [mentionView] })[0]
    assert.strictEqual(item.kind, "mention")
    assert.strictEqual(item.read, true)
    assert.strictEqual(item.myVote, -1)
})

test("vote reads the updated comment score and vote", () => {
    assert.deepStrictEqual(inbox.vote({
        counts: { score: -3 },
        my_vote: -1
    }), { score: -3, myVote: -1 })

    assert.deepStrictEqual(inbox.vote({}), { score: 0, myVote: 0 })
})

test("toItems tolerates missing notification fields", () => {
    const items = inbox.toItems({ replies: [{}], mentions: [{}], privateMessages: [{}] })

    assert.strictEqual(items.length, 3)
    assert.strictEqual(items[0].notificationId, 0)
    assert.strictEqual(items[0].hasPost, false)
    assert.strictEqual(items[0].read, false)
    assert.ok(items.every((item) => item.key.indexOf("undefined") === -1))
})
