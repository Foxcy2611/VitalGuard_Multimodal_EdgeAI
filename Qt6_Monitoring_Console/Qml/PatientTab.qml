import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import VitalGuard 1.0

RowLayout {
    id: patientTab
    spacing: 14

    required property bool fallDetected
    required property real fallProb
    required property real torsoAngle

    signal addClinicalNote(string noteText)

    // ==================== CỘT TRÁI: THẺ ĐỊNH DANH & ẢNH BỆNH NHÂN (36%) ====================
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 36
        radius: 12
        color: Theme.bgCard
        border.color: patientTab.fallDetected ? Theme.medicalRed : Theme.borderSubtle
        border.width: patientTab.fallDetected ? 2 : 1

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 14

            // Huy hiệu trạng thái theo dõi
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "HỒ SƠ ĐỐI TƯỢNG GIÁM SÁT"
                    color: Theme.medicalRed
                    font.pixelSize: 12
                    font.bold: true
                }
                Item { Layout.fillWidth: true }
                Rectangle {
                    height: 24
                    implicitWidth: stLabel.implicitWidth + 14
                    radius: 12
                    color: patientTab.fallDetected ? Theme.medicalRed : Theme.statusGreenSoft
                    Text {
                        id: stLabel
                        anchors.centerIn: parent
                        text: patientTab.fallDetected ? "CẦN CẤP CỨU" : "ĐANG THEO DÕI"
                        color: patientTab.fallDetected ? "#FFFFFF" : Theme.statusGreen
                        font.pixelSize: 10
                        font.bold: true
                    }
                }
            }

            // Khung ảnh đại diện bệnh nhân (qrc:/Assets/patient.png)
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                width: 136; height: 154; radius: 14
                color: Theme.bgCardAlt
                border.color: patientTab.fallDetected ? Theme.medicalRed : Theme.accentInfo
                border.width: 2.5

                Image {
                    id: patientAvatar
                    anchors.fill: parent
                    anchors.margins: 4
                    source: "qrc:/Assets/Patient.jpg"
                    fillMode: Image.PreserveAspectCrop
                    smooth: true
                    mipmap: true
                    onStatusChanged: {
                        if (status === Image.Error && source.toString().indexOf("qrc:") === 0) {
                            source = "file:Assets/Patient.jpg"
                        }
                    }
                }

                // Fallback nếu chưa chép file patient.png
                ColumnLayout {
                    anchors.centerIn: parent
                    visible: patientAvatar.status !== Image.Ready
                    spacing: 4
                    Text {
                        text: "BN-01"
                        color: Theme.medicalRed
                        font.pixelSize: 22
                        font.bold: true
                        Layout.alignment: Qt.AlignHCenter
                    }
                    Text {
                        text: "Patient.jpg"
                        color: Theme.textMuted
                        font.pixelSize: 10
                        Layout.alignment: Qt.AlignHCenter
                    }
                }
            }

            // Họ tên & Mã hồ sơ
            ColumnLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 4
                Text {
                    text: "Nguyễn Văn An"
                    color: Theme.textPrimary
                    font.pixelSize: 20
                    font.bold: true
                    Layout.alignment: Qt.AlignHCenter
                }
                Text {
                    text: "Mã BN: VG-2026-061  •  Phòng Hồi sức 204 - Giường 02"
                    color: Theme.textMuted
                    font.pixelSize: 12
                    Layout.alignment: Qt.AlignHCenter
                }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.borderSubtle }

            // Bảng chỉ số nhân trắc cơ bản
            GridLayout {
                Layout.fillWidth: true
                columns: 2
                rowSpacing: 10
                columnSpacing: 10

                Repeater {
                    model: [
                        { k: "Tuổi / Giới tính", v: "72 tuổi — Nam" },
                        { k: "Nhóm máu", v: "O+ (Rh Dương)" },
                        { k: "Chiều cao / Cân nặng", v: "168 cm / 61 kg" },
                        { k: "Mức độ nguy cơ ngã", v: "Cao (Thang Morse: 55)" }
                    ]
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: 54; radius: 8
                        color: Theme.bgCardAlt
                        border.color: Theme.borderSubtle

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 2
                            Text { text: modelData.k; color: Theme.textMuted; font.pixelSize: 10 }
                            Text { text: modelData.v; color: Theme.textPrimary; font.pixelSize: 12; font.bold: true }
                        }
                    }
                }
            }

            Item { Layout.fillHeight: true }
        }
    }

    // ==================== CỘT PHẢI: BỆNH ÁN, LIÊN HỆ & GHI CHÚ LÂM SÀNG (64%) ====================
    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 64
        spacing: 14

        // Thẻ 1: Tiền sử bệnh lý & Chỉ định theo dõi
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: historyCol.implicitHeight + 32
            radius: 12
            color: Theme.bgCard
            border.color: Theme.borderSubtle
            border.width: 1

            ColumnLayout {
                id: historyCol
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10

                Text {
                    text: "TIỀN SỬ LÂM SÀNG & LƯU Ý CHĂM SÓC"
                    color: Theme.textPrimary
                    font.pixelSize: 13
                    font.bold: true
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        Layout.fillWidth: true
                        height: 82; radius: 8
                        color: Theme.medicalRedSoft
                        border.color: Theme.medicalRedBdr

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 4
                            Text { text: "Chẩn đoán chính"; color: Theme.medicalRed; font.pixelSize: 11; font.bold: true }
                            Text {
                                Layout.fillWidth: true
                                text: "Tăng huyết áp vô căn, rối loạn tiền đình nhẹ. Cần cảnh báo ngay khi có dấu hiệu mất thăng bằng hoặc té ngã."
                                color: Theme.textPrimary
                                font.pixelSize: 12
                                wrapMode: Text.WordWrap
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 82; radius: 8
                        color: Theme.bgCardAlt
                        border.color: Theme.borderSubtle

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 4
                            Text { text: "Đầu mối liên hệ khẩn cấp"; color: Theme.accentInfo; font.pixelSize: 11; font.bold: true }
                            Text {
                                Layout.fillWidth: true
                                text: "• Bác sĩ trực: BS. Trần Minh Khoa (Ext: 108)\n• Người nhà: Nguyễn Thị Bình — 0912.xxx.889"
                                color: Theme.textPrimary
                                font.pixelSize: 12
                                lineHeight: 1.3
                            }
                        }
                    }
                }
            }
        }

        // Thẻ 2: Trạng thái đồng bộ cảm biến hiện tại của bệnh nhân
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: liveVitalCol.implicitHeight + 32
            radius: 12
            color: Theme.bgCard
            border.color: Theme.borderSubtle
            border.width: 1

            ColumnLayout {
                id: liveVitalCol
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10

                Text {
                    text: "TÌNH TRẠNG TƯ THẾ & SINH HIỆU HIỆN TẠI"
                    color: Theme.textPrimary
                    font.pixelSize: 13
                    font.bold: true
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Repeater {
                        model: [
                            {
                                title: "Tư thế vận động (Camera)",
                                value: patientTab.fallDetected ? "NẰM SÀN (TÉ NGÃ)" : "Đứng / Đi lại ổn định",
                                alert: patientTab.fallDetected
                            },
                            {
                                title: "Góc nghiêng trục thân",
                                value: (patientTab.torsoAngle * 90).toFixed(1) + "°",
                                alert: patientTab.torsoAngle > 0.65
                            },
                            {
                                title: "Xác suất rủi ro Fall-LSTM",
                                value: (patientTab.fallProb * 100).toFixed(1) + "%",
                                alert: patientTab.fallDetected
                            },
                            {
                                title: "Âm thanh hô hấp (ESP32-S3)",
                                value: "Nhịp thở đều — Không ho/rên",
                                alert: false
                            }
                        ]
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            height: 68; radius: 8
                            color: modelData.alert ? Theme.medicalRedSoft : Theme.bgCardAlt
                            border.color: modelData.alert ? Theme.medicalRed : Theme.borderSubtle

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 4
                                Text { text: modelData.title; color: Theme.textMuted; font.pixelSize: 10 }
                                Text {
                                    text: modelData.value
                                    color: modelData.alert ? Theme.medicalRed : Theme.textPrimary
                                    font.pixelSize: 13
                                    font.bold: true
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }
                        }
                    }
                }
            }
        }

        // Thẻ 3: Ghi chú nhanh của điều dưỡng / bác sĩ vào Nhật ký hệ thống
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

                Text {
                    text: "GHI CHÚ LÂM SÀNG (ĐẨY VÀO NHẬT KÝ HỆ THỐNG)"
                    color: Theme.textPrimary
                    font.pixelSize: 13
                    font.bold: true
                }

                Text {
                    text: "Nhập nhận định y tế hoặc tình trạng kiểm tra thực tế tại phòng bệnh để lưu mốc thời gian:"
                    color: Theme.textMuted
                    font.pixelSize: 12
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    TextField {
                        id: noteInput
                        Layout.fillWidth: true
                        implicitHeight: 40
                        placeholderText: "Ví dụ: Đã kiểm tra bệnh nhân sau cảnh báo, sinh hiệu ổn định..."
                        color: Theme.textPrimary
                        font.pixelSize: 12
                        leftPadding: 12

                        background: Rectangle {
                            radius: 8
                            color: Theme.bgCardAlt
                            border.color: noteInput.activeFocus ? Theme.medicalRed : Theme.borderStrong
                            border.width: 1
                        }
                    }

                    Button {
                        id: saveNoteBtn
                        text: "Lưu ghi chú"
                        implicitHeight: 40
                        leftPadding: 18; rightPadding: 18
                        enabled: noteInput.text.trim().length > 0
                        onClicked: {
                            patientTab.addClinicalNote("Hồ sơ BN-01: " + noteInput.text.trim())
                            noteInput.clear()
                        }

                        background: Rectangle {
                            radius: 8
                            color: saveNoteBtn.enabled ? Theme.medicalRed : Theme.bgCardAlt
                            border.color: saveNoteBtn.enabled ? Theme.medicalRed : Theme.borderSubtle
                        }
                        contentItem: Text {
                            text: saveNoteBtn.text
                            color: saveNoteBtn.enabled ? "#FFFFFF" : Theme.textMuted
                            font.pixelSize: 12
                            font.bold: true
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }

                Item { Layout.fillHeight: true }
            }
        }
    }
}