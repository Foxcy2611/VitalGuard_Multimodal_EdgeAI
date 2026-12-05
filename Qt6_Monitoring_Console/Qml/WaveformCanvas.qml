import QtQuick
import VitalGuard 1.0

Rectangle {
    id: waveRoot
    radius: 10
    color: Theme.bgViewport
    border.color: distress ? Theme.medicalRed : Theme.borderSubtle
    border.width: distress ? 2 : 1
    clip: true

    property var  samples:    []
    property bool distress:   false
    property int  sampleRate: 16000
    property real rmsDb:      -34.2

    onSamplesChanged: waveCanvas.requestPaint()
    onDistressChanged: waveCanvas.requestPaint()
    onWidthChanged: waveCanvas.requestPaint()
    onHeightChanged: waveCanvas.requestPaint()

    Canvas {
        id: waveCanvas
        anchors.fill: parent

        onPaint: {
            var ctx = getContext("2d")
            var w = width
            var h = height
            var midY = h * 0.5
            ctx.clearRect(0, 0, w, h)

            // 1. Lưới biên độ ngang
            ctx.strokeStyle = "rgba(148, 163, 184, 0.12)"
            ctx.lineWidth = 1
            var lines = [0.2, 0.5, 0.8]
            for (var i = 0; i < lines.length; ++i) {
                ctx.beginPath()
                ctx.moveTo(0, h * lines[i])
                ctx.lineTo(w, h * lines[i])
                ctx.stroke()
            }

            var data = waveRoot.samples
            if (!data || data.length < 2) {
                return
            }

            // 2. Vẽ các cột phổ biên độ đối xứng qua trục giữa
            var count = data.length
            var stepX = w / count
            var barW = Math.max(2, stepX * 0.62)

            for (var j = 0; j < count; ++j) {
                var amp = Math.min(1.0, Math.abs(data[j]))
                var barH = Math.max(3, amp * (h * 0.78))
                var x = j * stepX + (stepX - barW) * 0.5
                var y = midY - barH * 0.5

                if (waveRoot.distress && amp > 0.45) {
                    ctx.fillStyle = "#EF4444"
                } else if (waveRoot.distress) {
                    ctx.fillStyle = "#F59E0B"
                } else {
                    ctx.fillStyle = "#38BDF8"
                }
                ctx.fillRect(x, y, barW, barH)
            }
        }
    }

    // Nhãn thông số phần cứng micro I2S góc trên trái
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: 10
        height: 26
        implicitWidth: micHudTxt.implicitWidth + 18
        radius: 6
        color: "#CC0F172A"
        border.color: "#334155"

        Text {
            id: micHudTxt
            anchors.centerIn: parent
            text: "INMP441 I2S  |  " + (waveRoot.sampleRate / 1000).toFixed(0) + " kHz / 16-bit  |  Mức âm: " + waveRoot.rmsDb.toFixed(1) + " dBFS"
            color: "#F8FAFC"
            font.pixelSize: 11
            font.bold: true
        }
    }

    // Nhãn trạng thái âm học góc trên phải
    Rectangle {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 10
        height: 26
        implicitWidth: audioStateTxt.implicitWidth + 18
        radius: 6
        color: waveRoot.distress ? Theme.medicalRed : "#CC0F172A"

        Text {
            id: audioStateTxt
            anchors.centerIn: parent
            text: waveRoot.distress ? "PHÁT HIỆN ÂM THANH KHẨN CẤP" : "MÔI TRƯỜNG YÊN TĨNH"
            color: "#FFFFFF"
            font.pixelSize: 11
            font.bold: true
        }
    }
}