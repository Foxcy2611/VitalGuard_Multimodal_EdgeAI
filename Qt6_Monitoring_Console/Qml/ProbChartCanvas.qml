import QtQuick
import VitalGuard 1.0

Item {
    id: chartRoot

    property var  history:       []
    property real threshold:     0.80
    property real recoverThresh: 0.30

    onHistoryChanged: chartCanvas.requestPaint()
    onWidthChanged: chartCanvas.requestPaint()
    onHeightChanged: chartCanvas.requestPaint()
    
    Connections {
        target: Theme
        function onDarkModeChanged() { chartCanvas.requestPaint() }
    }

    Canvas {
        id: chartCanvas
        anchors.fill: parent

        onPaint: {
            var ctx = getContext("2d")
            var w = width
            var h = height
            var padL = 36
            var padR = 12
            var padT = 12
            var padB = 22
            var plotW = Math.max(10, w - padL - padR)
            var plotH = Math.max(10, h - padT - padB)

            ctx.clearRect(0, 0, w, h)

            // 1. Vùng cảnh báo đỏ phía trên ngưỡng 0.80
            var yThresh = padT + plotH * (1.0 - chartRoot.threshold)
            ctx.fillStyle = Theme.darkMode ? "rgba(239, 68, 68, 0.12)" : "rgba(220, 38, 38, 0.08)"
            ctx.fillRect(padL, padT, plotW, yThresh - padT)

            // 2. Đường lưới ngang (0.0, 0.3, 0.5, 0.8, 1.0)
            ctx.font = "10px sans-serif"
            ctx.fillStyle = Theme.textMuted
            var ticks = [1.0, 0.8, 0.5, 0.3, 0.0]
            for (var i = 0; i < ticks.length; ++i) {
                var val = ticks[i]
                var y = padT + plotH * (1.0 - val)
                ctx.fillText(val.toFixed(1), 4, y + 3)

                ctx.beginPath()
                if (Math.abs(val - chartRoot.threshold) < 0.01) {
                    ctx.strokeStyle = Theme.medicalRed
                    ctx.lineWidth = 1.5
                    ctx.setLineDash([5, 4])
                } else {
                    ctx.strokeStyle = Theme.borderSubtle
                    ctx.lineWidth = 1
                    ctx.setLineDash([])
                }
                ctx.moveTo(padL, y)
                ctx.lineTo(padL + plotW, y)
                ctx.stroke()
            }
            ctx.setLineDash([])

            // 3. Vẽ đường cong fall_prob
            var pts = chartRoot.history
            if (!pts || pts.length < 2) {
                return
            }

            var stepX = plotW / Math.max(1, pts.length - 1)
            ctx.beginPath()
            for (var j = 0; j < pts.length; ++j) {
                var px = padL + j * stepX
                var py = padT + plotH * (1.0 - Math.max(0.0, Math.min(1.0, pts[j])))
                if (j === 0) ctx.moveTo(px, py)
                else ctx.lineTo(px, py)
            }
            ctx.strokeStyle = Theme.medicalRed
            ctx.lineWidth = 2.5
            ctx.stroke()

            // Tô bóng mờ dưới đường cong
            ctx.lineTo(padL + (pts.length - 1) * stepX, padT + plotH)
            ctx.lineTo(padL, padT + plotH)
            ctx.closePath()
            ctx.fillStyle = Theme.darkMode ? "rgba(239, 68, 68, 0.18)" : "rgba(220, 38, 38, 0.12)"
            ctx.fill()
        }
    }
}