const test = require("node:test")
const assert = require("node:assert")

const api = require("../qml/core/api.js")
const accounts = require("../qml/core/accounts.js")

class FakeXHR {
    constructor() {
        this.readyState = 0
        this.status = 0
        this.responseText = ""
        this.headers = {}
    }

    open(method, url) {
        this.method = method
        this.url = url
    }

    setRequestHeader(name, value) {
        this.headers[name] = value
    }

    send(body) {
        this.body = body
        const response = FakeXHR.responses.length > 0
            ? FakeXHR.responses.shift()
            : FakeXHR.next
        this.status = response.status
        this.responseText = response.body === undefined ? "" : JSON.stringify(response.body)
        this.readyState = FakeXHR.DONE
        FakeXHR.last = this
        FakeXHR.requests.push(this)
        this.onreadystatechange()
    }
}

FakeXHR.DONE = 4
FakeXHR.next = { status: 200, body: {} }
FakeXHR.responses = []
FakeXHR.requests = []

test.beforeEach(() => {
    global.XMLHttpRequest = FakeXHR
    FakeXHR.responses = []
    FakeXHR.requests = []
    FakeXHR.last = null
})

test("normalizeInstance adds a scheme and strips trailing slashes", () => {
    assert.strictEqual(api.normalizeInstance("lemmy.world"), "https://lemmy.world")
    assert.strictEqual(api.normalizeInstance("  lemmy.world/  "), "https://lemmy.world")
    assert.strictEqual(api.normalizeInstance("http://localhost:8536/"), "http://localhost:8536")
    assert.strictEqual(api.normalizeInstance(""), "")
})

test("host drops the scheme", () => {
    assert.strictEqual(api.host("https://lemmy.world/"), "lemmy.world")
})

test("buildUrl encodes query parameters", () => {
    assert.strictEqual(
        api.buildUrl("lemmy.world", "post/list", { sort: "Top Day", limit: 20 }),
        "https://lemmy.world/api/v3/post/list?sort=Top%20Day&limit=20"
    )
    assert.strictEqual(
        api.buildUrl("https://lemmy.ml", "post/list"),
        "https://lemmy.ml/api/v3/post/list"
    )
})

test("login posts credentials and returns the token", () => {
    FakeXHR.next = { status: 200, body: { jwt: "token-123" } }
    let result

    api.login("lemmy.world", "alice", "secret", (error, token) => {
        result = { error, token }
    })

    assert.strictEqual(result.error, null)
    assert.strictEqual(result.token, "token-123")
    assert.strictEqual(FakeXHR.last.url, "https://lemmy.world/api/v3/user/login")
    assert.strictEqual(FakeXHR.last.headers["Content-Type"], "application/json")
    assert.deepStrictEqual(JSON.parse(FakeXHR.last.body), {
        username_or_email: "alice",
        password: "secret"
    })
})

test("instanceProblem accepts secure and local instances", () => {
    assert.strictEqual(api.instanceProblem("lemmy.world"), "")
    assert.strictEqual(api.instanceProblem("https://lemmy.world/"), "")
    assert.strictEqual(api.instanceProblem("https://example.com/lemmy"), "")
    assert.strictEqual(api.instanceProblem("http://localhost:8536"), "")
    assert.strictEqual(api.instanceProblem("http://127.0.0.1:8536"), "")
})

test("instanceProblem rejects token-leaking or ambiguous addresses", () => {
    assert.notStrictEqual(api.instanceProblem(""), "")
    assert.notStrictEqual(api.instanceProblem("ftp://lemmy.world"), "")
    assert.notStrictEqual(api.instanceProblem("http://lemmy.world"), "")
    assert.notStrictEqual(api.instanceProblem("https://user@evil.example"), "")
    assert.notStrictEqual(api.instanceProblem("https://evil.example?next=lemmy.world"), "")
    assert.notStrictEqual(api.instanceProblem("https://lemmy.world:99999"), "")
    assert.notStrictEqual(api.instanceProblem("https://lemmy world"), "")
})

test("login refuses plain HTTP to a remote instance", () => {
    FakeXHR.last = null
    let result

    api.login("http://lemmy.world", "alice", "secret", (error) => {
        result = error
    })

    assert.strictEqual(result, "Use https:// for remote instances")
    assert.strictEqual(FakeXHR.last, null)
})

