import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import VitalGuard 1.0

ColumnLayout {
    id: overviewTab
    spacing: 14

    required property bool      fallDetected
    required property bool      audioDistress
    required property string    kwsLabel
    required property int       heartRate
    required property int       spo2
    required property real      fallProb
    required property real      fps
    required property ListModel eventModel

    signal openVisionTab()
    signal openAudioTab()
    signal clearLogsClicked()

    // ==================== HÀNG TRÊN: 3 THẺ GIÁM SÁT ĐA PHƯƠNG THỨC ====================
    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 215
        Layout.maximumHeight: 225
        spacing: 14

        // Thẻ 1: Phân hệ Thị giác (Luckfox RV1106)
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 12
            color: overviewTab.fallDetected ? Theme.medicalRedSoft : Theme.bgCard
            border.color: overviewTab.fallDetected ? Theme.medicalRed : Theme.borderSubtle
            border.width: overviewTab.fallDetected ? 2 : 1

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "1. THỊ GIÁC BIÊN (LUCKFOX RV1106)"
                        color: Theme.medicalRed
                        font.pixelSize: 12
                        font.bold: true
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: overviewTab.fps.toFixed(1) + " FPS"
                        color: Theme.statusGreen
                        font.pixelSize: 12
                        font.bold: true
                    }
                }

                Text {
                    text: overviewTab.fallDetected ? "PHÁT HIỆN TÉ NGÃ!" : "Tư thế Bệnh nhân Ổn định"
                    color: overviewTab.fallDetected ? Theme.medicalRed : Theme.textPrimary
                    font.pixelSize: 20
                    font.bold: true
                }

                Text {
                    text: "Mô hình: YOLOv8n-Pose + Fall-LSTM (INT8)\nXác suất hiện tại: " + (overviewTab.fallProb * 100).toFixed(1) + "%"
                    color: Theme.textSecondary
                    font.pixelSize: 12
                    lineHeight: 1.35
                }

                Item { Layout.fillHeight: true }

                Button {
                    id: detailBtn
                    Layout.fillWidth: true
                    implicitHeight: 34
                    text: "Mở màn hình Phân tích Khung xương ->"
                    onClicked: overviewTab.openVisionTab()

                    background: Rectangle { radius: 8; color: Theme.medicalRed }
                    contentItem: Text {
                        text: detailBtn.text
                        color: "#FFFFFF"
                        font.pixelSize: 12
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
        }

        // Thẻ 2: Phân hệ Âm thanh & Sinh hiệu (ESP32-S3)
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 12
            color: overviewTab.audioDistress ? Theme.medicalRedSoft : Theme.bgCard
            border.color: overviewTab.audioDistress ? Theme.medicalRed : Theme.borderSubtle
            border.width: overviewTab.audioDistress ? 2 : 1

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "2. ÂM THANH & SINH HIỆU (ESP32-S3)"
                        color: Theme.accentInfo
                        font.pixelSize: 12
                        font.bold: true
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "16 kHz / INMP441"
                        color: Theme.textMuted
                        font.pixelSize: 11
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Rectangle {
                        Layout.fillWidth: true
                        height: 56; radius: 8
                        color: Theme.bgCardAlt
                        border.color: Theme.borderSubtle
                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 2
                            Text { text: "Nhận diện Âm thanh"; color: Theme.textMuted; font.pixelSize: 10; Layout.alignment: Qt.AlignHCenter }
                            Text {
                                text: overviewTab.kwsLabel
                                color: overviewTab.audioDistress ? Theme.medicalRed : Theme.statusGreen
                                font.pixelSize: 13
                                font.bold: true
                                Layout.alignment: Qt.AlignHCenter
                            }
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 56; radius: 8
                        color: Theme.bgCardAlt
                        border.color: Theme.borderSubtle
                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 2
                            Text { text: "Nhịp tim / SpO2"; color: Theme.textMuted; font.pixelSize: 10; Layout.alignment: Qt.AlignHCenter }
                            Text {
                                text: overviewTab.heartRate + " bpm | " + overviewTab.spo2 + "%"
                                color: Theme.textPrimary
                                font.pixelSize: 13
                                font.bold: true
                                Layout.alignment: Qt.AlignHCenter
                            }
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                Button {
                    id: audioDetailBtn
                    Layout.fillWidth: true
                    implicitHeight: 34
                    text: "Mở màn hình Sóng âm & Sinh hiệu ->"
                    onClicked: overviewTab.openAudioTab()

                    background: Rectangle {
                        radius: 8
                        color: Theme.accentInfoSoft
                        border.color: Theme.accentInfo
                    }
                    contentItem: Text {
                        text: audioDetailBtn.text
                        color: Theme.accentInfo
                        font.pixelSize: 12
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
        }

        // Thẻ 3: Tài nguyên & Độ trễ Truyền thông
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

                Text {
                    text: "3. KIẾN TRÚC & ĐỘ TRỄ MẠNG"
                    color: Theme.textMuted
                    font.pixelSize: 12
                    font.bold: true
                }

                Text {
                    text: "Đồng bộ Thời gian Thực"
                    color: Theme.textPrimary
                    font.pixelSize: 18
                    font.bold: true
                }

                ColumnLayout {
                    spacing: 5
                    Text { text: "• Chu kỳ Telemetry: 10 Hz (100 ms/gói)"; color: Theme.textSecondary; font.pixelSize: 12 }
                    Text { text: "• Ngắt khẩn cấp: < 35 ms khi chốt té ngã"; color: Theme.textSecondary; font.pixelSize: 12 }
                    Text { text: "• Đồng bộ đồng hồ: PC Host Timestamp"; color: Theme.textSecondary; font.pixelSize: 12 }
                    Text { text: "• RAM sử dụng trên RV1106: ~118 / 256 MB"; color: Theme.textSecondary; font.pixelSize: 12 }
                }

                Item { Layout.fillHeight: true }
            }
        }
    }

    // ==================== HÀNG DƯỚI: NHẬT KÝ SỰ KIỆN Y TẾ ====================
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 220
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
                    text: "NHẬT KÝ SỰ KIỆN & CẢNH BÁO HỆ THỐNG"
                    color: Theme.textPrimary
                    font.pixelSize: 13
                    font.bold: true
                }
                Item { Layout.fillWidth: true }
                Button {
                    id: clearBtn
                    text: "Xóa nhật ký"
                    implicitHeight: 28
                    leftPadding: 12; rightPadding: 12
                    onClicked: overviewTab.clearLogsClicked()
                    background: Rectangle { radius: 6; color: Theme.bgCardAlt; border.color: Theme.borderSubtle }
                    contentItem: Text { text: clearBtn.text; color: Theme.textSecondary; font.pixelSize: 11 }
                }
            }

            ListView {
                id: logList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: overviewTab.eventModel

                delegate: Rectangle {
                    width: logList.width
                    height: 38
                    radius: 8
                    color: model.severity === "CRITICAL" ? Theme.medicalRedSoft : Theme.bgCardAlt
                    border.color: model.severity === "CRITICAL" ? Theme.medicalRedBdr : Theme.borderSubtle
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 12

                        Text { text: model.time; color: Theme.textMuted; font.pixelSize: 12; font.family: "monospace" }

                        Rectangle {
                            height: 20
                            implicitWidth: sevText.implicitWidth + 12
                            radius: 4
                            color: model.severity === "CRITICAL" ? Theme.medicalRed : Theme.statusGreen
                            Text {
                                id: sevText
                                anchors.centerIn: parent
                                text: model.severity
                                color: "#FFFFFF"
                                font.pixelSize: 10
                                font.bold: true
                            }
                        }

                        Text { text: "[" + model.source + "]"; color: Theme.textPrimary; font.pixelSize: 12; font.bold: true }

                        Text {
                            Layout.fillWidth: true
                            text: model.message
                            color: Theme.textSecondary
                            font.pixelSize: 12
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}