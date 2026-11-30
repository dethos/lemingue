const test = require("node:test")
const assert = require("node:assert")

const communities = require("../qml/core/communities.js")

test("toItem maps a CommunityView to list fields", () => {
    const item = communities.toItem({
        community: {
            id: 12,
            name: "linux",
            title: "Linux",
            actor_id: "https://lemmy.ml/c/linux",
            local: true,
            description: "  About Linux.  "
        },
        subscribed: "Subscribed",
        counts: { subscribers: 68967 }
    })

    assert.deepStrictEqual(item, {
        communityId: 12,
        name: "linux",
        title: "Linux",
        description: "About Linux.",
        instance: "lemmy.ml",
        subscribers: 68967,
        posts: 0,
        subscribed: "Subscribed",
        busy: false
    })
})

test("toItem uses the local instance when the actor id is missing", () => {
    const item = communities.toItem({
        community: { id: 2, name: "test", local: true },
        subscribed: "Pending"
    }, "Lemmy.World")

    assert.strictEqual(item.title, "test")
    assert.strictEqual(item.instance, "lemmy.world")
    assert.strictEqual(item.subscribed, "Pending")
    assert.strictEqual(item.subscribers, 0)
    assert.strictEqual(item.posts, 0)
    assert.strictEqual(item.description, "")
})

test("toItem tolerates missing fields and unknown subscription states", () => {
    const item = communities.toItem({ subscribed: "Blocked" })

    assert.strictEqual(item.communityId, 0)
    assert.strictEqual(item.title, "")
    assert.strictEqual(item.instance, "")
    assert.strictEqual(item.subscribed, "NotSubscribed")
})

test("subscription accepts the three Lemmy states", () => {
    assert.strictEqual(communities.subscription("Subscribed"), "Subscribed")
    assert.strictEqual(communities.subscription("NotSubscribed"), "NotSubscribed")
    assert.strictEqual(communities.subscription("Pending"), "Pending")
    assert.strictEqual(communities.subscription(undefined), "NotSubscribed")
})

test("moderatorNames uses display names and falls back to handles", () => {
    const names = communities.moderatorNames([
        { moderator: { name: "alice", display_name: "Alice" } },
        { moderator: { name: "bob" } },
        { moderator: {} },
        null
    ])

    assert.deepStrictEqual(names, ["Alice", "bob"])
    assert.deepStrictEqual(communities.moderatorNames(), [])
})
