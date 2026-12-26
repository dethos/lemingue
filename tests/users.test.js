const test = require("node:test")
const assert = require("node:assert")

const users = require("../qml/core/users.js")

test("profile maps a person view with counts and handle", () => {
    const item = users.profile({
        person: {
            id: 9,
            name: "bob",
            display_name: "Bob",
            actor_id: "https://lemmy.ml/u/bob",
            bio: "  Hello  ",
            avatar: "https://lemmy.ml/avatar.png",
            published: "2024-01-02T03:04:05Z"
        },
        counts: { post_count: 4, comment_count: 12 }
    })

    assert.deepStrictEqual(item, {
        personId: 9,
        name: "bob",
        displayName: "Bob",
        handle: "bob@lemmy.ml",
        instance: "lemmy.ml",
        avatar: "https://lemmy.ml/avatar.png",
        bio: "Hello",
        posts: 4,
        comments: 12,
        joined: "2024-01-02T03:04:05Z",
        busy: false
    })
})

test("profile falls back to the account instance and drops unsafe avatars", () => {
    const item = users.profile({
        person: {
            name: "alice",
            local: true,
            avatar: "javascript:alert(1)"
        }
    }, "Lemmy.World")

    assert.strictEqual(item.displayName, "alice")
    assert.strictEqual(item.handle, "alice@lemmy.world")
    assert.strictEqual(item.avatar, "")
    assert.strictEqual(item.posts, 0)
    assert.strictEqual(item.comments, 0)
})

test("activity merges posts and comments newest first", () => {
    const items = users.activity({
        posts: [{
            post: {
                id: 42,
                name: "Hello",
                body: "Post body",
                url: "https://example.com",
                published: "2024-06-01T10:00:00Z"
            },
            creator: { name: "bob", display_name: "Bob" },
            community: { id: 12, title: "Test" },
            counts: { score: 5, comments: 3 },
            my_vote: 1
        }],
        comments: [{
            comment: {
                id: 7,
                content: "A reply",
                published: "2024-06-02T10:00:00Z"
            },
            post: {
                id: 42,
                name: "Hello",
                body: "Post body",
                published: "2024-06-01T10:00:00Z"
            },
            creator: { name: "bob" },
            community: { id: 12, title: "Test" },
            counts: { score: 4 },
            my_vote: -1
        }]
    })

    assert.deepStrictEqual(items.map((item) => item.kind), ["comment", "post"])
    assert.strictEqual(items[0].key, "comment-7")
    assert.strictEqual(items[0].postId, 42)
    assert.strictEqual(items[0].body, "A reply")
    assert.strictEqual(items[0].postBody, "Post body")
    assert.strictEqual(items[0].score, 4)
    assert.strictEqual(items[0].myVote, -1)
    assert.strictEqual(items[1].key, "post-42")
    assert.strictEqual(items[1].title, "Hello")
    assert.strictEqual(items[1].url, "https://example.com")
    assert.strictEqual(items[1].comments, 3)
    assert.strictEqual(items[1].creatorHandle, "bob")
})

test("activity tolerates missing fields", () => {
    const items = users.activity({ posts: [{}], comments: [{}] })

    assert.strictEqual(items.length, 2)
    assert.ok(items.every((item) => item.key.indexOf("undefined") === -1))
    assert.ok(items.every((item) => item.score === 0 && item.myVote === 0))
})

test("vote reads the updated score and vote", () => {
    assert.deepStrictEqual(users.vote({
        counts: { score: -3 },
        my_vote: -1
    }), { score: -3, myVote: -1 })

    assert.deepStrictEqual(users.vote({}), { score: 0, myVote: 0 })
})
