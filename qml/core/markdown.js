// Markdown helpers for post and comment bodies. Qt renders the Markdown
// itself (Text.MarkdownText); these helpers only keep images inside the
// available width and provide a plain-text feed preview.

// shortcut: reference-style images and raw HTML images are not resized.
var PICTURE = /!\[([^\]]*)\]\(([^)\s]*)[^)]*\)/g

function isHttp(url) {
    return /^https?:\/\//i.test(String(url || ""))
}

// Resolves a Markdown URL against the instance. Returns "" for schemes that
// must not be loaded as images (file:, qrc:, data:, ...).
function resolve(url, base) {
    url = String(url || "").trim()
    if (isHttp(url)) return url
    if (url.indexOf("//") === 0) return "https:" + url
    if (/^[a-z][a-z0-9+.-]*:/i.test(url)) return ""
    if (!base) return ""
    base = String(base).replace(/\/+$/, "")
    return url.charAt(0) === "/" ? base + url : base + "/" + url
}

// Applies fn to each line outside fenced code blocks.
function mapOutsideFences(source, fn) {
    var lines = String(source || "").split("\n")
    var out = []
    var fence = ""
    for (var i = 0; i < lines.length; i++) {
        var line = lines[i]
        var match = /^\s*(```+|~~~+)/.exec(line)
        if (match) {
            if (!fence) fence = match[1].charAt(0)
            else if (match[1].charAt(0) === fence) fence = ""
            out.push(line)
        } else {
            out.push(fence ? line : fn(line))
        }
    }
    return out.join("\n")
}

function attr(value) {
    return String(value || "")
        .replace(/&/g, "&amp;")
        .replace(/"/g, "&quot;")
        .replace(/</g, "&lt;")
        .replace(/>/g, "&gt;")
}

// Unique HTTP(S) image URLs in the body, resolved against the instance.
function imageUrls(source, base) {
    var found = []
    mapOutsideFences(source, function(line) {
        line.replace(PICTURE, function(whole, alt, url) {
            var absolute = resolve(url, base)
            if (isHttp(absolute) && found.indexOf(absolute) < 0) found.push(absolute)
            return whole
        })
        return line
    })
    return found
}

// Replaces images wider than limit with an HTML img that keeps the aspect
// ratio. Smaller images stay Markdown so they are not upscaled.
function fit(source, sizes, limit, base) {
    sizes = sizes || {}
    return mapOutsideFences(source, function(line) {
        return line.replace(PICTURE, function(whole, alt, url) {
            var absolute = resolve(url, base)
            if (!isHttp(absolute)) return alt

            var size = sizes[absolute]
            if (!size || !(size.width > 0) || !(size.height > 0) ||
                    !(limit > 0) || size.width <= limit) return whole

            var height = Math.max(1, Math.round(size.height * limit / size.width))
            return '<img src="' + attr(absolute) + '" alt="' + attr(alt) +
                   '" width="' + limit + '" height="' + height + '" />'
        })
    })
}

// Strips Markdown down to one plain string for the compact feed preview.
function preview(source) {
    var text = String(source || "")
    text = text.replace(/```[^\n]*\n([\s\S]*?)```/g, "$1")
    text = text.replace(/~~~[^\n]*\n([\s\S]*?)~~~/g, "$1")
    text = text.replace(/!\[([^\]]*)\]\([^)]*\)/g, "$1")
    text = text.replace(/\[([^\]]*)\]\([^)]*\)/g, "$1")
    text = text.replace(/<\/?[a-z][^>]*>/gi, " ")
    text = text.replace(/^[ \t]*#{1,6}[ \t]+/gm, "")
    text = text.replace(/^[ \t]*>[ \t]?/gm, "")
    text = text.replace(/^[ \t]*(?:[-*+]|\d+\.)[ \t]+/gm, "")
    text = text.replace(/[*_~`]/g, "")
    return text.replace(/\s+/g, " ").trim()
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        resolve: resolve,
        imageUrls: imageUrls,
        fit: fit,
        preview: preview
    }
}
