const test = require("node:test")
const assert = require("node:assert")

const time = require("../qml/core/time.js")

const now = Date.parse("2024-06-02T12:00:00Z")

test("relative formats the common ranges", () => {
    assert.strictEqual(time.relative("2024-06-02T11:59:30Z", now), "just now")
    assert.strictEqual(time.relative("2024-06-02T11:59:00Z", now), "1 minute ago")
    assert.strictEqual(time.relative("2024-06-02T10:00:00Z", now), "2 hours ago")
    assert.strictEqual(time.relative("2024-06-01T12:00:00Z", now), "1 day ago")
    assert.strictEqual(time.relative("2024-04-01T12:00:00Z", now), "2 months ago")
    assert.strictEqual(time.relative("2022-06-02T12:00:00Z", now), "2 years ago")
})

test("relative reads Lemmy fractional timestamps and offsets", () => {
    assert.strictEqual(time.relative("2024-06-02T09:59:59.123456Z", now), "2 hours ago")
    assert.strictEqual(time.relative("2024-06-02T14:00:00+02:00", now), "just now")
    assert.strictEqual(time.relative("2024-06-02T09:00:00-01:00", now), "2 hours ago")
})

test("relative ignores missing or invalid timestamps", () => {
    assert.strictEqual(time.relative("", now), "")
    assert.strictEqual(time.relative(null, now), "")
    assert.strictEqual(time.relative("not a date", now), "")
})
