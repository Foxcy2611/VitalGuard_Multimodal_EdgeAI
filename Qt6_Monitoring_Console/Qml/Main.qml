import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import VitalGuard 1.0

ApplicationWindow {
    id: root
    width: 1280
    height: 760
    minimumWidth: 1024
    minimumHeight: 640
    visibility: ApplicationWindow.Maximized
    visible: true
    title: "VitalGuard Medical AI — Multimodal Monitoring Console (PTIT)"
    color: Theme.bgPrimary

    // ==================== TRẠNG THÁI HỆ THỐNG & DỮ LIỆU DEMO ====================
    property bool   brokerConnected: true
    property bool   luckfoxOnline:   true
    property bool   esp32Online:     true
    property bool   alarmMuted:      false

    // Trạng thái Thị giác (Luckfox RV1106)
    property bool   simFallActive:   false
    property bool   personDetected:  true
    property bool   fallDetected:    false
    property real   fallProb:        0.08
    property real   fallLogit:       -2.44
    property real   visionFps:       27.4
    property real   torsoAngle:      0.06
    property real   hipVelocity:     0.004
    property var    currentBbox:     [0.40, 0.16, 0.60, 0.88]
    property var    currentKps:      []
    property var    probHistory:     []

    // Trạng thái Âm thanh & Sinh hiệu (ESP32-S3)
    property bool   simAudioActive:  false
    property string kwsLabel:        "Bình thường"
    property real   rmsDb:           -35.0
    property var    audioSamples:    []
    property var    kwsScores:       []
    property int    heartRate:       76
    property int    spo2:            98
    property real   bodyTemp:        36.7
    property int    respRate:        16
    property var    hrHistory:       []

    property real   simPhase:        0.0
    readonly property bool anyEmergency: (root.fallDetected || root.simAudioActive)

    ListModel {
        id: eventLogModel
        ListElement { time: "22:30:05"; severity: "INFO"; source: "SYSTEM"; message: "Khởi tạo trạm giám sát VitalGuard Medical AI (PTIT — 7 phân hệ lâm sàng)." }
        ListElement { time: "22:30:06"; severity: "INFO"; source: "LUCKFOX"; message: "Sẵn sàng nhận gói tin JSON từ topic vitalguard/vision/telemetry." }
        ListElement { time: "22:30:07"; severity: "INFO"; source: "ESP32-S3"; message: "Sẵn sàng nhận luồng âm thanh I2S & sinh hiệu từ vitalguard/audio/telemetry." }
    }

    ListModel {
        id: incidentHistoryModel
        ListElement { code: "INC-2026-04"; timestamp: "Hôm nay • 19:42:18"; category: "VISION"; title: "Té ngã cạnh giường bệnh (Góc nghiêng 81.4°)"; peakProb: 0.946; statusText: "Đã xác nhận" }
        ListElement { code: "INC-2026-03"; timestamp: "Hôm nay • 14:15:09"; category: "AUDIO";  title: "Phát hiện từ khóa cầu cứu & tiếng ho kéo dài"; peakProb: 0.892; statusText: "Đã kiểm tra" }
        ListElement { code: "INC-2026-02"; timestamp: "Hôm qua • 21:08:51"; category: "VISION"; title: "Mất thăng bằng khi di chuyển gần cửa phòng"; peakProb: 0.864; statusText: "Đã xác nhận" }
        ListElement { code: "INC-2026-01"; timestamp: "Hôm qua • 08:33:12"; category: "AUDIO";  title: "Cảnh báo nhịp tim tăng nhẹ (114 bpm)"; peakProb: 0.815; statusText: "Đã ổn định" }
    }

    function appendLog(severity, source, msg) {
        var now = new Date()
        var ts = Qt.formatTime(now, "hh:mm:ss")
        eventLogModel.insert(0, { time: ts, severity: severity, source: source, message: msg })
        if (eventLogModel.count > 60) {
            eventLogModel.remove(60)
        }
    }

    // Bộ tạo dữ liệu 10 Hz đồng bộ cho Vision + Audio + Vitals
    Timer {
        id: demoSimTimer
        interval: 100
        running: true
        repeat: true
        onTriggered: {
            root.simPhase += 0.18
            var sway = Math.sin(root.simPhase) * 0.015

            // 1. Cập nhật dữ liệu Thị giác (Luckfox)
            if (!root.simFallActive) {
                root.fallDetected = false
                root.fallProb     = 0.07 + Math.abs(Math.sin(root.simPhase * 0.7)) * 0.06
                root.fallLogit    = Math.log(root.fallProb / (1.0 - root.fallProb))
                root.visionFps    = 27.0 + Math.cos(root.simPhase) * 0.6
                root.torsoAngle   = 0.04 + Math.abs(sway) * 1.5
                root.hipVelocity  = sway * 0.2

                var cx = 0.50 + sway
                root.currentBbox = [cx - 0.10, 0.16, cx + 0.10, 0.88]
                root.currentKps = [
                    [cx, 0.21, 0.96], [cx - 0.015, 0.20, 0.94], [cx + 0.015, 0.20, 0.94],
                    [cx - 0.03, 0.21, 0.90], [cx + 0.03, 0.21, 0.90],
                    [cx - 0.06, 0.30, 0.95], [cx + 0.06, 0.30, 0.95],
                    [cx - 0.08, 0.43, 0.92], [cx + 0.08, 0.43, 0.92],
                    [cx - 0.09, 0.54, 0.89], [cx + 0.09, 0.54, 0.89],
                    [cx - 0.045, 0.53, 0.95], [cx + 0.045, 0.53, 0.95],
                    [cx - 0.05, 0.70, 0.93], [cx + 0.05, 0.70, 0.93],
                    [cx - 0.055, 0.86, 0.91], [cx + 0.055, 0.86, 0.91]
                ]
            } else {
                if (!root.fallDetected) {
                    root.fallDetected = true
                    root.appendLog("CRITICAL", "LUCKFOX-NPU", "Cảnh báo té ngã! Xác suất vượt ngưỡng 0.80 (3 cửa sổ liên tiếp).")
                    incidentHistoryModel.insert(0, {
                        code: "INC-LIVE-01",
                        timestamp: "Vừa xong • " + Qt.formatTime(new Date(), "hh:mm:ss"),
                        category: "VISION",
                        title: "Phát hiện té ngã trực tiếp (Giả lập NPU)",
                        peakProb: 0.94,
                        statusText: "Đang xử lý"
                    })
                }
                root.fallProb    = 0.93 + Math.sin(root.simPhase) * 0.03
                root.fallLogit   = Math.log(root.fallProb / (1.0 - root.fallProb))
                root.visionFps   = 26.8 + Math.sin(root.simPhase) * 0.4
                root.torsoAngle  = 0.91
                root.hipVelocity = 0.012

                root.currentBbox = [0.24, 0.70, 0.76, 0.88]
                root.currentKps = [
                    [0.28, 0.76, 0.94], [0.27, 0.75, 0.91], [0.27, 0.77, 0.91],
                    [0.30, 0.74, 0.88], [0.30, 0.78, 0.88],
                    [0.38, 0.74, 0.95], [0.38, 0.81, 0.94],
                    [0.44, 0.71, 0.90], [0.43, 0.84, 0.89],
                    [0.49, 0.70, 0.86], [0.48, 0.85, 0.86],
                    [0.54, 0.76, 0.95], [0.54, 0.81, 0.95],
                    [0.64, 0.77, 0.92], [0.64, 0.82, 0.92],
                    [0.73, 0.78, 0.90], [0.73, 0.83, 0.90]
                ]
            }

            var hist = root.probHistory.slice()
            hist.push(root.fallProb)
            if (hist.length > 60) hist.shift()
            root.probHistory = hist

            // 2. Cập nhật dữ liệu Âm thanh & Sinh hiệu (ESP32-S3)
            var waves = []
            for (var i = 0; i < 48; ++i) {
                var base = Math.sin(root.simPhase * 2.2 + i * 0.45) * Math.cos(i * 0.18 - root.simPhase)
                waves.push(root.simAudioActive ? (base * 0.88) : (base * 0.16))
            }
            root.audioSamples = waves

            if (root.simAudioActive) {
                root.kwsLabel  = "Từ khóa \"Cứu tôi\" (91.4%)"
                root.rmsDb     = -11.4 + Math.sin(root.simPhase) * 2.1
                root.heartRate = 116 + Math.round(Math.sin(root.simPhase) * 3)
                root.spo2      = 93
                root.respRate  = 26
                root.kwsScores = [
                    { name: "Từ khóa Cầu cứu (\"Cứu tôi\" / \"Help\")", prob: 0.914, alert: true, safe: false },
                    { name: "Tiếng Rên rỉ / Va đập mạnh", prob: 0.052, alert: false, safe: false },
                    { name: "Tiếng Ho / Thở rít bất thường", prob: 0.021, alert: false, safe: false },
                    { name: "Môi trường Bình thường (Background)", prob: 0.013, alert: false, safe: true }
                ]
            } else {
                root.kwsLabel  = "Bình thường"
                root.rmsDb     = -36.5 + Math.cos(root.simPhase) * 1.8
                root.heartRate = 76 + Math.round(Math.sin(root.simPhase * 0.5) * 2)
                root.spo2      = 98
                root.respRate  = 16
                root.kwsScores = [
                    { name: "Môi trường Bình thường (Background)", prob: 0.935, alert: false, safe: true },
                    { name: "Tiếng Ho / Thở rít bất thường", prob: 0.038, alert: false, safe: false },
                    { name: "Tiếng Rên rỉ / Va đập mạnh", prob: 0.016, alert: false, safe: false },
                    { name: "Từ khóa Cầu cứu (\"Cứu tôi\" / \"Help\")", prob: 0.011, alert: false, safe: false }
                ]
            }

            var hHist = root.hrHistory.slice()
            hHist.push(root.heartRate)
            if (hHist.length > 40) hHist.shift()
            root.hrHistory = hHist
        }
    }

    // ==================== HEADER Y TẾ ====================
    header: TopHeader {
        brokerConnected: root.brokerConnected
        luckfoxOnline:   root.luckfoxOnline
        esp32Online:     root.esp32Online
        simFallActive:   root.simFallActive
        alarmMuted:      root.alarmMuted

        onToggleAlarmMute: {
            root.alarmMuted = !root.alarmMuted
            root.appendLog("INFO", "OPERATOR", root.alarmMuted ? "Đã tắt tiếng còi báo động." : "Đã bật lại còi báo động.")
        }
        onToggleSimFall: {
            root.simFallActive = !root.simFallActive
            if (!root.simFallActive) {
                root.appendLog("INFO", "OPERATOR", "Đã tắt chế độ giả lập té ngã.")
            }
        }
    }

    // ==================== NỘI DUNG CHÍNH (7 TAB) ====================
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: [
                    "1. Tổng quan",
                    "2. Thị giác AI",
                    "3. Âm thanh & Sinh hiệu",
                    "4. Lịch sử & Replay",
                    "5. Cấu hình",
                    "6. Bệnh nhân",
                    "7. Tác giả"
                ]
                delegate: Button {
                    id: tabBtn
                    required property int index
                    required property string modelData
                    readonly property bool selected: viewStack.currentIndex === index

                    text: modelData
                    implicitHeight: 36
                    leftPadding: 12; rightPadding: 12
                    onClicked: viewStack.currentIndex = index

                    background: Rectangle {
                        radius: 8
                        color: tabBtn.selected ? Theme.medicalRed : Theme.bgCard
                        border.color: tabBtn.selected ? Theme.medicalRed : Theme.borderSubtle
                        border.width: 1
                    }
                    contentItem: Text {
                        text: tabBtn.text
                        color: tabBtn.selected ? "#FFFFFF" : Theme.textSecondary
                        font.pixelSize: 12
                        font.bold: tabBtn.selected
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }

            Item { Layout.fillWidth: true }

            // Banner cảnh báo khẩn cấp có hiệu ứng nhấp nháy thu hút chú ý
            Rectangle {
                id: emergencyBanner
                visible: root.anyEmergency
                height: 36
                implicitWidth: alertTxt.implicitWidth + 24
                radius: 8
                color: Theme.medicalRed

                SequentialAnimation on opacity {
                    running: root.anyEmergency
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.55; duration: 450 }
                    NumberAnimation { to: 1.0; duration: 450 }
                }

                Text {
                    id: alertTxt
                    anchors.centerIn: parent
                    text: root.fallDetected
                          ? ("KHẨN CẤP: TÉ NGÃ (" + (root.fallProb * 100).toFixed(1) + "%)")
                          : "KHẨN CẤP: ÂM THANH CẦU CỨU"
                    color: "#FFFFFF"
                    font.pixelSize: 12
                    font.bold: true
                }
            }
        }

        StackLayout {
            id: viewStack
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: 1

            OverviewTab {
                fallDetected:  root.fallDetected
                audioDistress: root.simAudioActive
                kwsLabel:      root.kwsLabel
                heartRate:     root.heartRate
                spo2:          root.spo2
                fallProb:      root.fallProb
                fps:           root.visionFps
                eventModel:    eventLogModel

                onOpenVisionTab: viewStack.currentIndex = 1
                onOpenAudioTab:  viewStack.currentIndex = 2
                onClearLogsClicked: eventLogModel.clear()
            }

            VisionTab {
                personDetected: root.personDetected
                fallDetected:   root.fallDetected
                fallProb:       root.fallProb
                fallLogit:      root.fallLogit
                fps:            root.visionFps
                torsoAngle:     root.torsoAngle
                hipVelocity:    root.hipVelocity
                bbox:           root.currentBbox
                keypoints:      root.currentKps
                probHistory:    root.probHistory

                onResetAlertClicked: {
                    root.simFallActive = false
                    root.fallDetected = false
                    root.appendLog("INFO", "OPERATOR", "Xác nhận cảnh báo & gửi lệnh {\"cmd\":\"reset_alert\"} qua MQTT.")
                }
            }

            AudioVitalsTab {
                audioDistress: root.simAudioActive
                kwsLabel:      root.kwsLabel
                rmsDb:         root.rmsDb
                audioSamples:  root.audioSamples
                kwsScores:     root.kwsScores
                heartRate:     root.heartRate
                spo2:          root.spo2
                bodyTemp:      root.bodyTemp
                respRate:      root.respRate
                hrHistory:     root.hrHistory

                onToggleAudioDistress: {
                    root.simAudioActive = !root.simAudioActive
                    if (root.simAudioActive) {
                        root.appendLog("CRITICAL", "ESP32-KWS", "Phát hiện từ khóa cầu cứu & nhịp tim tăng cao (116 bpm)!")
                    } else {
                        root.appendLog("INFO", "ESP32-KWS", "Đã tắt giả lập âm thanh khẩn cấp.")
                    }
                }
            }

            HistoryReplayTab {
                incidentModel: incidentHistoryModel
            }

            SettingsTab {
                onApplySettingsRequested: function(summary) {
                    root.appendLog("INFO", "CONFIG", summary)
                }
            }

            PatientTab {
                fallDetected: root.fallDetected
                fallProb:     root.fallProb
                torsoAngle:   root.torsoAngle

                onAddClinicalNote: function(noteText) {
                    root.appendLog("INFO", "CLINICAL", noteText)
                }
            }

            CreatorTab {}
        }
    }
}