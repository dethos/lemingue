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
        const response = FakeXHR.next
        this.status = response.status
        this.responseText = response.body === undefined ? "" : JSON.stringify(response.body)
        this.readyState = FakeXHR.DONE
        FakeXHR.last = this
        this.onreadystatechange()
    }
}

FakeXHR.DONE = 4
FakeXHR.next = { status: 200, body: {} }

test.beforeEach(() => {
    global.XMLHttpRequest = FakeXHR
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

    assert.strictEqual(result, "Can't reach lemmy.world")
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

test("known instances are unique and non-empty", () => {
    assert.ok(accounts.knownInstances.length > 0)
    assert.strictEqual(new Set(accounts.knownInstances).size, accounts.knownInstances.length)
    assert.ok(accounts.knownInstances.every((host) => host.indexOf("/") === -1))
})