const postView = {
    post: {
        id: 42,
        name: "Hello Lemmy",
        url: "https://example.com/article",
        body: null,
        ap_id: "https://lemmy.world/post/42"
    },
    creator: { name: "alice" },
    community: { name: "test", title: "Test" },
    counts: { score: 5, comments: 3 },
    my_vote: 1
}

test("feed requests the subscribed posts with the token", () => {
    FakeXHR.next = { status: 200, body: { posts: [postView] } }
    let result

    api.feed("lemmy.world", "token-123", (error, posts) => {
        result = { error, posts }
    })

    assert.strictEqual(result.error, null)
    assert.strictEqual(result.posts.length, 1)
    assert.strictEqual(result.posts[0].post.name, "Hello Lemmy")
    assert.strictEqual(
        FakeXHR.last.url,
        "https://lemmy.world/api/v3/post/list?type_=Subscribed&sort=Hot&limit=20"
    )
    assert.strictEqual(FakeXHR.last.method, "GET")
    assert.strictEqual(FakeXHR.last.headers["Authorization"], "Bearer token-123")
})

test("feed rejects an unexpected response", () => {
    FakeXHR.next = { status: 200, body: { nope: true } }
    let result

    api.feed("lemmy.world", "token-123", (error) => {
        result = error
    })

    assert.strictEqual(result, "Unexpected response from lemmy.world")
})

test("vote posts the score and returns the updated view", () => {
    FakeXHR.next = { status: 200, body: { post_view: postView } }
    let result

    api.vote("lemmy.world", "token-123", 42, -1, (error, view) => {
        result = { error, view }
    })

    assert.strictEqual(result.error, null)
    assert.strictEqual(result.view.post.id, 42)
    assert.strictEqual(FakeXHR.last.url, "https://lemmy.world/api/v3/post/like")
    assert.strictEqual(FakeXHR.last.method, "POST")
    assert.strictEqual(FakeXHR.last.headers["Authorization"], "Bearer token-123")
    assert.deepStrictEqual(JSON.parse(FakeXHR.last.body), { post_id: 42, score: -1 })
})

test("vote rejects an invalid score without a request", () => {
    FakeXHR.last = null
    let result

    api.vote("lemmy.world", "token-123", 42, 2, (error) => {
        result = error
    })

    assert.strictEqual(result, "Invalid vote")
    assert.strictEqual(FakeXHR.last, null)
})

test("vote rejects a missing post_view", () => {
    FakeXHR.next = { status: 200, body: {} }
    let result

    api.vote("lemmy.world", "token-123", 42, 1, (error) => {
        result = error
    })

    assert.strictEqual(result, "Unexpected response from lemmy.world")
})

const commentView = {
    comment: { id: 7, content: "A reply", path: "0.7", post_id: 42 },
    creator: { name: "bob" },
    counts: { score: 3, child_count: 0 },
    my_vote: -1
}

test("comments requests the top comments for a post with the token", () => {
    FakeXHR.next = { status: 200, body: { comments: [commentView] } }
    let result

    api.comments("lemmy.world", "token-123", 42, (error, comments) => {
        result = { error, comments }
    })

    assert.strictEqual(result.error, null)
    assert.strictEqual(result.comments.length, 1)
    assert.strictEqual(result.comments[0].comment.id, 7)
    assert.strictEqual(
        FakeXHR.last.url,
        "https://lemmy.world/api/v3/comment/list?post_id=42&type_=All&sort=Top&limit=100&max_depth=8"
    )
    assert.strictEqual(FakeXHR.last.method, "GET")
    assert.strictEqual(FakeXHR.last.headers["Authorization"], "Bearer token-123")
})

test("comments requires a post id", () => {
    FakeXHR.last = null
    let result

    api.comments("lemmy.world", "token-123", 0, (error) => {
        result = error
    })

    assert.strictEqual(result, "Missing post")
    assert.strictEqual(FakeXHR.last, null)
})

