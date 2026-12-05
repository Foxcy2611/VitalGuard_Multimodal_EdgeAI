import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import VitalGuard 1.0

RowLayout {
    id: visionTab
    spacing: 14

    required property bool  personDetected
    required property bool  fallDetected
    required property real  fallProb
    required property real  fallLogit
    required property real  fps
    required property real  torsoAngle
    required property real  hipVelocity
    required property var   bbox
    required property var   keypoints
    required property var   probHistory

    signal resetAlertClicked()

    // ==================== CỘT TRÁI: KHUNG VIDEO & SKELETON (65%) ====================
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 65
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
                    text: "LUỒNG THỊ GIÁC THỜI GIAN THỰC & KHUNG XƯƠNG COCO-17"
                    color: Theme.textPrimary
                    font.pixelSize: 13
                    font.bold: true
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: "Cửa sổ trượt: 20 frames (38 đặc trưng)"
                    color: Theme.textMuted
                    font.pixelSize: 12
                }
            }

            SkeletonCanvas {
                Layout.fillWidth: true
                Layout.fillHeight: true
                personDetected: visionTab.personDetected
                fallDetected:   visionTab.fallDetected
                fallProb:       visionTab.fallProb
                fps:            visionTab.fps
                bbox:           visionTab.bbox
                keypoints:      visionTab.keypoints
            }
        }
    }

    // ==================== CỘT PHẢI: CHỈ SỐ ĐỘNG HỌC & BIỂU ĐỒ (35%) ====================
    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 35
        spacing: 14

        // Thẻ 1: Trạng thái cảnh báo & Nút Reset từ xa
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: alertCardCol.implicitHeight + 28
            radius: 12
            color: visionTab.fallDetected ? Theme.medicalRedSoft : Theme.bgCard
            border.color: visionTab.fallDetected ? Theme.medicalRed : Theme.borderSubtle
            border.width: visionTab.fallDetected ? 2 : 1

            ColumnLayout {
                id: alertCardCol
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "TRẠNG THÁI CHẨN ĐOÁN TÉ NGÃ"
                        color: visionTab.fallDetected ? Theme.medicalRed : Theme.textMuted
                        font.pixelSize: 12
                        font.bold: true
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        height: 24
                        implicitWidth: badgeTxt.implicitWidth + 14
                        radius: 6
                        color: visionTab.fallDetected ? Theme.medicalRed : Theme.statusGreenSoft
                        Text {
                            id: badgeTxt
                            anchors.centerIn: parent
                            text: visionTab.fallDetected ? "KHẨN CẤP" : "AN TOÀN"
                            color: visionTab.fallDetected ? "#FFFFFF" : Theme.statusGreen
                            font.pixelSize: 11
                            font.bold: true
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Text {
                        text: (visionTab.fallProb * 100).toFixed(1) + "%"
                        color: visionTab.fallDetected ? Theme.medicalRed : Theme.textPrimary
                        font.pixelSize: 34
                        font.bold: true
                    }

                    ColumnLayout {
                        spacing: 2
                        Text {
                            text: "Xác suất Fall-LSTM (Ngưỡng: 80.0%)"
                            color: Theme.textSecondary
                            font.pixelSize: 12
                        }
                        Text {
                            text: "Raw Logit: " + visionTab.fallLogit.toFixed(3) + "  |  Hysteresis: 3/15 frames"
                            color: Theme.textMuted
                            font.pixelSize: 11
                        }
                    }
                }

                Button {
                    id: ackBtn
                    Layout.fillWidth: true
                    implicitHeight: 38
                    enabled: visionTab.fallDetected
                    text: visionTab.fallDetected
                          ? "XÁC NHẬN & RESET CẢNH BÁO (Gửi MQTT)"
                          : "Hệ thống đang hoạt động bình thường"
                    onClicked: visionTab.resetAlertClicked()

                    background: Rectangle {
                        radius: 8
                        color: visionTab.fallDetected ? Theme.medicalRed : Theme.bgCardAlt
                        border.color: visionTab.fallDetected ? Theme.medicalRedDark : Theme.borderSubtle
                        border.width: 1
                    }
                    contentItem: Text {
                        text: ackBtn.text
                        color: visionTab.fallDetected ? "#FFFFFF" : Theme.textMuted
                        font.pixelSize: 12
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
        }

        // Thẻ 2: 4 Chỉ số đặc trưng động học & hiệu năng
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: metricsGrid.implicitHeight + 28
            radius: 12
            color: Theme.bgCard
            border.color: Theme.borderSubtle
            border.width: 1

            GridLayout {
                id: metricsGrid
                anchors.fill: parent
                anchors.margins: 14
                columns: 2
                rowSpacing: 10
                columnSpacing: 10

                Repeater {
                    model: [
                        { title: "Góc nghiêng thân (θ)", val: (visionTab.torsoAngle * 90).toFixed(1) + "°", sub: "Chuẩn hóa: " + visionTab.torsoAngle.toFixed(2) },
                        { title: "Vận tốc rơi hông (dy)", val: visionTab.hipVelocity.toFixed(3), sub: "Đơn vị: h_bbox / frame" },
                        { title: "Tốc độ suy luận NPU", val: visionTab.fps.toFixed(1) + " FPS", sub: "Mục tiêu: 25 - 30 FPS" },
                        { title: "Đối tượng theo dõi", val: visionTab.personDetected ? "1 Bệnh nhân" : "Trống", sub: "Bộ lọc: Largest BBox" }
                    ]
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 68
                        radius: 8
                        color: Theme.bgCardAlt
                        border.color: Theme.borderSubtle
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 2
                            Text {
                                text: modelData.title
                                color: Theme.textMuted
                                font.pixelSize: 11
                            }
                            Text {
                                text: modelData.val
                                color: Theme.textPrimary
                                font.pixelSize: 16
                                font.bold: true
                            }
                            Text {
                                text: modelData.sub
                                color: Theme.textMuted
                                font.pixelSize: 10
                            }
                        }
                    }
                }
            }
        }

        // Thẻ 3: Biểu đồ sóng xác suất fall_prob
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 12
            color: Theme.bgCard
            border.color: Theme.borderSubtle
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "DIỄN BIẾN XÁC SUẤT TÉ NGÃ (60 MẪU GẦN NHẤT)"
                        color: Theme.textPrimary
                        font.pixelSize: 12
                        font.bold: true
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "Ngưỡng: 0.80"
                        color: Theme.medicalRed
                        font.pixelSize: 11
                        font.bold: true
                    }
                }

                ProbChartCanvas {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    history: visionTab.probHistory
                    threshold: 0.80
                }
            }
        }
    }
}