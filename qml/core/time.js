// Formats Lemmy ISO timestamps as short relative times for list rows.

function parse(value) {
    if (typeof value !== "string") return NaN
    var match = /^(\d{4})-(\d{2})-(\d{2})[T ](\d{2}):(\d{2}):(\d{2})(?:\.(\d+))?(Z|[+-]\d{2}:?\d{2})?$/i
        .exec(value.trim())
    if (!match) return NaN
    var millis = match[7] ? Number((match[7] + "000").slice(0, 3)) : 0
    var time = Date.UTC(Number(match[1]), Number(match[2]) - 1,
                        Number(match[3]), Number(match[4]),
                        Number(match[5]), Number(match[6]), millis)
    if (match[8] && match[8].toUpperCase() !== "Z") {
        var sign = match[8].charAt(0) === "-" ? -1 : 1
        var digits = match[8].slice(1).replace(":", "")
        var offset = (Number(digits.slice(0, 2)) * 60 +
                      Number(digits.slice(2, 4))) * 60000
        time -= sign * offset
    }
    return time
}

function plural(count, unit) {
    return count + " " + unit + (count === 1 ? "" : "s") + " ago"
}

function relative(value, now) {
    var published = parse(value)
    if (!isFinite(published)) return ""
    var current = now === undefined ? Date.now()
        : (now instanceof Date ? now.getTime() : Number(now))
    if (!isFinite(current)) return ""

    var seconds = Math.floor((current - published) / 1000)
    if (seconds < 60) return "just now"
    var minutes = Math.floor(seconds / 60)
    if (minutes < 60) return plural(minutes, "minute")
    var hours = Math.floor(minutes / 60)
    if (hours < 24) return plural(hours, "hour")
    var days = Math.floor(hours / 24)
    if (days < 30) return plural(days, "day")
    var months = Math.floor(days / 30)
    if (months < 12) return plural(months, "month")
    return plural(Math.floor(days / 365), "year")
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        parse: parse,
        relative: relative
    }
}
