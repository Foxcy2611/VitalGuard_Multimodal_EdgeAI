import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import VitalGuard 1.0

RowLayout {
    id: historyTab
    spacing: 14

    required property ListModel incidentModel

    property int  selectedIndex: 0
    property int  replayFrame:   14
    property bool isPlaying:     true
    property real playbackSpeed: 1.0
    property string filterType:  "ALL"

    // Bộ đếm phát lại chuỗi 20 frame khung xương
    Timer {
        id: replayTimer
        interval: Math.round(140 / historyTab.playbackSpeed)
        running: historyTab.visible && historyTab.isPlaying
        repeat: true
        onTriggered: {
            historyTab.replayFrame = (historyTab.replayFrame + 1) % 20
        }
    }

    // Hàm nội suy tư thế 20 frame (Frame 0..6: Đứng -> Frame 7..13: Mất thăng bằng -> Frame 14..19: Nằm sàn)
    function computeReplayPose(frameIdx) {
        var t = Math.max(0.0, Math.min(1.0, (frameIdx - 5) / 9.0))
        var ease = t * t * (3.0 - 2.0 * t) // Smoothstep

        var headX = 0.48 - ease * 0.21
        var headY = 0.21 + ease * 0.55
        var shX   = 0.48 - ease * 0.10
        var shY   = 0.30 + ease * 0.47
        var hipX  = 0.48 + ease * 0.06
        var hipY  = 0.53 + ease * 0.25
        var kneeX = 0.48 + ease * 0.16
        var kneeY = 0.70 + ease * 0.09
        var footX = 0.48 + ease * 0.25
        var footY = 0.86 - ease * 0.06

        var minX = Math.max(0.05, headX - 0.06)
        var maxX = Math.min(0.95, footX + 0.05)
        var minY = Math.max(0.08, headY - 0.07)
        var maxY = 0.88

        var prob = (frameIdx < 7) ? (0.09 + frameIdx * 0.03)
                 : (frameIdx < 12) ? (0.35 + (frameIdx - 7) * 0.11)
                 : (0.89 + (frameIdx - 12) * 0.012)

        return {
            prob: Math.min(0.98, prob),
            fall: frameIdx >= 11,
            angle: 0.06 + ease * 0.86,
            dy: (frameIdx >= 6 && frameIdx <= 13) ? 0.068 : 0.004,
            bbox: [minX, minY, maxX, maxY],
            kps: [
                [headX, headY, 0.96], [headX - 0.01, headY - 0.01, 0.93], [headX + 0.01, headY + 0.01, 0.93],
                [headX + 0.02, headY - 0.01, 0.89], [headX + 0.02, headY + 0.01, 0.89],
                [shX, shY - 0.03, 0.95], [shX, shY + 0.03, 0.95],
                [shX + 0.05, shY - 0.06, 0.91], [shX + 0.05, shY + 0.06, 0.91],
                [shX + 0.10, shY - 0.07, 0.87], [shX + 0.10, shY + 0.07, 0.87],
                [hipX, hipY - 0.025, 0.95], [hipX, hipY + 0.025, 0.95],
                [kneeX, kneeY - 0.025, 0.92], [kneeX, kneeY + 0.025, 0.92],
                [footX, footY - 0.025, 0.90], [footX, footY + 0.025, 0.90]
            ]
        }
    }

    readonly property var currentPose: computeReplayPose(replayFrame)

    // ==================== CỘT TRÁI: DANH SÁCH SỰ CỐ & THỐNG KÊ 24H (44%) ====================
    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 44
        spacing: 14

        // Thẻ 1: Danh sách sự cố đã ghi nhận
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 12
            color: Theme.bgCard
            border.color: Theme.borderSubtle
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "LỊCH SỬ CẢNH BÁO & SỰ CỐ Y TẾ"
                        color: Theme.textPrimary
                        font.pixelSize: 13
                        font.bold: true
                    }
                    Item { Layout.fillWidth: true }

                    Repeater {
                        model: [
                            { id: "ALL", label: "Tất cả" },
                            { id: "VISION", label: "Thị giác" },
                            { id: "AUDIO", label: "Âm thanh" }
                        ]
                        delegate: Button {
                            id: fltBtn
                            text: modelData.label
                            implicitHeight: 26
                            leftPadding: 10; rightPadding: 10
                            onClicked: historyTab.filterType = modelData.id

                            background: Rectangle {
                                radius: 6
                                color: historyTab.filterType === modelData.id ? Theme.medicalRed : Theme.bgCardAlt
                                border.color: Theme.borderSubtle
                            }
                            contentItem: Text {
                                text: fltBtn.text
                                color: historyTab.filterType === modelData.id ? "#FFFFFF" : Theme.textSecondary
                                font.pixelSize: 11
                                font.bold: true
                            }
                        }
                    }
                }

                ListView {
                    id: incList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 8
                    model: historyTab.incidentModel

                    delegate: Rectangle {
                        id: incCard
                        required property int index
                        required property string code
                        required property string timestamp
                        required property string category
                        required property string title
                        required property real   peakProb
                        required property string statusText

                        readonly property bool visibleByFilter: (historyTab.filterType === "ALL" || historyTab.filterType === category)
                        readonly property bool isSelected: (historyTab.selectedIndex === index)

                        visible: visibleByFilter
                        width: incList.width
                        height: visibleByFilter ? 74 : 0
                        radius: 10
                        color: isSelected ? Theme.medicalRedSoft : Theme.bgCardAlt
                        border.color: isSelected ? Theme.medicalRed : Theme.borderSubtle
                        border.width: isSelected ? 1.5 : 1

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                historyTab.selectedIndex = incCard.index
                                historyTab.replayFrame = 0
                                historyTab.isPlaying = true
                            }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Rectangle {
                                    height: 20
                                    implicitWidth: catTxt.implicitWidth + 12
                                    radius: 4
                                    color: incCard.category === "VISION" ? Theme.medicalRed : Theme.accentInfo
                                    Text {
                                        id: catTxt
                                        anchors.centerIn: parent
                                        text: incCard.category
                                        color: "#FFFFFF"
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                }

                                Text {
                                    text: incCard.code + "  •  " + incCard.timestamp
                                    color: Theme.textMuted
                                    font.pixelSize: 11
                                    font.family: "monospace"
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: "Peak: " + (incCard.peakProb * 100).toFixed(1) + "%"
                                    color: Theme.medicalRed
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    Layout.fillWidth: true
                                    text: incCard.title
                                    color: Theme.textPrimary
                                    font.pixelSize: 12
                                    font.bold: true
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: incCard.statusText
                                    color: Theme.statusGreen
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                }
                            }
                        }
                    }
                }
            }
        }

        // Thẻ 2: Thống kê phân bổ tư thế bệnh nhân trong 24 giờ
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: distCol.implicitHeight + 28
            radius: 12
            color: Theme.bgCard
            border.color: Theme.borderSubtle
            border.width: 1

            ColumnLayout {
                id: distCol
                anchors.fill: parent
                anchors.margins: 14
                spacing: 8

                Text {
                    text: "PHÂN BỔ HOẠT ĐỘNG BỆNH NHÂN (24 GIỜ QUA)"
                    color: Theme.textPrimary
                    font.pixelSize: 12
                    font.bold: true
                }

                // Thanh tỷ lệ ngang
                Rectangle {
                    Layout.fillWidth: true
                    height: 14
                    radius: 7
                    color: Theme.bgCardAlt
                    clip: true

                    Row {
                        anchors.fill: parent
                        Rectangle { width: parent.width * 0.56; height: parent.height; color: Theme.statusGreen }
                        Rectangle { width: parent.width * 0.28; height: parent.height; color: Theme.accentInfo }
                        Rectangle { width: parent.width * 0.14; height: parent.height; color: Theme.statusAmber }
                        Rectangle { width: parent.width * 0.02; height: parent.height; color: Theme.medicalRed }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    Text { text: "■ Đứng/Đi lại: 56%"; color: Theme.statusGreen; font.pixelSize: 11; font.bold: true }
                    Text { text: "■ Ngồi nghỉ: 28%"; color: Theme.accentInfo; font.pixelSize: 11; font.bold: true }
                    Text { text: "■ Nằm giường: 14%"; color: Theme.statusAmber; font.pixelSize: 11; font.bold: true }
                    Text { text: "■ Sự cố: 2%"; color: Theme.medicalRed; font.pixelSize: 11; font.bold: true }
                }
            }
        }
    }

    // ==================== CỘT PHẢI: TRÌNH PHÁT LẠI CHUỖI 20 FRAME KHUNG XƯƠNG (56%) ====================
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 56
        radius: 12
        color: Theme.bgCard
        border.color: Theme.borderSubtle
        border.width: 1

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                ColumnLayout {
                    spacing: 2
                    Text {
                        text: "TRÌNH PHÁT LẠI QUỸ ĐẠO KHUNG XƯƠNG (20-FRAME SLIDING WINDOW)"
                        color: Theme.textPrimary
                        font.pixelSize: 13
                        font.bold: true
                    }
                    Text {
                        text: "Tái hiện chuỗi 20 khung hình kích hoạt cảnh báo Fall-LSTM (không lưu video thô)"
                        color: Theme.textMuted
                        font.pixelSize: 11
                    }
                }
                Item { Layout.fillWidth: true }

                Rectangle {
                    height: 26
                    implicitWidth: frmBadge.implicitWidth + 16
                    radius: 6
                    color: Theme.medicalRedSoft
                    border.color: Theme.medicalRedBdr
                    Text {
                        id: frmBadge
                        anchors.centerIn: parent
                        text: "Frame #" + (historyTab.replayFrame + 1) + " / 20"
                        color: Theme.medicalRed
                        font.pixelSize: 12
                        font.bold: true
                    }
                }
            }

            // Khung vẽ lại chuỗi khung xương theo từng frame
            SkeletonCanvas {
                Layout.fillWidth: true
                Layout.fillHeight: true
                personDetected: true
                fallDetected:   historyTab.currentPose.fall
                fallProb:       historyTab.currentPose.prob
                fps:            27.0
                bbox:           historyTab.currentPose.bbox
                keypoints:      historyTab.currentPose.kps
            }

            // Dải thông số động học tại frame đang phát
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Repeater {
                    model: [
                        { label: "Góc nghiêng θ", val: (historyTab.currentPose.angle * 90).toFixed(1) + "°" },
                        { label: "Vận tốc rơi dy", val: historyTab.currentPose.dy.toFixed(3) },
                        { label: "Xác suất Fall-LSTM", val: (historyTab.currentPose.prob * 100).toFixed(1) + "%" },
                        { label: "Giai đoạn chuyển động", val: historyTab.replayFrame < 7 ? "Ổn định" : (historyTab.replayFrame < 12 ? "Mất thăng bằng" : "Chạm sàn") }
                    ]
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: 48
                        radius: 8
                        color: Theme.bgCardAlt
                        border.color: Theme.borderSubtle

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 1
                            Text { text: modelData.label; color: Theme.textMuted; font.pixelSize: 10; Layout.alignment: Qt.AlignHCenter }
                            Text { text: modelData.val; color: Theme.textPrimary; font.pixelSize: 12; font.bold: true; Layout.alignment: Qt.AlignHCenter }
                        }
                    }
                }
            }

            // Thanh điều khiển phát lại (Play/Pause, Tua từng frame, Tốc độ)
            Rectangle {
                Layout.fillWidth: true
                height: 50
                radius: 10
                color: Theme.bgCardAlt
                border.color: Theme.borderSubtle

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10

                    Button {
                        id: playPauseBtn
                        text: historyTab.isPlaying ? "Tạm dừng" : "Phát tiếp"
                        implicitHeight: 32
                        leftPadding: 14; rightPadding: 14
                        onClicked: historyTab.isPlaying = !historyTab.isPlaying

                        background: Rectangle {
                            radius: 6
                            color: Theme.medicalRed
                        }
                        contentItem: Text {
                            text: playPauseBtn.text
                            color: "#FFFFFF"
                            font.pixelSize: 11
                            font.bold: true
                        }
                    }

                    Button {
                        id: prevFrmBtn
                        text: "<"
                        implicitWidth: 30; implicitHeight: 32
                        onClicked: {
                            historyTab.isPlaying = false
                            historyTab.replayFrame = (historyTab.replayFrame + 19) % 20
                        }
                        background: Rectangle { radius: 6; color: Theme.bgCard; border.color: Theme.borderStrong }
                        contentItem: Text { text: "<"; color: Theme.textPrimary; font.bold: true; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    }

                    Slider {
                        id: frameSlider
                        Layout.fillWidth: true
                        from: 0
                        to: 19
                        stepSize: 1
                        value: historyTab.replayFrame
                        onMoved: {
                            historyTab.isPlaying = false
                            historyTab.replayFrame = Math.round(value)
                        }
                    }

                    Button {
                        id: nextFrmBtn
                        text: ">"
                        implicitWidth: 30; implicitHeight: 32
                        onClicked: {
                            historyTab.isPlaying = false
                            historyTab.replayFrame = (historyTab.replayFrame + 1) % 20
                        }
                        background: Rectangle { radius: 6; color: Theme.bgCard; border.color: Theme.borderStrong }
                        contentItem: Text { text: ">"; color: Theme.textPrimary; font.bold: true; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    }

                    Button {
                        id: speedBtn
                        text: historyTab.playbackSpeed === 1.0 ? "1.0x" : "0.5x"
                        implicitHeight: 32
                        leftPadding: 10; rightPadding: 10
                        onClicked: historyTab.playbackSpeed = (historyTab.playbackSpeed === 1.0) ? 0.5 : 1.0

                        background: Rectangle { radius: 6; color: Theme.bgCard; border.color: Theme.borderStrong }
                        contentItem: Text { text: speedBtn.text; color: Theme.textPrimary; font.pixelSize: 11; font.bold: true }
                    }
                }
            }
        }
    }
}