import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import VitalGuard 1.0

RowLayout {
    id: audioTab
    spacing: 14

    required property bool   audioDistress
    required property string kwsLabel
    required property real   rmsDb
    required property var    audioSamples
    required property var    kwsScores
    required property int    heartRate
    required property int    spo2
    required property real   bodyTemp
    required property int    respRate
    required property var    hrHistory

    signal toggleAudioDistress()

    // ==================== CỘT TRÁI: SÓNG ÂM THANH & PHÂN LOẠI KWS (56%) ====================
    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 56
        spacing: 14

        // Thẻ 1: Luồng sóng âm thanh thời gian thực ESP32-S3
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: 54
            radius: 12
            color: Theme.bgCard
            border.color: Theme.borderSubtle
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "LUỒNG ÂM THANH HÔ HẤP & CẦU CỨU (ESP32-S3)"
                        color: Theme.textPrimary
                        font.pixelSize: 13
                        font.bold: true
                    }
                    Item { Layout.fillWidth: true }

                    Button {
                        id: simAudioBtn
                        text: audioTab.audioDistress ? "Dừng Giả lập Âm thanh" : "Test Giả lập Tiếng Cầu cứu"
                        implicitHeight: 30
                        leftPadding: 12; rightPadding: 12
                        onClicked: audioTab.toggleAudioDistress()

                        background: Rectangle {
                            radius: 6
                            color: audioTab.audioDistress ? Theme.medicalRed : Theme.accentInfoSoft
                            border.color: audioTab.audioDistress ? Theme.medicalRed : Theme.accentInfo
                        }
                        contentItem: Text {
                            text: simAudioBtn.text
                            color: audioTab.audioDistress ? "#FFFFFF" : Theme.accentInfo
                            font.pixelSize: 11
                            font.bold: true
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }

                WaveformCanvas {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    samples:  audioTab.audioSamples
                    distress: audioTab.audioDistress
                    rmsDb:    audioTab.rmsDb
                }
            }
        }

        // Thẻ 2: Phân phối xác suất mô hình Keyword Spotting & Acoustic Event
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: 46
            radius: 12
            color: Theme.bgCard
            border.color: Theme.borderSubtle
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "PHÂN TÍCH PHỔ MEL-SPECTROGRAM & TỪ KHÓA KHẨN CẤP (TINYML)"
                        color: Theme.textPrimary
                        font.pixelSize: 12
                        font.bold: true
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "Kết luận: " + audioTab.kwsLabel
                        color: audioTab.audioDistress ? Theme.medicalRed : Theme.statusGreen
                        font.pixelSize: 12
                        font.bold: true
                    }
                }

                Repeater {
                    model: audioTab.kwsScores
                    delegate: ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: modelData.name
                                color: Theme.textSecondary
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: (modelData.prob * 100).toFixed(1) + "%"
                                color: modelData.alert ? Theme.medicalRed : Theme.textPrimary
                                font.pixelSize: 12
                                font.bold: true
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 10
                            radius: 5
                            color: Theme.bgCardAlt
                            border.color: Theme.borderSubtle

                            Rectangle {
                                width: Math.max(6, parent.width * Math.min(1.0, modelData.prob))
                                height: parent.height
                                radius: 5
                                color: modelData.alert ? Theme.medicalRed : (modelData.safe ? Theme.statusGreen : Theme.accentInfo)
                            }
                        }
                    }
                }

                Item { Layout.fillHeight: true }
            }
        }
    }

    // ==================== CỘT PHẢI: CHỈ SỐ SINH HIỆU & BIỂU ĐỒ NHỊP TIM (44%) ====================
    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 44
        spacing: 14

        // Thẻ 1: Lưới 4 chỉ số sinh hiệu lâm sàng
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: vitalsGrid.implicitHeight + 32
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
                    Text {
                        text: "CHỈ SỐ SINH HIỆU ĐA CẢM BIẾN"
                        color: Theme.textPrimary
                        font.pixelSize: 13
                        font.bold: true
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "MAX30102 • MLX90614"
                        color: Theme.textMuted
                        font.pixelSize: 11
                    }
                }

                GridLayout {
                    id: vitalsGrid
                    Layout.fillWidth: true
                    columns: 2
                    rowSpacing: 12
                    columnSpacing: 12

                    Repeater {
                        model: [
                            {
                                title: "Nhịp tim (Heart Rate)",
                                val: audioTab.heartRate + " bpm",
                                range: "Ngưỡng chuẩn: 60 – 100 bpm",
                                warn: audioTab.heartRate > 110 || audioTab.heartRate < 55
                            },
                            {
                                title: "Bão hòa Oxy máu (SpO2)",
                                val: audioTab.spo2 + "%",
                                range: "Ngưỡng chuẩn: 95 – 100%",
                                warn: audioTab.spo2 < 94
                            },
                            {
                                title: "Thân nhiệt (Body Temp)",
                                val: audioTab.bodyTemp.toFixed(1) + " °C",
                                range: "Ngưỡng chuẩn: 36.1 – 37.5 °C",
                                warn: audioTab.bodyTemp > 37.8
                            },
                            {
                                title: "Tần số Hô hấp (Resp Rate)",
                                val: audioTab.respRate + " lần/phút",
                                range: "Ngưỡng chuẩn: 12 – 20 lần/phút",
                                warn: audioTab.respRate > 24
                            }
                        ]
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            height: 92
                            radius: 10
                            color: modelData.warn ? Theme.medicalRedSoft : Theme.bgCardAlt
                            border.color: modelData.warn ? Theme.medicalRed : Theme.borderSubtle
                            border.width: modelData.warn ? 1.5 : 1

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 4

                                Text {
                                    text: modelData.title
                                    color: Theme.textMuted
                                    font.pixelSize: 11
                                }
                                Text {
                                    text: modelData.val
                                    color: modelData.warn ? Theme.medicalRed : Theme.textPrimary
                                    font.pixelSize: 22
                                    font.bold: true
                                }
                                Text {
                                    text: modelData.range
                                    color: modelData.warn ? Theme.medicalRed : Theme.statusGreen
                                    font.pixelSize: 10
                                    font.weight: Font.Medium
                                }
                            }
                        }
                    }
                }
            }
        }

        // Thẻ 2: Biểu đồ biến thiên nhịp tim theo thời gian thực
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
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "DIỄN BIẾN NHỊP TIM (40 MẪU GẦN NHẤT)"
                        color: Theme.textPrimary
                        font.pixelSize: 12
                        font.bold: true
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "Dải hiển thị: 50 – 140 bpm"
                        color: Theme.textMuted
                        font.pixelSize: 11
                    }
                }

                Canvas {
                    id: hrCanvas
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    property var series: audioTab.hrHistory
                    onSeriesChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()

                    Connections {
                        target: Theme
                        function onDarkModeChanged() { hrCanvas.requestPaint() }
                    }

                    onPaint: {
                        var ctx = getContext("2d")
                        var w = width
                        var h = height
                        var padL = 34
                        var padR = 12
                        var padT = 12
                        var padB = 20
                        var plotW = Math.max(10, w - padL - padR)
                        var plotH = Math.max(10, h - padT - padB)

                        ctx.clearRect(0, 0, w, h)

                        ctx.font = "10px sans-serif"
                        ctx.fillStyle = Theme.textMuted
                        var marks = [140, 110, 80, 50]
                        for (var i = 0; i < marks.length; ++i) {
                            var bpm = marks[i]
                            var ratio = (bpm - 50) / 90.0
                            var y = padT + plotH * (1.0 - ratio)
                            ctx.fillText(bpm.toString(), 2, y + 3)

                            ctx.beginPath()
                            ctx.strokeStyle = (bpm === 110) ? Theme.medicalRedBdr : Theme.borderSubtle
                            ctx.lineWidth = 1
                            ctx.moveTo(padL, y)
                            ctx.lineTo(padL + plotW, y)
                            ctx.stroke()
                        }

                        var pts = hrCanvas.series
                        if (!pts || pts.length < 2) {
                            return
                        }

                        var stepX = plotW / Math.max(1, pts.length - 1)
                        ctx.beginPath()
                        for (var j = 0; j < pts.length; ++j) {
                            var norm = Math.max(0.0, Math.min(1.0, (pts[j] - 50) / 90.0))
                            var px = padL + j * stepX
                            var py = padT + plotH * (1.0 - norm)
                            if (j === 0) ctx.moveTo(px, py)
                            else ctx.lineTo(px, py)
                        }
                        ctx.strokeStyle = Theme.accentInfo
                        ctx.lineWidth = 2.5
                        ctx.stroke()
                    }
                }
            }
        }
    }
}