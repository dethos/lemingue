const test = require("node:test")
const assert = require("node:assert")

const markdown = require("../qml/core/markdown.js")

test("resolve keeps http(s) and resolves relative image URLs", () => {
    assert.equal(markdown.resolve("https://a.test/x.png", "https://lemmy.ml"),
                 "https://a.test/x.png")
    assert.equal(markdown.resolve("//cdn.test/x.png", "https://lemmy.ml"),
                 "https://cdn.test/x.png")
    assert.equal(markdown.resolve("/pictrs/x.png", "https://lemmy.ml/"),
                 "https://lemmy.ml/pictrs/x.png")
    assert.equal(markdown.resolve("img/x.png", "https://lemmy.ml"),
                 "https://lemmy.ml/img/x.png")
})

test("resolve refuses non-http image schemes", () => {
    assert.equal(markdown.resolve("file:///etc/passwd", "https://lemmy.ml"), "")
    assert.equal(markdown.resolve("data:image/png;base64,AAAA", "https://lemmy.ml"), "")
    assert.equal(markdown.resolve("img/x.png", ""), "")
})

test("imageUrls finds external images once, outside code fences", () => {
    const body = [
        "![cat](https://cdn.test/cat.png)",
        "![cat again](https://cdn.test/cat.png \"title\")",
        "![relative](/pictrs/dog.jpg)",
        "![local](file:///etc/passwd)",
        "```",
        "![hidden](https://cdn.test/hidden.png)",
        "```"
    ].join("\n")

    assert.deepEqual(markdown.imageUrls(body, "https://lemmy.ml"), [
        "https://cdn.test/cat.png",
        "https://lemmy.ml/pictrs/dog.jpg"
    ])
})

test("fit caps wide images and keeps their aspect ratio", () => {
    const body = "before ![cat](https://cdn.test/cat.png) after"
    const sizes = {
        "https://cdn.test/cat.png": { width: 1000, height: 200 }
    }

    assert.equal(
        markdown.fit(body, sizes, 300, "https://lemmy.ml"),
        'before <img src="https://cdn.test/cat.png" alt="cat" width="300" height="60" /> after'
    )
})

test("fit leaves small and unmeasured images alone", () => {
    const body = "![cat](https://cdn.test/cat.png)"

    assert.equal(markdown.fit(body, {}, 300, "https://lemmy.ml"), body)
    assert.equal(
        markdown.fit(body, { "https://cdn.test/cat.png": { width: 200, height: 100 } },
                     300, "https://lemmy.ml"),
        body
    )
})

test("fit resolves relative images and drops image schemes that are not http", () => {
    const sizes = {
        "https://lemmy.ml/pictrs/cat.png": { width: 800, height: 400 }
    }

    assert.equal(
        markdown.fit("![cat](/pictrs/cat.png)", sizes, 200, "https://lemmy.ml"),
        '<img src="https://lemmy.ml/pictrs/cat.png" alt="cat" width="200" height="100" />'
    )
    assert.equal(
        markdown.fit("![secret](file:///etc/passwd)", {}, 200, "https://lemmy.ml"),
        "secret"
    )
})

test("fit leaves fenced code untouched", () => {
    const body = "```\n![cat](https://cdn.test/cat.png)\n```"
    const sizes = {
        "https://cdn.test/cat.png": { width: 1000, height: 200 }
    }

    assert.equal(markdown.fit(body, sizes, 300, "https://lemmy.ml"), body)
})

test("fit escapes image URLs and alt text", () => {
    const body = '![a "cat"](https://cdn.test/cat.png?a=1&b=2)'
    const sizes = {
        "https://cdn.test/cat.png?a=1&b=2": { width: 800, height: 400 }
    }

    assert.equal(
        markdown.fit(body, sizes, 200, "https://lemmy.ml"),
        '<img src="https://cdn.test/cat.png?a=1&amp;b=2" alt="a &quot;cat&quot;" width="200" height="100" />'
    )
})

test("preview makes a compact plain-text feed snippet", () => {
    const body = [
        "# Heading",
        "",
        "**bold** and [a link](https://example.test) and ![alt](https://cdn.test/x.png)",
        "",
        "> quoted",
        "",
        "- one",
        "- two",
        "",
        "`code`"
    ].join("\n")

    assert.equal(markdown.preview(body), "Heading bold and a link and alt quoted one two code")
})

test("preview keeps fenced code content and drops HTML tags", () => {
    assert.equal(markdown.preview("```js\nconst x = 1\n```\n\n<b>done</b>"),
                 "const x = 1 done")
})