test("comments rejects an unexpected response", () => {
    FakeXHR.next = { status: 200, body: { nope: true } }
    let result

    api.comments("lemmy.world", "token-123", 42, (error) => {
        result = error
    })

    assert.strictEqual(result, "Unexpected response from lemmy.world")
})

test("voteComment posts the score and returns the updated view", () => {
    FakeXHR.next = { status: 200, body: { comment_view: commentView } }
    let result

    api.voteComment("lemmy.world", "token-123", 7, 1, (error, view) => {
        result = { error, view }
    })

    assert.strictEqual(result.error, null)
    assert.strictEqual(result.view.comment.id, 7)
    assert.strictEqual(FakeXHR.last.url, "https://lemmy.world/api/v3/comment/like")
    assert.strictEqual(FakeXHR.last.method, "POST")
    assert.strictEqual(FakeXHR.last.headers["Authorization"], "Bearer token-123")
    assert.deepStrictEqual(JSON.parse(FakeXHR.last.body), { comment_id: 7, score: 1 })
})

test("voteComment rejects an invalid score without a request", () => {
    FakeXHR.last = null
    let result

    api.voteComment("lemmy.world", "token-123", 7, 2, (error) => {
        result = error
    })

    assert.strictEqual(result, "Invalid vote")
    assert.strictEqual(FakeXHR.last, null)
})

test("voteComment rejects a missing comment_view", () => {
    FakeXHR.next = { status: 200, body: {} }
    let result

    api.voteComment("lemmy.world", "token-123", 7, 1, (error) => {
        result = error
    })

    assert.strictEqual(result, "Unexpected response from lemmy.world")
})


test("notifications loads replies, mentions and private messages together", () => {
    FakeXHR.responses = [
        { status: 200, body: { replies: [replyView] } },
        { status: 200, body: { mentions: [mentionView] } },
        { status: 200, body: { private_messages: [privateMessageView] } }
    ]
    let result

    api.notifications("lemmy.world", "token-123", (error, data) => {
        result = { error, data }
    })

    assert.strictEqual(result.error, null)
    assert.strictEqual(result.data.replies.length, 1)
    assert.strictEqual(result.data.mentions.length, 1)
    assert.strictEqual(result.data.privateMessages.length, 1)
    assert.deepStrictEqual(FakeXHR.requests.map((request) => request.url), [
        "https://lemmy.world/api/v3/user/replies?sort=New&limit=50&unread_only=false",
        "https://lemmy.world/api/v3/user/mention?sort=New&limit=50&unread_only=false",
        "https://lemmy.world/api/v3/private_message/list?limit=50&unread_only=false"
    ])
    assert.ok(FakeXHR.requests.every(
        (request) => request.headers["Authorization"] === "Bearer token-123"
    ))
})

test("notifications rejects an unexpected response", () => {
    FakeXHR.responses = [
        { status: 200, body: { replies: [replyView] } },
        { status: 200, body: { nope: true } },
        { status: 200, body: { private_messages: [] } }
    ]
    let result

    api.notifications("lemmy.world", "token-123", (error) => {
        result = error
    })

    assert.strictEqual(result, "Unexpected response from lemmy.world")
})

test("markNotificationRead marks a comment reply read", () => {
    FakeXHR.next = { status: 200, body: { comment_reply_view: replyView } }
    let result

    api.markNotificationRead("lemmy.world", "token-123", "reply", 101, true,
                             (error, view) => {
        result = { error, view }
    })

    assert.strictEqual(result.error, null)
    assert.strictEqual(result.view.comment_reply.id, 101)
    assert.strictEqual(FakeXHR.last.url,
                       "https://lemmy.world/api/v3/comment/mark_as_read")
    assert.strictEqual(FakeXHR.last.method, "POST")
    assert.deepStrictEqual(JSON.parse(FakeXHR.last.body), {
        comment_reply_id: 101,
        read: true
    })
})

test("markNotificationRead marks a mention read", () => {
    FakeXHR.next = { status: 200, body: { person_mention_view: mentionView } }
    let result

    api.markNotificationRead("lemmy.world", "token-123", "mention", 102, true,
                             (error, view) => {
        result = { error, view }
    })

    assert.strictEqual(result.error, null)
    assert.strictEqual(result.view.person_mention.id, 102)
    assert.strictEqual(FakeXHR.last.url,
                       "https://lemmy.world/api/v3/user/mention/mark_as_read")
    assert.deepStrictEqual(JSON.parse(FakeXHR.last.body), {
        person_mention_id: 102,
        read: true
    })
})

