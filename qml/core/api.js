// Lemmy HTTP client. Plain JS so it can be tested with Node; no QML types here.

function normalizeInstance(value) {
    var s = String(value === undefined || value === null ? "" : value).trim()
    s = s.replace(/\/+$/, "")
    if (!s) return ""
    if (!/^[a-z][a-z0-9+.-]*:\/\//i.test(s)) s = "https://" + s
    return s
}

function host(instance) {
    return normalizeInstance(instance).replace(/^[a-z][a-z0-9+.-]*:\/\//i, "")
}

function isLoopback(hostname) {
    var h = hostname.toLowerCase()
    return h === "localhost" || h === "127.0.0.1" || h === "[::1]"
}

// Returns an error message, or "" when the instance is safe to talk to.
// Session tokens are sent to this host, so reject anything ambiguous
// (embedded credentials, spaces, non-http schemes) and plain HTTP off-device.
function instanceProblem(value) {
    var s = normalizeInstance(value)
    if (!s) return "Enter an instance address"
    if (/[\s\x00-\x1f]/.test(s)) return "Enter a valid instance address"

    var match = /^([a-z][a-z0-9+.-]*):\/\/([^\/?#]+)(\/[^?#]*)?$/i.exec(s)
    if (!match) return "Enter a valid instance address"

    var scheme = match[1].toLowerCase()
    if (scheme !== "https" && scheme !== "http") {
        return "Only http and https instances are supported"
    }

    var authority = match[2]
    if (authority.indexOf("@") >= 0) return "Instance addresses cannot contain a username"

    var hostname = authority
    var colon = authority.lastIndexOf(":")
    if (colon >= 0 && authority.charAt(authority.length - 1) !== "]") {
        var port = authority.substring(colon + 1)
        if (!/^\d{1,5}$/.test(port) || Number(port) < 1 || Number(port) > 65535) {
            return "Enter a valid port"
        }
        hostname = authority.substring(0, colon)
    }

    if (!/^\[[0-9a-f:.]+\]$/i.test(hostname) &&
        !/^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$/i.test(hostname)) {
        return "Enter a valid instance address"
    }
    if (hostname.indexOf("..") >= 0) return "Enter a valid instance address"

    if (scheme === "http" && !isLoopback(hostname)) {
        return "Use https:// for remote instances"
    }
    return ""
}

function buildUrl(instance, path, params) {
    var base = normalizeInstance(instance)
    if (!base) return ""
    var url = base + "/api/v3/" + path
    var parts = []
    params = params || {}
    for (var key in params) {
        var value = params[key]
        if (value === undefined || value === null || value === "") continue
        parts.push(encodeURIComponent(key) + "=" + encodeURIComponent(value))
    }
    return parts.length > 0 ? url + "?" + parts.join("&") : url
}

var errorMessages = {
    incorrect_login: "Incorrect username or password",
    missing_totp_token: "This account requires a two-factor code",
    password_incorrect: "Incorrect password",
    not_logged_in: "Please log in again"
}

var NETWORK_PREFIX = "\u0000network:"

function networkError(message) {
    return NETWORK_PREFIX + message
}

function isNetworkError(error) {
    return String(error || "").indexOf(NETWORK_PREFIX) === 0
}

function errorText(error) {
    var text = String(error === undefined || error === null ? "" : error)
    return isNetworkError(text) ? text.slice(NETWORK_PREFIX.length) : text
}

function requestError(xhr) {
    try {
        var data = JSON.parse(xhr.responseText)
        if (data && data.error) return errorMessages[data.error] || data.error
    } catch (e) {
        // Not a JSON error body; fall through to the status code.
    }
    return "Request failed (" + xhr.status + ")"
}

function request(instance, method, path, body, token, callback) {
    var problem = instanceProblem(instance)
    if (problem) {
        callback(problem)
        return
    }

    var url = buildUrl(instance, path)
    if (!url) {
        callback("Enter an instance address")
        return
    }

    var finished = false
    function finish(error, data) {
        if (finished) return
        finished = true
        callback(error, data)
    }

    var xhr = new XMLHttpRequest()
    xhr.timeout = 20000
    xhr.onreadystatechange = function() {
        if (xhr.readyState !== XMLHttpRequest.DONE) return
        if (xhr.status >= 200 && xhr.status < 300) {
            var data
            try {
                data = JSON.parse(xhr.responseText)
            } catch (e) {
                finish("Unexpected response from " + host(instance))
                return
            }
            finish(null, data)
        } else if (xhr.status === 0) {
            finish(networkError("Can't reach " + host(instance) +
                   ". Check your Wi-Fi or mobile data connection. If other apps are online, the instance may be down."))
        } else if (xhr.status === 502 || xhr.status === 503 || xhr.status === 504) {
            finish(networkError(host(instance) + " is temporarily unavailable. Try again later."))
        } else if (xhr.status >= 500) {
            finish(networkError(host(instance) + " is having server problems. Try again later."))
        } else {
            finish(requestError(xhr))
        }
    }
    xhr.ontimeout = function() {
        finish(networkError("No response from " + host(instance) +
               ". Check your connection or try again later."))
    }
    xhr.open(method, url)
    xhr.setRequestHeader("Accept", "application/json")
    if (token) xhr.setRequestHeader("Authorization", "Bearer " + token)
    if (body) xhr.setRequestHeader("Content-Type", "application/json")
    xhr.send(body ? JSON.stringify(body) : null)
}

function feed(instance, token, callback, cursor) {
    var path = "post/list?type_=Subscribed&sort=Hot&limit=20"
    if (cursor) path += "&page_cursor=" + encodeURIComponent(cursor)
    request(instance, "GET", path, null, token, function(error, data) {
        if (error) {
            callback(error)
            return
        }
        if (!data || !Array.isArray(data.posts)) {
            callback("Unexpected response from " + host(instance))
            return
        }
        callback(null, data.posts,
                 typeof data.next_page === "string" ? data.next_page : "")
    })
}

function vote(instance, token, postId, score, callback) {
    if (score !== 1 && score !== -1 && score !== 0) {
        callback("Invalid vote")
        return
    }
    request(instance, "POST", "post/like", { post_id: postId, score: score },
            token, function(error, data) {
        if (error) {
            callback(error)
            return
        }
        if (!data || !data.post_view) {
            callback("Unexpected response from " + host(instance))
            return
        }
        callback(null, data.post_view)
    })
}

function comments(instance, token, postId, callback) {
    if (!postId) {
        callback("Missing post")
        return
    }
    // type_=All is required: when omitted, Lemmy defaults to Local and some
    // instances return no comments for federated communities.
    // shortcut: one Top-sorted page of comments; add sort options and paging later.
    var path = "comment/list?post_id=" + encodeURIComponent(postId) +
               "&type_=All&sort=Top&limit=100&max_depth=8"
    request(instance, "GET", path, null, token, function(error, data) {
        if (error) {
            callback(error)
            return
        }
        if (!data || !Array.isArray(data.comments)) {
            callback("Unexpected response from " + host(instance))
            return
        }
        callback(null, data.comments)
    })
}

function createPost(instance, token, communityId, title, url, body, callback) {
    if (!communityId) {
        callback("Choose a community")
        return
    }
    var name = String(title === undefined || title === null ? "" : title).trim()
    if (!name) {
        callback("Enter a title")
        return
    }
    var link = String(url === undefined || url === null ? "" : url).trim()
    var text = String(body === undefined || body === null ? "" : body).trim()
    if (!link && !text) {
        callback("Add a link or some text")
        return
    }
    if (link && !/^https?:\/\/[^\s]+$/i.test(link)) {
        callback("Enter a valid link")
        return
    }

    var payload = { community_id: communityId, name: name }
    if (link) payload.url = link
    if (text) payload.body = text
    request(instance, "POST", "post", payload, token, function(error, data) {
        if (error) {
            callback(error)
            return
        }
        if (!data || !data.post_view) {
            callback("Unexpected response from " + host(instance))
            return
        }
        callback(null, data.post_view)
    })
}

function createComment(instance, token, postId, parentId, content, callback) {
    if (!postId) {
        callback("Missing post")
        return
    }
    var text = String(content === undefined || content === null ? "" : content).trim()
    if (!text) {
        callback("Enter a comment")
        return
    }
    var body = { post_id: postId, content: text }
    if (parentId) body.parent_id = parentId
    request(instance, "POST", "comment", body, token, function(error, data) {
        if (error) {
            callback(error)
            return
        }
        if (!data || !data.comment_view) {
            callback("Unexpected response from " + host(instance))
            return
        }
        callback(null, data.comment_view)
    })
}

function voteComment(instance, token, commentId, score, callback) {
    if (score !== 1 && score !== -1 && score !== 0) {
        callback("Invalid vote")
        return
    }
    request(instance, "POST", "comment/like", { comment_id: commentId, score: score },
            token, function(error, data) {
        if (error) {
            callback(error)
            return
        }
        if (!data || !data.comment_view) {
            callback("Unexpected response from " + host(instance))
            return
        }
        callback(null, data.comment_view)
    })
}

function subscriptions(instance, token, callback) {
    // shortcut: one page of subscriptions; add paging when a list this long
    // becomes a problem.
    request(instance, "GET", "community/list?type_=Subscribed&sort=TopAll&limit=50",
            null, token, function(error, data) {
        if (error) {
            callback(error)
            return
        }
        if (!data || !Array.isArray(data.communities)) {
            callback("Unexpected response from " + host(instance))
            return
        }
        callback(null, data.communities)
    })
}

function searchCommunities(instance, token, query, callback) {
    var q = String(query === undefined || query === null ? "" : query).trim()
    if (!q) {
        callback("Enter a search")
        return
    }
    var path = "search?q=" + encodeURIComponent(q) +
               "&type_=Communities&sort=TopAll&limit=20"
    request(instance, "GET", path, null, token, function(error, data) {
        if (error) {
            callback(error)
            return
        }
        if (!data || !Array.isArray(data.communities)) {
            callback("Unexpected response from " + host(instance))
            return
        }
        callback(null, data.communities)
    })
}

function followCommunity(instance, token, communityId, follow, callback) {
    if (!communityId) {
        callback("Missing community")
        return
    }
    if (follow !== true && follow !== false) {
        callback("Invalid subscription")
        return
    }
    request(instance, "POST", "community/follow", {
        community_id: communityId,
        follow: follow
    }, token, function(error, data) {
        if (error) {
            callback(error)
            return
        }
        if (!data || !data.community_view) {
            callback("Unexpected response from " + host(instance))
            return
        }
        callback(null, data.community_view)
    })
}

function communityInfo(instance, token, communityId, callback) {
    if (!communityId) {
        callback("Missing community")
        return
    }
    request(instance, "GET", "community?id=" + encodeURIComponent(communityId),
            null, token, function(error, data) {
        if (error) {
            callback(error)
            return
        }
        if (!data || !data.community_view) {
            callback("Unexpected response from " + host(instance))
            return
        }
        callback(null, data.community_view,
                 Array.isArray(data.moderators) ? data.moderators : [])
    })
}

function communityPosts(instance, token, communityId, callback, cursor) {
    if (!communityId) {
        callback("Missing community")
        return
    }
    var path = "post/list?community_id=" + encodeURIComponent(communityId) +
               "&sort=Hot&limit=20"
    if (cursor) path += "&page_cursor=" + encodeURIComponent(cursor)
    request(instance, "GET", path, null, token, function(error, data) {
        if (error) {
            callback(error)
            return
        }
        if (!data || !Array.isArray(data.posts)) {
            callback("Unexpected response from " + host(instance))
            return
        }
        callback(null, data.posts,
                 typeof data.next_page === "string" ? data.next_page : "")
    })
}

function notifications(instance, token, callback) {
    // The inbox is three separate Lemmy endpoints; fetch them together so the
    // page can show one newest-first list.
    // shortcut: newest 50 of each kind; add paging if that becomes limiting.
    var pending = 3
    var failed = false
    var result = { replies: [], mentions: [], privateMessages: [] }

    function done(key, field, error, data) {
        if (failed) return
        if (error) {
            failed = true
            callback(error)
            return
        }
        if (!data || !Array.isArray(data[field])) {
            failed = true
            callback("Unexpected response from " + host(instance))
            return
        }
        result[key] = data[field]
        pending--
        if (pending === 0) callback(null, result)
    }

    request(instance, "GET",
            "user/replies?sort=New&limit=50&unread_only=false",
            null, token, function(error, data) {
        done("replies", "replies", error, data)
    })
    request(instance, "GET",
            "user/mention?sort=New&limit=50&unread_only=false",
            null, token, function(error, data) {
        done("mentions", "mentions", error, data)
    })
    request(instance, "GET",
            "private_message/list?limit=50&unread_only=false",
            null, token, function(error, data) {
        done("privateMessages", "private_messages", error, data)
    })
}

var readEndpoints = {
    reply: {
        path: "comment/mark_as_read",
        idKey: "comment_reply_id",
        viewKey: "comment_reply_view"
    },
    mention: {
        path: "user/mention/mark_as_read",
        idKey: "person_mention_id",
        viewKey: "person_mention_view"
    },
    message: {
        path: "private_message/mark_as_read",
        idKey: "private_message_id",
        viewKey: "private_message_view"
    }
}

function unreadCount(instance, token, callback) {
    request(instance, "GET", "user/unread_count", null, token, function(error, data) {
        if (error) {
            callback(error)
            return
        }
        if (!data || typeof data !== "object") {
            callback("Unexpected response from " + host(instance))
            return
        }
        var count = Number(data.replies) + Number(data.mentions) +
                    Number(data.private_messages)
        callback(null, isFinite(count) && count > 0 ? count : 0)
    })
}

function markNotificationRead(instance, token, kind, id, read, callback) {
    var endpoint = readEndpoints[kind]
    if (!endpoint) {
        callback("Unknown notification")
        return
    }
    if (!id) {
        callback("Missing notification")
        return
    }
    if (read !== true && read !== false) {
        callback("Invalid read state")
        return
    }
    var body = {}
    body[endpoint.idKey] = id
    body.read = read
    request(instance, "POST", endpoint.path, body, token, function(error, data) {
        if (error) {
            callback(error)
            return
        }
        if (!data || !data[endpoint.viewKey]) {
            callback("Unexpected response from " + host(instance))
            return
        }
        callback(null, data[endpoint.viewKey])
    })
}

function createPrivateMessage(instance, token, recipientId, content, callback) {
    if (!recipientId) {
        callback("Missing recipient")
        return
    }
    var text = String(content === undefined || content === null ? "" : content).trim()
    if (!text) {
        callback("Enter a message")
        return
    }
    request(instance, "POST", "private_message", {
        recipient_id: recipientId,
        content: text
    }, token, function(error, data) {
        if (error) {
            callback(error)
            return
        }
        if (!data || !data.private_message_view) {
            callback("Unexpected response from " + host(instance))
            return
        }
        callback(null, data.private_message_view)
    })
}

function userDetails(instance, token, username, callback) {
    var name = String(username === undefined || username === null ? "" : username).trim()
    if (!name) {
        callback("Missing user")
        return
    }
    // shortcut: newest 50 posts and comments; add paging if that becomes limiting.
    var path = "user?username=" + encodeURIComponent(name) +
               "&sort=New&limit=50"
    request(instance, "GET", path, null, token, function(error, data) {
        if (error) {
            callback(error)
            return
        }
        if (!data || !data.person_view) {
            callback("Unexpected response from " + host(instance))
            return
        }
        callback(null, data.person_view,
                 Array.isArray(data.posts) ? data.posts : [],
                 Array.isArray(data.comments) ? data.comments : [])
    })
}

function login(instance, username, password, callback) {
    request(instance, "POST", "user/login", {
        username_or_email: username,
        password: password
    }, null, function(error, data) {
        if (error) {
            callback(error)
            return
        }
        if (!data || !data.jwt) {
            callback("Login failed: unexpected response")
            return
        }
        callback(null, data.jwt)
    })
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        normalizeInstance: normalizeInstance,
        host: host,
        instanceProblem: instanceProblem,
        buildUrl: buildUrl,
        isNetworkError: isNetworkError,
        errorText: errorText,
        request: request,
        feed: feed,
        vote: vote,
        comments: comments,
        createPost: createPost,
        createComment: createComment,
        voteComment: voteComment,
        notifications: notifications,
        unreadCount: unreadCount,
        markNotificationRead: markNotificationRead,
        createPrivateMessage: createPrivateMessage,
        subscriptions: subscriptions,
        searchCommunities: searchCommunities,
        followCommunity: followCommunity,
        communityInfo: communityInfo,
        communityPosts: communityPosts,
        userDetails: userDetails,
        login: login
    }
}
