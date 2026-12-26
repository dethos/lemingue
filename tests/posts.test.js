const test = require("node:test")
const assert = require("node:assert")

const posts = require("../qml/core/posts.js")

const fullView = {
    post: {
        id: 42,
        name: "Hello Lemmy",
        url: "https://example.com/article",
        thumbnail_url: "https://example.com/thumb.jpg",
        body: "  A short description.  ",
        published: "2024-06-02T10:00:00Z"
    },
    creator: { name: "alice", display_name: "Alice" },
    community: { id: 9, name: "test", title: "Test Community" },
    counts: { score: 5, comments: 3 },
    my_vote: 1
}

test("toItem maps a PostView to feed fields", () => {
    assert.deepStrictEqual(posts.toItem(fullView), {
        postId: 42,
        title: "Hello Lemmy",
        body: "A short description.",
        url: "https://example.com/article",
        thumbnail: "https://example.com/thumb.jpg",
        communityId: 9,
        community: "Test Community",
        creator: "Alice",
        creatorHandle: "alice",
        published: "2024-06-02T10:00:00Z",
        score: 5,
        comments: 3,
        myVote: 1,
        voting: false
    })
})

test("toItem builds a federated creator handle from the actor id", () => {
    const item = posts.toItem({
        creator: {
            name: "alice",
            actor_id: "https://lemmy.ml/u/alice"
        }
    })

    assert.strictEqual(item.creatorHandle, "alice@lemmy.ml")
})

test("domain extracts the display host", () => {
    assert.strictEqual(posts.domain("https://www.example.com/article?id=1"), "example.com")
    assert.strictEqual(posts.domain("http://news.example.org:8080/a"), "news.example.org:8080")
    assert.strictEqual(posts.domain("javascript:alert(1)"), "")
    assert.strictEqual(posts.domain(null), "")
})

test("toItem tolerates missing optional fields", () => {
    const item = posts.toItem({
        post: { id: 7, name: "Text post", url: null },
        creator: { name: "bob" },
        community: { name: "news" },
        counts: {},
        my_vote: null
    })

    assert.strictEqual(item.body, "")
    assert.strictEqual(item.url, "")
    assert.strictEqual(item.thumbnail, "")
    assert.strictEqual(item.creator, "bob")
    assert.strictEqual(item.published, "")
    assert.strictEqual(item.communityId, 0)
    assert.strictEqual(item.community, "news")
    assert.strictEqual(item.score, 0)
    assert.strictEqual(item.comments, 0)
    assert.strictEqual(item.myVote, 0)
})

test("toItem drops non-http links", () => {
    const item = posts.toItem({
        post: { id: 1, name: "Bad", url: "javascript:alert(1)" }
    })

    assert.strictEqual(item.url, "")
    assert.strictEqual(item.thumbnail, "")
})

test("toItem ignores unknown vote values", () => {
    assert.strictEqual(posts.toItem({ my_vote: 2 }).myVote, 0)
    assert.strictEqual(posts.toItem({ my_vote: -1 }).myVote, -1)
})

test("nextVote toggles the current vote", () => {
    assert.strictEqual(posts.nextVote(0, 1), 1)
    assert.strictEqual(posts.nextVote(1, 1), 0)
    assert.strictEqual(posts.nextVote(-1, 1), 1)
    assert.strictEqual(posts.nextVote(1, -1), -1)
})