test("markNotificationRead uses the private message endpoint", () => {
    FakeXHR.next = { status: 200, body: { private_message_view: privateMessageView } }
    let result

    api.markNotificationRead("lemmy.world", "token-123", "message", 301, true,
                             (error, view) => {
        result = { error, view }
    })

    assert.strictEqual(result.error, null)
    assert.strictEqual(result.view.private_message.id, 301)
    assert.strictEqual(FakeXHR.last.url,
                       "https://lemmy.world/api/v3/private_message/mark_as_read")
    assert.deepStrictEqual(JSON.parse(FakeXHR.last.body), {
        private_message_id: 301,
        read: true
    })
})

test("markNotificationRead rejects an unknown kind without a request", () => {
    let result

    api.markNotificationRead("lemmy.world", "token-123", "other", 101, true,
                             (error) => {
        result = error
    })

    assert.strictEqual(result, "Unknown notification")
    assert.strictEqual(FakeXHR.last, null)
})

test("createPrivateMessage posts the recipient and content", () => {
    FakeXHR.next = { status: 200, body: { private_message_view: privateMessageView } }
    let result

    api.createPrivateMessage("lemmy.world", "token-123", 10, "  Hello  ",
                             (error, view) => {
        result = { error, view }
    })

    assert.strictEqual(result.error, null)
    assert.strictEqual(result.view.private_message.id, 301)
    assert.strictEqual(FakeXHR.last.url, "https://lemmy.world/api/v3/private_message")
    assert.strictEqual(FakeXHR.last.method, "POST")
    assert.strictEqual(FakeXHR.last.headers["Authorization"], "Bearer token-123")
    assert.deepStrictEqual(JSON.parse(FakeXHR.last.body), {
        recipient_id: 10,
        content: "Hello"
    })
})

test("createPrivateMessage rejects empty content without a request", () => {
    let result

    api.createPrivateMessage("lemmy.world", "token-123", 10, "  ", (error) => {
        result = error
    })

    assert.strictEqual(result, "Enter a message")
    assert.strictEqual(FakeXHR.last, null)
})

test("login reports rejected credentials", () => {
    FakeXHR.next = { status: 401, body: { error: "incorrect_login" } }
    let result

    api.login("lemmy.world", "alice", "wrong", (error, token) => {
        result = { error, token }
    })

    assert.strictEqual(result.token, undefined)
    assert.strictEqual(result.error, "Incorrect username or password")
})

