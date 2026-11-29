import QtQuick 2.7
import Lomiri.Components 1.3
import "../core/markdown.js" as Markdown
import "../core/posts.js" as Posts

// Native Markdown text. Qt does the parsing and rendering; a hidden Image
// measures each picture so wide ones can be scaled to the available width.
Label {
    id: root

    property string markdown: ""
    property var imageSizes: ({})

    readonly property string origin: String(root.baseUrl)
    readonly property var imageUrls: Markdown.imageUrls(root.markdown, root.origin)
    readonly property var fitted: Markdown.fit(root.markdown, root.imageSizes,
                                              Math.floor(root.width), root.origin)

    text: root.fitted
    textFormat: Text.MarkdownText
    wrapMode: Text.WrapAtWordBoundaryOrAnywhere

    onLinkActivated: {
        var url = Posts.externalUrl(Markdown.resolve(link, root.origin))
        if (url) Qt.openUrlExternally(url)
    }

    function noteSize(url, width, height) {
        if (root.imageSizes[url] !== undefined || !(width > 0) || !(height > 0)) return
        var next = {}
        for (var key in root.imageSizes) next[key] = root.imageSizes[key]
        next[url] = { width: width, height: height }
        root.imageSizes = next
    }

    Repeater {
        model: root.imageUrls
        delegate: Image {
            visible: false
            asynchronous: true
            source: root.imageSizes[modelData] === undefined ? modelData : ""
            onStatusChanged: {
                if (status === Image.Ready)
                    root.noteSize(modelData, implicitWidth, implicitHeight)
            }
        }
    }
}
