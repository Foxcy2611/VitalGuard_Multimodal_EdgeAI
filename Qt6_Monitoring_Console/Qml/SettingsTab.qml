import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import VitalGuard 1.0

RowLayout {
    id: settingsTab
    spacing: 14

    property real fallThresh:    0.80
    property real recoverThresh: 0.30
    property int  confirmStreak: 3
    property int  recoverStreak: 15
    property bool sirenEnabled:  true
    property int  sirenVolume:   85

    signal applySettingsRequested(string summary)

    // ==================== CỘT TRÁI: KẾT NỐI MQTT, CAMERA & BÁO ĐỘNG (48%) ====================
    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 48
        spacing: 14

        // Thẻ 1: Cấu hình MQTT Broker & Luồng RTSP
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: netCol.implicitHeight + 32
            radius: 12
            color: Theme.bgCard
            border.color: Theme.borderSubtle
            border.width: 1

            ColumnLayout {
                id: netCol
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10

                Text {
                    text: "KẾT NỐI TRUYỀN THÔNG MQTT & CAMERA BIÊN"
                    color: Theme.medicalRed
                    font.pixelSize: 13
                    font.bold: true
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    rowSpacing: 10
                    columnSpacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text { text: "Địa chỉ IP MQTT Broker"; color: Theme.textMuted; font.pixelSize: 11 }
                        TextField {
                            id: brokerIpField
                            Layout.fillWidth: true
                            implicitHeight: 36
                            text: "127.0.0.1"
                            color: Theme.textPrimary
                            font.pixelSize: 12
                            leftPadding: 10
                            background: Rectangle { radius: 8; color: Theme.bgCardAlt; border.color: Theme.borderStrong }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text { text: "Cổng (Port)"; color: Theme.textMuted; font.pixelSize: 11 }
                        TextField {
                            id: brokerPortField
                            Layout.fillWidth: true
                            implicitHeight: 36
                            text: "1883"
                            color: Theme.textPrimary
                            font.pixelSize: 12
                            leftPadding: 10
                            background: Rectangle { radius: 8; color: Theme.bgCardAlt; border.color: Theme.borderStrong }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text { text: "Topic Vision Telemetry"; color: Theme.textMuted; font.pixelSize: 11 }
                        TextField {
                            Layout.fillWidth: true
                            implicitHeight: 36
                            text: "vitalguard/vision/telemetry"
                            color: Theme.textPrimary
                            font.pixelSize: 12
                            leftPadding: 10
                            background: Rectangle { radius: 8; color: Theme.bgCardAlt; border.color: Theme.borderStrong }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text { text: "Topic Audio & Vitals"; color: Theme.textMuted; font.pixelSize: 11 }
                        TextField {
                            Layout.fillWidth: true
                            implicitHeight: 36
                            text: "vitalguard/audio/telemetry"
                            color: Theme.textPrimary
                            font.pixelSize: 12
                            leftPadding: 10
                            background: Rectangle { radius: 8; color: Theme.bgCardAlt; border.color: Theme.borderStrong }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Text { text: "Đường dẫn luồng Video RTSP (Luckfox SC3336)"; color: Theme.textMuted; font.pixelSize: 11 }
                    TextField {
                        id: rtspField
                        Layout.fillWidth: true
                        implicitHeight: 36
                        text: "rtsp://192.168.137.2:8554/live/0"
                        color: Theme.textPrimary
                        font.pixelSize: 12
                        leftPadding: 10
                        background: Rectangle { radius: 8; color: Theme.bgCardAlt; border.color: Theme.borderStrong }
                    }
                }
            }
        }

        // Thẻ 2: Cài đặt Âm thanh Báo động & Giao diện Lâm sàng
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
                spacing: 12

                Text {
                    text: "CẤU HÌNH CẢNH BÁO ÂM THANH & HIỂN THỊ"
                    color: Theme.textPrimary
                    font.pixelSize: 13
                    font.bold: true
                }

                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        spacing: 2
                        Text { text: "Kích hoạt còi báo động tại Trạm trực"; color: Theme.textPrimary; font.pixelSize: 12; font.bold: true }
                        Text { text: "Phát tín hiệu âm thanh khi xác nhận té ngã hoặc từ khóa khẩn cấp"; color: Theme.textMuted; font.pixelSize: 11 }
                    }
                    Item { Layout.fillWidth: true }
                    Switch {
                        checked: settingsTab.sirenEnabled
                        onToggled: settingsTab.sirenEnabled = checked
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    Text { text: "Âm lượng còi:"; color: Theme.textSecondary; font.pixelSize: 12 }
                    Slider {
                        Layout.fillWidth: true
                        from: 0; to: 100; stepSize: 5
                        value: settingsTab.sirenVolume
                        onMoved: settingsTab.sirenVolume = Math.round(value)
                    }
                    Text {
                        text: settingsTab.sirenVolume + "%"
                        color: Theme.textPrimary
                        font.pixelSize: 12
                        font.bold: true
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.borderSubtle }

                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        spacing: 2
                        Text { text: "Chế độ màu Giao diện Trạm giám sát"; color: Theme.textPrimary; font.pixelSize: 12; font.bold: true }
                        Text { text: "Chuyển đổi nhanh giữa Đỏ-Trắng Y tế và Chế độ Tối ban đêm"; color: Theme.textMuted; font.pixelSize: 11 }
                    }
                    Item { Layout.fillWidth: true }
                    Button {
                        id: swThemeBtn
                        text: Theme.darkMode ? "Đang dùng: Dark Mode" : "Đang dùng: Đỏ-Trắng Y tế"
                        implicitHeight: 34
                        leftPadding: 14; rightPadding: 14
                        onClicked: Theme.toggle()
                        background: Rectangle { radius: 8; color: Theme.medicalRedSoft; border.color: Theme.medicalRed }
                        contentItem: Text { text: swThemeBtn.text; color: Theme.medicalRed; font.pixelSize: 11; font.bold: true }
                    }
                }

                Item { Layout.fillHeight: true }
            }
        }
    }

    // ==================== CỘT PHẢI: HIỆU CHUẨN THUẬT TOÁN AI & HYSTERESIS (52%) ====================
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 52
        radius: 12
        color: Theme.bgCard
        border.color: Theme.borderSubtle
        border.width: 1

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "THAM SỐ SUY LUẬN FALL-LSTM & BỘ LỌC TRỄ (HYSTERESIS)"
                    color: Theme.medicalRed
                    font.pixelSize: 13
                    font.bold: true
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: "Đồng bộ 2 chiều qua MQTT"
                    color: Theme.textMuted
                    font.pixelSize: 11
                }
            }

            // Thanh trực quan hóa 3 vùng ngưỡng Hysteresis
            Rectangle {
                Layout.fillWidth: true
                height: 62
                radius: 10
                color: Theme.bgCardAlt
                border.color: Theme.borderSubtle

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Vùng An toàn (< " + settingsTab.recoverThresh.toFixed(2) + ")"; color: Theme.statusGreen; font.pixelSize: 11; font.bold: true }
                        Item { Layout.fillWidth: true }
                        Text { text: "Vùng Đệm Giữ Trạng Thái"; color: Theme.statusAmber; font.pixelSize: 11; font.bold: true }
                        Item { Layout.fillWidth: true }
                        Text { text: "Vùng Kích hoạt (≥ " + settingsTab.fallThresh.toFixed(2) + ")"; color: Theme.medicalRed; font.pixelSize: 11; font.bold: true }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 12
                        radius: 6
                        color: Theme.statusAmberSoft
                        clip: true

                        Rectangle {
                            anchors.left: parent.left
                            width: parent.width * settingsTab.recoverThresh
                            height: parent.height
                            color: Theme.statusGreen
                        }
                        Rectangle {
                            anchors.right: parent.right
                            width: parent.width * (1.0 - settingsTab.fallThresh)
                            height: parent.height
                            color: Theme.medicalRed
                        }
                    }
                }
            }

            // 4 Thanh trượt điều chỉnh tham số lõi
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12

                // 1. Ngưỡng kích hoạt té ngã
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Ngưỡng xác suất kích hoạt cảnh báo (FALL_PROB_THRESH)"; color: Theme.textPrimary; font.pixelSize: 12; font.bold: true }
                        Item { Layout.fillWidth: true }
                        Text { text: settingsTab.fallThresh.toFixed(2); color: Theme.medicalRed; font.pixelSize: 13; font.bold: true }
                    }
                    Slider {
                        Layout.fillWidth: true
                        from: 0.55; to: 0.95; stepSize: 0.05
                        value: settingsTab.fallThresh
                        onMoved: settingsTab.fallThresh = Math.round(value * 100) / 100
                    }
                }

                // 2. Ngưỡng phục hồi trạng thái
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Ngưỡng giải phóng cảnh báo (FALL_RECOVER_THRESH)"; color: Theme.textPrimary; font.pixelSize: 12; font.bold: true }
                        Item { Layout.fillWidth: true }
                        Text { text: settingsTab.recoverThresh.toFixed(2); color: Theme.statusGreen; font.pixelSize: 13; font.bold: true }
                    }
                    Slider {
                        Layout.fillWidth: true
                        from: 0.10; to: 0.50; stepSize: 0.05
                        value: settingsTab.recoverThresh
                        onMoved: settingsTab.recoverThresh = Math.round(value * 100) / 100
                    }
                }

                // 3. Số cửa sổ xác nhận ngã liên tiếp
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Số cửa sổ xác nhận liên tiếp (FALL_CONFIRM_COUNT)"; color: Theme.textPrimary; font.pixelSize: 12; font.bold: true }
                        Item { Layout.fillWidth: true }
                        Text { text: settingsTab.confirmStreak + " frames"; color: Theme.textPrimary; font.pixelSize: 13; font.bold: true }
                    }
                    Slider {
                        Layout.fillWidth: true
                        from: 1; to: 8; stepSize: 1
                        value: settingsTab.confirmStreak
                        onMoved: settingsTab.confirmStreak = Math.round(value)
                    }
                }

                // 4. Số cửa sổ phục hồi
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Số cửa sổ ổn định để tắt cảnh báo (RECOVER_CONFIRM_COUNT)"; color: Theme.textPrimary; font.pixelSize: 12; font.bold: true }
                        Item { Layout.fillWidth: true }
                        Text { text: settingsTab.recoverStreak + " frames"; color: Theme.textPrimary; font.pixelSize: 13; font.bold: true }
                    }
                    Slider {
                        Layout.fillWidth: true
                        from: 5; to: 30; stepSize: 1
                        value: settingsTab.recoverStreak
                        onMoved: settingsTab.recoverStreak = Math.round(value)
                    }
                }
            }

            Item { Layout.fillHeight: true }

            // Hàng nút hành động
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Button {
                    id: resetDefBtn
                    text: "Khôi phục Mặc định"
                    implicitHeight: 40
                    leftPadding: 16; rightPadding: 16
                    onClicked: {
                        settingsTab.fallThresh    = 0.80
                        settingsTab.recoverThresh = 0.30
                        settingsTab.confirmStreak = 3
                        settingsTab.recoverStreak = 15
                        settingsTab.sirenEnabled  = true
                        settingsTab.sirenVolume   = 85
                        settingsTab.applySettingsRequested("Đã khôi phục tham số mặc định (Thresh=0.80, Recover=0.30).")
                    }
                    background: Rectangle { radius: 8; color: Theme.bgCardAlt; border.color: Theme.borderStrong }
                    contentItem: Text { text: resetDefBtn.text; color: Theme.textPrimary; font.pixelSize: 12; font.bold: true }
                }

                Button {
                    id: applyCfgBtn
                    Layout.fillWidth: true
                    implicitHeight: 40
                    text: "LƯU & GỬI CẤU HÌNH XUỐNG LUCKFOX / ESP32 (MQTT)"
                    onClicked: {
                        var msg = "Cập nhật cấu hình [Broker=" + brokerIpField.text + ":" + brokerPortField.text
                                + " | Thresh=" + settingsTab.fallThresh.toFixed(2)
                                + " | Confirm=" + settingsTab.confirmStreak + "f]"
                        settingsTab.applySettingsRequested(msg)
                    }
                    background: Rectangle { radius: 8; color: Theme.medicalRed }
                    contentItem: Text {
                        text: applyCfgBtn.text
                        color: "#FFFFFF"
                        font.pixelSize: 12
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
        }
    }
}