test("login reports an unreachable instance", () => {
    FakeXHR.next = { status: 0, body: undefined }
    let result

    api.login("lemmy.world", "alice", "secret", (error) => {
        result = error
    })

    assert.match(api.errorText(result), /^Can't reach lemmy\.world\./)
    assert.strictEqual(api.isNetworkError(result), true)
})

test("server outages are reported as network problems", () => {
    FakeXHR.next = { status: 503, body: undefined }
    let result

    api.feed("lemmy.world", "t", (error) => {
        result = error
    })

    assert.strictEqual(api.errorText(result),
                       "lemmy.world is temporarily unavailable. Try again later.")
    assert.strictEqual(api.isNetworkError(result), true)
})

test("unreadCount sums unread inbox items", () => {
    FakeXHR.next = {
        status: 200,
        body: { replies: 2, mentions: 1, private_messages: 3 }
    }
    let result

    api.unreadCount("lemmy.world", "t", (error, count) => {
        result = { error, count }
    })

    assert.strictEqual(result.error, null)
    assert.strictEqual(result.count, 6)
    assert.strictEqual(FakeXHR.last.url, "https://lemmy.world/api/v3/user/unread_count")
})

test("parse ignores corrupt or incomplete accounts", () => {
    assert.deepStrictEqual(accounts.parse("not json"), [])
    assert.deepStrictEqual(accounts.parse("{}"), [])
    assert.deepStrictEqual(
        accounts.parse(JSON.stringify([
            { instance: "https://lemmy.world", username: "alice", token: "t" },
            { instance: "https://lemmy.world", username: "no-token" },
            { instance: "", username: "bob", token: "t" },
            null
        ])),
        [{ instance: "https://lemmy.world", username: "alice", token: "t" }]
    )
})

test("parse keeps only instance, username and token", () => {
    const parsed = accounts.parse(JSON.stringify([
        {
            instance: "https://lemmy.world",
            username: "alice",
            token: "t",
            password: "must-not-survive"
        }
    ]))
    assert.deepStrictEqual(Object.keys(parsed[0]).sort(), ["instance", "token", "username"])
})

test("indexOf matches instance and username, ignoring the token", () => {
    const list = [{ instance: "https://lemmy.world", username: "alice", token: "old" }]
    assert.strictEqual(
        accounts.indexOf(list, { instance: "https://lemmy.world", username: "alice", token: "new" }),
        0
    )
    assert.strictEqual(
        accounts.indexOf(list, { instance: "https://lemmy.ml", username: "alice", token: "new" }),
        -1
    )
})

test("clampIndex keeps the default inside the list", () => {
    assert.strictEqual(accounts.clampIndex(-1, 3), 0)
    assert.strictEqual(accounts.clampIndex(1, 3), 1)
    assert.strictEqual(accounts.clampIndex(9, 3), 2)
    assert.strictEqual(accounts.clampIndex(9, 0), 0)
})

test("add appends new accounts and replaces matching ones", () => {
    const alice = { instance: "https://lemmy.world", username: "alice", token: "a" }
    const bob = { instance: "https://lemmy.ml", username: "bob", token: "b" }

    const first = accounts.add([], alice)
    assert.deepStrictEqual(first.accounts, [alice])
    assert.strictEqual(first.index, 0)

    const second = accounts.add(first.accounts, bob)
    assert.deepStrictEqual(second.accounts, [alice, bob])
    assert.strictEqual(second.index, 1)

    const refreshed = accounts.add(second.accounts, {
        instance: "https://lemmy.world",
        username: "alice",
        token: "new"
    })
    assert.strictEqual(refreshed.accounts.length, 2)
    assert.strictEqual(refreshed.index, 0)
    assert.strictEqual(refreshed.accounts[0].token, "new")
})

test("remove keeps the active index sensible", () => {
    const a = { instance: "https://lemmy.world", username: "alice", token: "a" }
    const b = { instance: "https://lemmy.ml", username: "bob", token: "b" }
    const c = { instance: "https://lemm.ee", username: "carol", token: "c" }
    const list = [a, b, c]

    const removedBefore = accounts.remove(list, 0, 2)
    assert.deepStrictEqual(removedBefore.accounts, [b, c])
    assert.strictEqual(removedBefore.defaultIndex, 1)

    const removedActive = accounts.remove(list, 1, 1)
    assert.deepStrictEqual(removedActive.accounts, [a, c])
    assert.strictEqual(removedActive.defaultIndex, 1)

    const removedLast = accounts.remove(list, 2, 2)
    assert.deepStrictEqual(removedLast.accounts, [a, b])
    assert.strictEqual(removedLast.defaultIndex, 1)

    const removedAfter = accounts.remove(list, 2, 1)
    assert.deepStrictEqual(removedAfter.accounts, [a, b])
    assert.strictEqual(removedAfter.defaultIndex, 1)

    const removedOnly = accounts.remove([a], 0, 0)
    assert.deepStrictEqual(removedOnly.accounts, [])
    assert.strictEqual(removedOnly.defaultIndex, 0)

    const invalid = accounts.remove(list, 9, 1)
    assert.deepStrictEqual(invalid.accounts, list)
    assert.strictEqual(invalid.defaultIndex, 1)
})

test("known instances are unique and non-empty", () => {
    assert.ok(accounts.knownInstances.length > 0)
    assert.strictEqual(new Set(accounts.knownInstances).size, accounts.knownInstances.length)
    assert.ok(accounts.knownInstances.every((host) => host.indexOf("/") === -1))
})


const replyView = {
    comment_reply: { id: 101, read: false, published: "2024-06-02T10:00:00Z" },
    comment: { id: 201, content: "Nice post", path: "0.201", post_id: 42 },
    creator: { id: 9, name: "bob" },
    post: { id: 42, name: "Hello Lemmy", body: "Post body" },
    community: { id: 12, name: "test", title: "Test" },
    counts: { score: 4 },
    my_vote: 1
}

const mentionView = {
    person_mention: { id: 102, read: true, published: "2024-06-01T10:00:00Z" },
    comment: { id: 202, content: "Hello @alice", path: "0.202", post_id: 42 },
    creator: { id: 9, name: "bob" },
    post: { id: 42, name: "Hello Lemmy", body: "Post body" },
    community: { id: 12, name: "test", title: "Test" },
    counts: { score: 2 },
    my_vote: 0
}

const privateMessageView = {
    private_message: { id: 301, content: "Hi there", read: false, published: "2024-06-03T10:00:00Z" },
    creator: { id: 10, name: "carol" },
    recipient: { id: 1, name: "alice" }
}

const communityView = {
    community: {
        id: 12,
        name: "linux",
        title: "Linux",
        actor_id: "https://lemmy.ml/c/linux",
        local: true
    },
    subscribed: "NotSubscribed",
    counts: { subscribers: 68967 }
}

test("subscriptions requests subscribed communities with the token", () => {
    FakeXHR.next = { status: 200, body: { communities: [communityView] } }
    let result

    api.subscriptions("lemmy.world", "token-123", (error, communities) => {
        result = { error, communities }
    })

    assert.strictEqual(result.error, null)
    assert.strictEqual(result.communities.length, 1)
    assert.strictEqual(result.communities[0].community.id, 12)
    assert.strictEqual(
        FakeXHR.last.url,
        "https://lemmy.world/api/v3/community/list?type_=Subscribed&sort=TopAll&limit=50"
    )
    assert.strictEqual(FakeXHR.last.method, "GET")
    assert.strictEqual(FakeXHR.last.headers["Authorization"], "Bearer token-123")
})

test("searchCommunities encodes the query and asks for communities", () => {
    FakeXHR.next = { status: 200, body: { communities: [communityView] } }
    let result

    api.searchCommunities("lemmy.world", "token-123", "linux gaming", (error, communities) => {
        result = { error, communities }
    })

    assert.strictEqual(result.error, null)
    assert.strictEqual(result.communities.length, 1)
    assert.strictEqual(
        FakeXHR.last.url,
        "https://lemmy.world/api/v3/search?q=linux%20gaming&type_=Communities&sort=TopAll&limit=20"
    )
    assert.strictEqual(FakeXHR.last.method, "GET")
    assert.strictEqual(FakeXHR.last.headers["Authorization"], "Bearer token-123")
})

test("searchCommunities rejects an empty query without a request", () => {
    FakeXHR.last = null
    let result

    api.searchCommunities("lemmy.world", "token-123", "  ", (error) => {
        result = error
    })

    assert.strictEqual(result, "Enter a search")
    assert.strictEqual(FakeXHR.last, null)
})

test("followCommunity posts the community and follow state", () => {
    FakeXHR.next = { status: 200, body: { community_view: communityView } }
    let result

    api.followCommunity("lemmy.world", "token-123", 12, true, (error, view) => {
        result = { error, view }
    })

    assert.strictEqual(result.error, null)
    assert.strictEqual(result.view.community.id, 12)
    assert.strictEqual(FakeXHR.last.url, "https://lemmy.world/api/v3/community/follow")
    assert.strictEqual(FakeXHR.last.method, "POST")
    assert.strictEqual(FakeXHR.last.headers["Authorization"], "Bearer token-123")
    assert.deepStrictEqual(JSON.parse(FakeXHR.last.body), {
        community_id: 12,
        follow: true
    })
})

test("followCommunity rejects a missing community without a request", () => {
    FakeXHR.last = null
    let result

    api.followCommunity("lemmy.world", "token-123", 0, true, (error) => {
        result = error
    })

    assert.strictEqual(result, "Missing community")
    assert.strictEqual(FakeXHR.last, null)
})

test("communityInfo requests one community with the token", () => {
    const moderators = [{ moderator: { name: "alice" } }]
    FakeXHR.next = {
        status: 200,
        body: { community_view: communityView, moderators }
    }
    let result

    api.communityInfo("lemmy.world", "token-123", 12, (error, view, mods) => {
        result = { error, view, moderators: mods }
    })

    assert.strictEqual(result.error, null)
    assert.strictEqual(result.view.community.id, 12)
    assert.deepStrictEqual(result.moderators, moderators)
    assert.strictEqual(FakeXHR.last.url, "https://lemmy.world/api/v3/community?id=12")
    assert.strictEqual(FakeXHR.last.method, "GET")
    assert.strictEqual(FakeXHR.last.headers["Authorization"], "Bearer token-123")
})

test("communityInfo rejects a missing community without a request", () => {
    FakeXHR.last = null
    let result

    api.communityInfo("lemmy.world", "token-123", 0, (error) => {
        result = error
    })

    assert.strictEqual(result, "Missing community")
    assert.strictEqual(FakeXHR.last, null)
})

test("communityPosts requests the hot posts for a community", () => {
    FakeXHR.next = { status: 200, body: { posts: [postView] } }
    let result

    api.communityPosts("lemmy.world", "token-123", 12, (error, posts) => {
        result = { error, posts }
    })

    assert.strictEqual(result.error, null)
    assert.strictEqual(result.posts.length, 1)
    assert.strictEqual(
        FakeXHR.last.url,
        "https://lemmy.world/api/v3/post/list?community_id=12&sort=Hot&limit=20"
    )
    assert.strictEqual(FakeXHR.last.method, "GET")
    assert.strictEqual(FakeXHR.last.headers["Authorization"], "Bearer token-123")
})

test("feed pages with a cursor and returns the next page", () => {
    FakeXHR.next = { status: 200, body: { posts: [postView], next_page: "P123" } }
    let result

    api.feed("lemmy.world", "token-123", (error, posts, nextPage) => {
        result = { error, posts, nextPage }
    }, "P999")

    assert.strictEqual(result.error, null)
    assert.strictEqual(result.posts.length, 1)
    assert.strictEqual(result.nextPage, "P123")
    assert.strictEqual(
        FakeXHR.last.url,
        "https://lemmy.world/api/v3/post/list?type_=Subscribed&sort=Hot&limit=20&page_cursor=P999"
    )
})

test("communityPosts pages with a cursor and returns the next page", () => {
    FakeXHR.next = { status: 200, body: { posts: [postView], next_page: "P456" } }
    let result

    api.communityPosts("lemmy.world", "token-123", 12,
                       (error, posts, nextPage) => {
        result = { error, posts, nextPage }
    }, "P123")

    assert.strictEqual(result.error, null)
    assert.strictEqual(result.posts.length, 1)
    assert.strictEqual(result.nextPage, "P456")
    assert.strictEqual(
        FakeXHR.last.url,
        "https://lemmy.world/api/v3/post/list?community_id=12&sort=Hot&limit=20&page_cursor=P123"
    )
})

test("userDetails requests one user with recent posts and comments", () => {
    const personView = {
        person: {
            id: 9,
            name: "bob",
            display_name: "Bob",
            actor_id: "https://lemmy.ml/u/bob",
            published: "2024-01-02T03:04:05Z"
        },
        counts: { post_count: 4, comment_count: 12 }
    }
    FakeXHR.next = {
        status: 200,
        body: {
            person_view: personView,
            posts: [postView],
            comments: [commentView]
        }
    }
    let result

    api.userDetails("lemmy.world", "token-123", "bob@lemmy.ml",
                    (error, view, posts, comments) => {
        result = { error, view, posts, comments }
    })

    assert.strictEqual(result.error, null)
    assert.strictEqual(result.view.person.id, 9)
    assert.strictEqual(result.posts.length, 1)
    assert.strictEqual(result.comments.length, 1)
    assert.strictEqual(
        FakeXHR.last.url,
        "https://lemmy.world/api/v3/user?username=bob%40lemmy.ml&sort=New&limit=50"
    )
    assert.strictEqual(FakeXHR.last.method, "GET")
    assert.strictEqual(FakeXHR.last.headers["Authorization"], "Bearer token-123")
})

test("userDetails rejects a missing username without a request", () => {
    FakeXHR.last = null
    let result

    api.userDetails("lemmy.world", "token-123", "  ", (error) => {
        result = error
    })

    assert.strictEqual(result, "Missing user")
    assert.strictEqual(FakeXHR.last, null)
})

test("userDetails rejects an unexpected response", () => {
    FakeXHR.next = { status: 200, body: { nope: true } }
    let result

    api.userDetails("lemmy.world", "token-123", "bob", (error) => {
        result = error
    })

    assert.strictEqual(result, "Unexpected response from lemmy.world")
})

test("createComment posts a top-level comment", () => {
    FakeXHR.next = { status: 200, body: { comment_view: commentView } }
    let result

    api.createComment("lemmy.world", "token-123", 42, 0, "  Hello  ",
                      (error, view) => {
        result = { error, view }
    })

    assert.strictEqual(result.error, null)
    assert.strictEqual(result.view.comment.id, 7)
    assert.strictEqual(FakeXHR.last.url, "https://lemmy.world/api/v3/comment")
    assert.strictEqual(FakeXHR.last.method, "POST")
    assert.strictEqual(FakeXHR.last.headers["Authorization"], "Bearer token-123")
    assert.deepStrictEqual(JSON.parse(FakeXHR.last.body), {
        post_id: 42,
        content: "Hello"
    })
})

test("createComment posts a reply with its parent", () => {
    FakeXHR.next = { status: 200, body: { comment_view: commentView } }
    let result

    api.createComment("lemmy.world", "token-123", 42, 7, "Reply",
                      (error, view) => {
        result = { error, view }
    })

    assert.strictEqual(result.error, null)
    assert.deepStrictEqual(JSON.parse(FakeXHR.last.body), {
        post_id: 42,
        content: "Reply",
        parent_id: 7
    })
})

test("createComment rejects empty content without a request", () => {
    FakeXHR.last = null
    let result

    api.createComment("lemmy.world", "token-123", 42, 0, "   ", (error) => {
        result = error
    })

    assert.strictEqual(result, "Enter a comment")
    assert.strictEqual(FakeXHR.last, null)
})

test("createPost posts a text post", () => {
    FakeXHR.next = { status: 200, body: { post_view: postView } }
    let result

    api.createPost("lemmy.world", "token-123", 5, "  Hello  ", "", "Body",
                   (error, view) => {
        result = { error, view }
    })

    assert.strictEqual(result.error, null)
    assert.strictEqual(result.view.post.id, postView.post.id)
    assert.strictEqual(FakeXHR.last.url, "https://lemmy.world/api/v3/post")
    assert.strictEqual(FakeXHR.last.method, "POST")
    assert.strictEqual(FakeXHR.last.headers["Authorization"], "Bearer token-123")
    assert.deepStrictEqual(JSON.parse(FakeXHR.last.body), {
        community_id: 5,
        name: "Hello",
        body: "Body"
    })
})

test("createPost posts a link post", () => {
    FakeXHR.next = { status: 200, body: { post_view: postView } }
    let result

    api.createPost("lemmy.world", "token-123", 5, "Hello",
                   "https://example.com", "", (error, view) => {
        result = { error, view }
    })

    assert.strictEqual(result.error, null)
    assert.deepStrictEqual(JSON.parse(FakeXHR.last.body), {
        community_id: 5,
        name: "Hello",
        url: "https://example.com"
    })
})

test("createPost rejects invalid input without a request", () => {
    FakeXHR.last = null
    let result

    api.createPost("lemmy.world", "token-123", 0, "Hello", "", "Body",
                   (error) => { result = error })
    assert.strictEqual(result, "Choose a community")

    result = null
    api.createPost("lemmy.world", "token-123", 5, " ", "", "Body",
                   (error) => { result = error })
    assert.strictEqual(result, "Enter a title")

    result = null
    api.createPost("lemmy.world", "token-123", 5, "Hello", "ftp://x", "",
                   (error) => { result = error })
    assert.strictEqual(result, "Enter a valid link")
    assert.strictEqual(FakeXHR.last, null)
})
