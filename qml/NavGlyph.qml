import QtQuick

Canvas {
    id: glyph
    property string kind: "home"
    property bool active: false
    property color activeColor: "#4E8068"
    width: 24
    height: 24
    onKindChanged: requestPaint()
    onActiveChanged: requestPaint()
    onActiveColorChanged: requestPaint()
    onPaint: {
        var p = getContext("2d")
        p.clearRect(0, 0, width, height)
        p.save()
        p.scale(width / 24, height / 24)
        p.strokeStyle = active ? activeColor : "#607069"
        p.lineWidth = 1.8
        p.lineCap = "round"
        p.lineJoin = "round"
        function path(points) {
            p.beginPath()
            p.moveTo(points[0], points[1])
            for (var i = 2; i < points.length; i += 2) p.lineTo(points[i], points[i + 1])
            p.stroke()
        }
        if (kind === "back") {
            path([13, 5, 6, 12, 13, 19])
            path([6, 12, 21, 12])
        } else if (kind === "home") {
            path([3.5, 10.5, 12, 4, 20.5, 10.5])
            path([5.5, 10, 5.5, 20, 18.5, 20, 18.5, 10])
            path([10, 20, 10, 14.5, 14, 14.5, 14, 20])
        } else if (kind === "listen") {
            p.beginPath(); p.arc(12, 13, 8, Math.PI, Math.PI * 2); p.stroke()
            path([4, 13, 4, 18.5, 6, 20, 8, 20, 8, 14.5, 4, 14.5])
            path([20, 13, 20, 18.5, 18, 20, 16, 20, 16, 14.5, 20, 14.5])
        } else if (kind === "toefl") {
            p.beginPath(); p.arc(12, 11.5, 8, Math.PI, Math.PI * 2); p.stroke()
            path([4, 11.5, 4, 18, 7, 18, 7, 12.5, 4, 12.5])
            path([20, 11.5, 20, 18, 17, 18, 17, 12.5, 20, 12.5])
            path([10, 11, 14, 13.5, 10, 16, 10, 11])
        } else if (kind === "reading") {
            path([4, 5, 10, 5, 12, 7, 14, 5, 20, 5, 20, 19, 14, 19, 12, 21, 10, 19, 4, 19, 4, 5])
            path([8, 10, 16, 10])
            path([8, 14, 16, 14])
        } else if (kind === "writing") {
            path([5, 18.5, 5.8, 14.8, 16.7, 4, 20, 7.3, 9.1, 18.2, 5, 18.5])
            path([14.8, 6, 18, 9.2])
            path([4.5, 21, 19.5, 21])
        } else if (kind === "library") {
            p.strokeRect(4.5, 4.5, 15, 4)
            p.strokeRect(4.5, 10, 15, 4)
            p.strokeRect(4.5, 15.5, 15, 4)
        } else if (kind === "notes") {
            path([6, 3.5, 15, 3.5, 19, 7.5, 19, 20.5, 6, 20.5, 6, 3.5])
            path([15, 3.5, 15, 7.5, 19, 7.5])
            path([9, 11.5, 16, 11.5])
            path([9, 15.5, 16, 15.5])
        } else if (kind === "chat") {
            path([13, 5, 6, 5, 3.5, 7.5, 3.5, 15, 6, 17.5, 6, 21, 10, 17.5, 16, 17.5, 18.5, 15, 18.5, 12])
            path([7.5, 10, 11, 10])
            path([7.5, 13, 13.5, 13])
            path([18, 2, 19.1, 5.2, 22.5, 6.5, 19.1, 7.8, 18, 11, 16.9, 7.8, 13.5, 6.5, 16.9, 5.2, 18, 2])
        } else if (kind === "chat-back") {
            path([15, 5, 8, 12, 15, 19])
        } else if (kind === "chat-collapse") {
            path([5.5, 4.5, 18.5, 4.5, 20, 6, 20, 18, 18.5, 19.5, 5.5, 19.5, 4, 18, 4, 6, 5.5, 4.5])
            path([14, 5, 14, 19])
            path([16.8, 8, 16.8, 16])
        } else if (kind === "chat-new") {
            path([5, 3.5, 19, 3.5, 20.5, 5, 20.5, 19, 19, 20.5, 5, 20.5, 3.5, 19, 3.5, 5, 5, 3.5])
            path([8, 12, 16, 12])
            path([12, 8, 12, 16])
        } else if (kind === "chat-options") {
            p.fillStyle = p.strokeStyle
            for (var dot = 6; dot <= 18; dot += 6) {
                p.beginPath()
                p.arc(dot, 12, 1.6, 0, Math.PI * 2)
                p.fill()
            }
        } else if (kind === "settings") {
            p.beginPath(); p.arc(12, 12, 5.5, 0, Math.PI * 2); p.stroke()
            p.beginPath(); p.arc(12, 12, 1.8, 0, Math.PI * 2); p.stroke()
            for (var n = 0; n < 8; n++) {
                var a = n * Math.PI / 4
                path([12 + Math.cos(a) * 7.5, 12 + Math.sin(a) * 7.5,
                      12 + Math.cos(a) * 9.2, 12 + Math.sin(a) * 9.2])
            }
        }
        p.restore()
    }
}
