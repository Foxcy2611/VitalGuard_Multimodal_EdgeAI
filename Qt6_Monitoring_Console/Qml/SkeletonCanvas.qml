import QtQuick
import QtQuick.Layouts
import VitalGuard 1.0

Rectangle {
    id: viewport
    radius: 10
    color: nightVisionMode ? "#04130D" : Theme.bgViewport
    border.color: fallDetected ? Theme.medicalRed : Theme.borderSubtle
    border.width: fallDetected ? 2 : 1
    clip: true

    property bool  personDetected:  true
    property bool  fallDetected:    false
    property bool  nightVisionMode: false
    property real  fallProb:        0.08
    property real  fps:             27.5
    property var   bbox:            [0.36, 0.16, 0.64, 0.88]
    property var   keypoints:       []

    onBboxChanged: canvas.requestPaint()
    onKeypointsChanged: canvas.requestPaint()
    onFallDetectedChanged: canvas.requestPaint()
    onPersonDetectedChanged: canvas.requestPaint()
    onNightVisionModeChanged: canvas.requestPaint()
    onWidthChanged: canvas.requestPaint()
    onHeightChanged: canvas.requestPaint()

    Connections {
        target: Theme
        function onDarkModeChanged() { canvas.requestPaint() }
    }

    Canvas {
        id: canvas
        anchors.fill: parent

        readonly property var skeletonEdges: [
            [0, 1], [0, 2], [1, 3], [2, 4],           // Đầu & mặt
            [5, 6], [5, 7], [7, 9], [6, 8], [8, 10],  // Vai & hai tay
            [5, 11], [6, 12], [11, 12],               // Thân mình
            [11, 13], [13, 15], [12, 14], [14, 16]    // Hai chân
        ]

        onPaint: {
            var ctx = getContext("2d")
            var w = width
            var h = height
            ctx.clearRect(0, 0, w, h)

            // 1. Nền lưới tọa độ hoặc khung ngắm Camera Hồng ngoại (IR Night-Vision)
            if (viewport.nightVisionMode) {
                ctx.strokeStyle = "rgba(16, 185, 129, 0.16)"
                ctx.lineWidth = 1
                // Vùng giám sát giường/sàn bệnh nhân (ROI Zone)
                ctx.strokeRect(w * 0.14, h * 0.10, w * 0.72, h * 0.80)
                // Tâm ngắm camera
                ctx.beginPath()
                ctx.moveTo(w * 0.5 - 18, h * 0.5); ctx.lineTo(w * 0.5 + 18, h * 0.5)
                ctx.moveTo(w * 0.5, h * 0.5 - 18); ctx.lineTo(w * 0.5, h * 0.5 + 18)
                ctx.stroke()
            } else {
                ctx.strokeStyle = "rgba(148, 163, 184, 0.10)"
                ctx.lineWidth = 1
                var step = 40
                for (var gx = step; gx < w; gx += step) {
                    ctx.beginPath(); ctx.moveTo(gx, 0); ctx.lineTo(gx, h); ctx.stroke()
                }
                for (var gy = step; gy < h; gy += step) {
                    ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(w, gy); ctx.stroke()
                }
            }

            // Vẽ vạch sàn tham chiếu
            ctx.strokeStyle = "rgba(220, 38, 38, 0.28)"
            ctx.setLineDash([6, 4])
            ctx.beginPath()
            ctx.moveTo(20, h * 0.88)
            ctx.lineTo(w - 20, h * 0.88)
            ctx.stroke()
            ctx.setLineDash([])

            if (!viewport.personDetected || viewport.keypoints.length < 17) {
                return
            }

            // 2. Vẽ khung bao Bounding Box chuẩn hóa [x1, y1, x2, y2]
            var bx1 = viewport.bbox[0] * w
            var by1 = viewport.bbox[1] * h
            var bw  = (viewport.bbox[2] - viewport.bbox[0]) * w
            var bh  = (viewport.bbox[3] - viewport.bbox[1]) * h

            var boxColor = viewport.fallDetected ? "#EF4444" : "#10B981"
            ctx.strokeStyle = boxColor
            ctx.lineWidth = 2.5
            ctx.strokeRect(bx1, by1, bw, bh)

            var labelText = viewport.fallDetected
                            ? ("FALL DETECTED (" + (viewport.fallProb * 100).toFixed(0) + "%)")
                            : ("PATIENT TRACKED (" + (viewport.fallProb * 100).toFixed(0) + "%)")
            ctx.font = "bold 12px sans-serif"
            var textW = ctx.measureText(labelText).width + 14
            ctx.fillStyle = boxColor
            ctx.fillRect(bx1, Math.max(0, by1 - 22), textW, 22)
            ctx.fillStyle = "#FFFFFF"
            ctx.fillText(labelText, bx1 + 7, Math.max(15, by1 - 7))

            // 3. Vẽ 16 đoạn nối khớp xương COCO-17
            ctx.lineWidth = 3
            ctx.strokeStyle = viewport.fallDetected ? "#FCA5A5" : (viewport.nightVisionMode ? "#34D399" : "#38BDF8")
            for (var e = 0; e < skeletonEdges.length; ++e) {
                var i1 = skeletonEdges[e][0]
                var i2 = skeletonEdges[e][1]
                var p1 = viewport.keypoints[i1]
                var p2 = viewport.keypoints[i2]
                if (p1[2] >= 0.30 && p2[2] >= 0.30) {
                    ctx.beginPath()
                    ctx.moveTo(p1[0] * w, p1[1] * h)
                    ctx.lineTo(p2[0] * w, p2[1] * h)
                    ctx.stroke()
                }
            }

            // 4. Vẽ 17 điểm khớp xương
            for (var k = 0; k < 17; ++k) {
                var kp = viewport.keypoints[k]
                if (kp[2] >= 0.30) {
                    var kx = kp[0] * w
                    var ky = kp[1] * h
                    ctx.beginPath()
                    ctx.arc(kx, ky, 4.5, 0, 2 * Math.PI)
                    ctx.fillStyle = viewport.fallDetected ? "#EF4444" : "#F59E0B"
                    ctx.fill()
                    ctx.lineWidth = 1.5
                    ctx.strokeStyle = "#FFFFFF"
                    ctx.stroke()
                }
            }
        }
    }

    // Nhãn HUD góc trên trái
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: 12
        height: 28
        implicitWidth: hudText.implicitWidth + 20
        radius: 6
        color: "#CC0F172A"
        border.color: "#334155"
        border.width: 1

        Text {
            id: hudText
            anchors.centerIn: parent
            text: "CAM-01 (SC3336 MIPI)  |  " + viewport.fps.toFixed(1) + " FPS  |  RKNN INT8"
            color: "#F8FAFC"
            font.pixelSize: 11
            font.bold: true
        }
    }

    // Nhãn trạng thái trực tiếp góc trên phải
    Rectangle {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 12
        height: 28
        implicitWidth: liveRow.implicitWidth + 18
        radius: 6
        color: viewport.fallDetected ? Theme.medicalRed : "#CC0F172A"

        RowLayout {
            id: liveRow
            anchors.centerIn: parent
            spacing: 6
            Rectangle {
                width: 8; height: 8; radius: 4
                color: viewport.fallDetected ? "#FFFFFF" : "#10B981"
            }
            Text {
                text: viewport.fallDetected ? "CẢNH BÁO TÉ NGÃ" : "GIÁM SÁT TRỰC TIẾP"
                color: "#FFFFFF"
                font.pixelSize: 11
                font.bold: true
            }
        }
    }

    // Nút chuyển chế độ nền Lưới Riêng tư <-> Camera IR góc dưới trái
    Rectangle {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.margins: 12
        height: 26
        implicitWidth: modeSwitchTxt.implicitWidth + 18
        radius: 6
        color: "#CC0F172A"
        border.color: viewport.nightVisionMode ? "#10B981" : "#475569"

        Text {
            id: modeSwitchTxt
            anchors.centerIn: parent
            text: viewport.nightVisionMode ? "Nền: Camera IR HUD (Click đổi)" : "Nền: Lưới Riêng tư (Click đổi)"
            color: viewport.nightVisionMode ? "#34D399" : "#CBD5E1"
            font.pixelSize: 10
            font.bold: true
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: viewport.nightVisionMode = !viewport.nightVisionMode
        }
    }
}