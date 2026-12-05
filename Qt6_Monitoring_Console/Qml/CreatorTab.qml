import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import VitalGuard 1.0

RowLayout {
    id: creatorTab
    spacing: 14

    // ==================== CỘT TRÁI: HỒ SƠ TÁC GIẢ & PTIT (40%) ====================
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 40
        radius: 12
        color: Theme.bgCard
        border.color: Theme.borderSubtle
        border.width: 1
        clip: true

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // 1. Dải Banner PTIT phía trên cùng của thẻ
            Rectangle {
                Layout.fillWidth: true
                height: 118
                color: Theme.medicalRedSoft

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Theme.medicalRedBdr
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 20
                    anchors.rightMargin: 20
                    anchors.bottomMargin: 22
                    spacing: 14

                    Rectangle {
                        width: 56; height: 56; radius: 12
                        color: "#FFFFFF"
                        border.color: Theme.medicalRed
                        border.width: 1.5
                        clip: true

                        Image {
                            id: ptitCreatorLogo
                            anchors.fill: parent
                            anchors.margins: 4
                            source: "qrc:/Assets/Logo.jpg"
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            mipmap: true
                            onStatusChanged: {
                                if (status === Image.Error && source.toString().indexOf("qrc:") === 0) {
                                    source = "file:Assets/Logo.jpg"
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: ptitCreatorLogo.status !== Image.Ready
                            text: "PTIT"
                            color: "#DC2626"
                            font.pixelSize: 15
                            font.bold: true
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        Text {
                            Layout.fillWidth: true
                            text: "HỌC VIỆN CÔNG NGHỆ BƯU CHÍNH VIỄN THÔNG"
                            color: Theme.medicalRed
                            font.pixelSize: 12
                            font.bold: true
                            wrapMode: Text.WordWrap
                        }
                        Text {
                            Layout.fillWidth: true
                            text: "Khoa Viễn thông 1 • Ngành Kỹ thuật Điện tử Viễn thông"
                            color: Theme.textSecondary
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                        }
                    }
                }
            }

            // 2. Khung Avatar Tác giả dạng thẻ chân dung (136x154 px - Authors.jpg)
            Item {
                Layout.fillWidth: true
                height: 124

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: -34
                    width: 136; height: 154; radius: 14
                    color: Theme.bgCard
                    border.color: Theme.medicalRed
                    border.width: 2.5

                    Image {
                        id: authorAvatar
                        anchors.fill: parent
                        anchors.margins: 4
                        source: "qrc:/Assets/Authors.jpg"
                        fillMode: Image.PreserveAspectCrop
                        smooth: true
                        mipmap: true
                        onStatusChanged: {
                            if (status === Image.Error && source.toString().indexOf("qrc:") === 0) {
                                source = "file:Assets/Authors.jpg"
                            }
                        }
                    }
                }
            }

            // 3. Nội dung định danh & vai trò chi tiết
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: 22
                Layout.rightMargin: 22
                Layout.bottomMargin: 18
                spacing: 12

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        Layout.fillWidth: true
                        text: "Nguyễn Ngọc Chiến"
                        color: Theme.textPrimary
                        font.pixelSize: 23
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                    }

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        height: 28
                        implicitWidth: idBadgeText.implicitWidth + 24
                        radius: 14
                        color: Theme.medicalRedSoft
                        border.color: Theme.medicalRedBdr

                        Text {
                            id: idBadgeText
                            anchors.centerIn: parent
                            text: "Mã SV: B23DCVT061  •  Kỹ sư Thiết kế Hệ thống"
                            color: Theme.medicalRed
                            font.pixelSize: 12
                            font.bold: true
                        }
                    }
                }

                // Cụm 6 thẻ chuyên môn xếp lưới 3x2 cân đối
                GridLayout {
                    Layout.fillWidth: true
                    columns: 3
                    rowSpacing: 8
                    columnSpacing: 8

                    Repeater {
                        model: [
                            "Edge AI & RKNN INT8",
                            "Rockchip RV1106",
                            "ESP32-S3 Firmware",
                            "Embedded C/C++17",
                            "Qt6 / QML Console",
                            "MQTT & TinyML"
                        ]
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            height: 28
                            radius: 6
                            color: Theme.bgCardAlt
                            border.color: Theme.borderStrong

                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                color: Theme.textSecondary
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: roleCol.implicitHeight + 24
                    radius: 10
                    color: Theme.bgCardAlt
                    border.color: Theme.borderSubtle

                    ColumnLayout {
                        id: roleCol
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 5

                        Text {
                            Layout.fillWidth: true
                            text: "PHẠM VI PHỤ TRÁCH TRONG DỰ ÁN"
                            color: Theme.medicalRed
                            font.pixelSize: 11
                            font.bold: true
                        }
                        Text {
                            Layout.fillWidth: true
                            text: "• Thiết kế kiến trúc Edge AI 2 giai đoạn (YOLOv8n-Pose & Fall-LSTM) lượng tử hóa INT8 trên NPU RV1106.\n• Lập trình firmware nhúng đa luồng C++17, tăng tốc RGA & giao thức truyền thông MQTT thời gian thực.\n• Xây dựng trạm giám sát y tế trung tâm Qt6 / QML."
                            color: Theme.textSecondary
                            font.pixelSize: 12
                            wrapMode: Text.WordWrap
                            lineHeight: 1.35
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                Text {
                    Layout.fillWidth: true
                    text: "VitalGuard Multimodal Edge AI • PTIT (2026)"
                    color: Theme.textMuted
                    font.pixelSize: 11
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }
    }

    // ==================== CỘT PHẢI: KIẾN TRÚC KỸ THUẬT & LỘ TRÌNH DỰ ÁN (60%) ====================
    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 60
        spacing: 14

        // Thẻ 1: Tổng quan đề tài & Sơ đồ luồng dữ liệu 4 tầng
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: topArchCol.implicitHeight + 32
            radius: 12
            color: Theme.bgCard
            border.color: Theme.borderSubtle
            border.width: 1

            ColumnLayout {
                id: topArchCol
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "KIẾN TRÚC HỆ THỐNG: VITALGUARD MULTIMODAL EDGE AI"
                        color: Theme.medicalRed
                        font.pixelSize: 13
                        font.bold: true
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        height: 22
                        implicitWidth: archTag.implicitWidth + 14
                        radius: 6
                        color: Theme.statusGreenSoft
                        Text {
                            id: archTag
                            anchors.centerIn: parent
                            text: "Privacy-First Edge Computing"
                            color: Theme.statusGreen
                            font.pixelSize: 11
                            font.bold: true
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: "Hệ thống giám sát an toàn bệnh nhân đa phương thức xử lý cục bộ tại biên, kết hợp nhận diện tư thế 17 khớp xương và phân tích âm thanh hô hấp/từ khóa cầu cứu theo thời gian thực — không truyền video thô lên đám mây."
                    color: Theme.textSecondary
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                    lineHeight: 1.35
                }

                // Sơ đồ luồng xử lý ngang 4 bước
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: [
                            { step: "BƯỚC 1 • THU THẬP", name: "SC3336 + INMP441", desc: "Ảnh MIPI & Audio 16kHz" },
                            { step: "BƯỚC 2 • SUY LUẬN NPU", name: "Pose + Fall-LSTM", desc: "INT8 RKNN • 27 FPS" },
                            { step: "BƯỚC 3 • TRUYỀN TIN", name: "MQTT Telemetry", desc: "JSON 10Hz • Ngắt <35ms" },
                            { step: "BƯỚC 4 • ĐIỀU PHỐI", name: "Qt6 Clinical Console", desc: "Hysteresis & Reset 2 chiều" }
                        ]
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            height: 64
                            radius: 8
                            color: Theme.bgCardAlt
                            border.color: index === 1 ? Theme.medicalRedBdr : Theme.borderSubtle

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 2
                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.step
                                    color: Theme.medicalRed
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.name
                                    color: Theme.textPrimary
                                    font.pixelSize: 12
                                    font.bold: true
                                    elide: Text.ElideRight
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.desc
                                    color: Theme.textMuted
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }
            }
        }

        // Thẻ 2: Lưới 2x2 Thông số kỹ thuật & Hiệu năng từng phân hệ
        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: 2
            rowSpacing: 12
            columnSpacing: 12

            Repeater {
                model: [
                    {
                        badge: "NODE 01 • EDGE VISION (RV1106)",
                        title: "Luckfox Pico Max — NPU 0.5 TOPS",
                        specs: [
                            "• Giai đoạn 1: YOLOv8n-Pose trích xuất 17 khớp COCO.",
                            "• Giai đoạn 2: Fall-LSTM cửa sổ 20 frame × 38 đặc trưng.",
                            "• Tiền xử lý RGA phần cứng, RAM chiếm dụng ~118/256 MB."
                        ]
                    },
                    {
                        badge: "NODE 02 • EDGE AUDIO (ESP32-S3)",
                        title: "Nhận diện Âm thanh & Sinh hiệu",
                        specs: [
                            "• Micro số I2S INMP441 lấy mẫu 16 kHz độ nhiễu thấp.",
                            "• Phân loại từ khóa khẩn cấp (KWS) & âm thanh ho/rên.",
                            "• Đồng bộ chỉ số nhịp tim, SpO2 qua gói tin nhẹ."
                        ]
                    },
                    {
                        badge: "NODE 03 • TELEMETRY & CHỐNG NHIỄU",
                        title: "Giao thức MQTT & Bộ lọc Hysteresis",
                        specs: [
                            "• Đóng gói JSON chuẩn hóa tọa độ [0..1] tần số 10 Hz.",
                            "• Chốt cảnh báo khi prob ≥ 0.80 trong 3 cửa sổ liên tiếp.",
                            "• Giải phóng cảnh báo khi prob < 0.30 trong 15 cửa sổ."
                        ]
                    },
                    {
                        badge: "NODE 04 • TRẠM GIÁM SÁT TRUNG TÂM",
                        title: "Qt6 / QML & C++17 Event-Driven",
                        specs: [
                            "• Client MQTT 3.1.1 trên QTcpSocket bất đồng bộ, tự reconnect.",
                            "• Đồ họa 2D Canvas vẽ khung xương & biểu đồ sóng thời gian thực.",
                            "• Hỗ trợ 2 chế độ màu lâm sàng & điều khiển reset từ xa."
                        ]
                    }
                ]
                delegate: Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 12
                    color: Theme.bgCard
                    border.color: Theme.borderSubtle
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 6

                        Text {
                            Layout.fillWidth: true
                            text: modelData.badge
                            color: Theme.medicalRed
                            font.pixelSize: 10
                            font.bold: true
                        }
                        Text {
                            Layout.fillWidth: true
                            text: modelData.title
                            color: Theme.textPrimary
                            font.pixelSize: 14
                            font.bold: true
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Repeater {
                                model: modelData.specs
                                delegate: Text {
                                    Layout.fillWidth: true
                                    text: modelData
                                    color: Theme.textSecondary
                                    font.pixelSize: 12
                                    wrapMode: Text.WordWrap
                                    lineHeight: 1.25
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }
                    }
                }
            }
        }

        // Thẻ 3: Lộ trình & Trạng thái hoàn thiện dự án
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: roadmapCol.implicitHeight + 24
            radius: 12
            color: Theme.bgCard
            border.color: Theme.borderSubtle
            border.width: 1

            ColumnLayout {
                id: roadmapCol
                anchors.fill: parent
                anchors.margins: 14
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: "TIẾN ĐỘ TRIỂN KHAI HỆ THỐNG"
                    color: Theme.textPrimary
                    font.pixelSize: 12
                    font.bold: true
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: [
                            { phase: "1. Huấn luyện & INT8 RKNN", status: "Hoàn tất", done: true },
                            { phase: "2. C++17 Vision Hub", status: "Hoàn tất", done: true },
                            { phase: "3. Qt6 Console & MQTT", status: "Đang hoàn thiện", done: false },
                            { phase: "4. Tích hợp Thực địa", status: "Sẵn sàng", done: false }
                        ]
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            height: 36
                            radius: 8
                            color: modelData.done ? Theme.statusGreenSoft : Theme.medicalRedSoft
                            border.color: modelData.done ? Theme.statusGreen : Theme.medicalRedBdr

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 6

                                Rectangle {
                                    width: 7; height: 7; radius: 3.5
                                    color: modelData.done ? Theme.statusGreen : Theme.medicalRed
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.phase
                                    color: Theme.textPrimary
                                    font.pixelSize: 11
                                    font.bold: true
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: modelData.status
                                    color: modelData.done ? Theme.statusGreen : Theme.medicalRed
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}