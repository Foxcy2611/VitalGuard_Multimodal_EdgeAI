import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import VitalGuard 1.0

Rectangle {
    id: headerBar
    height: 70
    color: Theme.bgCard
    border.color: Theme.borderSubtle
    border.width: 1

    required property bool brokerConnected
    required property bool luckfoxOnline
    required property bool esp32Online
    required property bool simFallActive
    required property bool alarmMuted

    signal toggleSimFall()
    signal toggleAlarmMute()

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 20
        anchors.rightMargin: 20
        spacing: 12

        // Cụm Logo PTIT + Chữ thập Y tế + Tiêu đề
        RowLayout {
            spacing: 10

            Rectangle {
                width: 44; height: 44; radius: 10
                color: "#FFFFFF"
                border.color: Theme.borderStrong
                border.width: 1
                clip: true

                Image {
                    id: ptitHeaderLogo
                    anchors.fill: parent
                    anchors.margins: 3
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
                    visible: ptitHeaderLogo.status !== Image.Ready
                    text: "PTIT"
                    color: "#DC2626"
                    font.pixelSize: 12
                    font.bold: true
                }
            }

            Rectangle {
                width: 44; height: 44; radius: 10
                color: headerBar.simFallActive ? Theme.medicalRed : Theme.medicalRedSoft
                border.color: Theme.medicalRed
                border.width: 1.5

                Rectangle {
                    anchors.centerIn: parent
                    width: 20; height: 5; radius: 2
                    color: headerBar.simFallActive ? "#FFFFFF" : Theme.medicalRed
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 5; height: 20; radius: 2
                    color: headerBar.simFallActive ? "#FFFFFF" : Theme.medicalRed
                }
            }

            ColumnLayout {
                spacing: 1
                Text {
                    text: "VITALGUARD MEDICAL AI"
                    color: Theme.textPrimary
                    font.pixelSize: 17
                    font.bold: true
                    font.letterSpacing: 0.8
                }
                Text {
                    text: "Hệ thống Giám sát Té ngã & Sinh hiệu Đa phương thức — PTIT"
                    color: Theme.textMuted
                    font.pixelSize: 11
                }
            }
        }

        Item { Layout.fillWidth: true }

        // Cụm đèn trạng thái các thiết bị biên
        Repeater {
            model: [
                { label: "MQTT Broker", ok: headerBar.brokerConnected },
                { label: "Luckfox RV1106", ok: headerBar.luckfoxOnline },
                { label: "ESP32-S3 Audio", ok: headerBar.esp32Online }
            ]
            delegate: Rectangle {
                height: 32
                implicitWidth: pillRow.implicitWidth + 18
                radius: 16
                color: modelData.ok ? Theme.statusGreenSoft : Theme.medicalRedSoft
                border.color: modelData.ok ? Theme.statusGreen : Theme.medicalRed
                border.width: 1

                RowLayout {
                    id: pillRow
                    anchors.centerIn: parent
                    spacing: 6
                    Rectangle {
                        width: 8; height: 8; radius: 4
                        color: modelData.ok ? Theme.statusGreen : Theme.medicalRed
                    }
                    Text {
                        text: modelData.label
                        color: Theme.textPrimary
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }
                }
            }
        }

        Rectangle {
            width: 1; height: 28
            color: Theme.borderSubtle
        }

        // Nút bật/tắt còi báo động
        Button {
            id: muteBtn
            text: headerBar.alarmMuted ? "Còi: Tắt" : "Còi: Bật"
            implicitHeight: 34
            leftPadding: 11; rightPadding: 11
            onClicked: headerBar.toggleAlarmMute()

            background: Rectangle {
                radius: 8
                color: headerBar.alarmMuted ? Theme.bgCardAlt : Theme.statusGreenSoft
                border.color: headerBar.alarmMuted ? Theme.borderStrong : Theme.statusGreen
                border.width: 1
            }
            contentItem: Text {
                text: muteBtn.text
                color: headerBar.alarmMuted ? Theme.textMuted : Theme.statusGreen
                font.pixelSize: 12
                font.bold: true
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }

        // Nút chuyển đổi 2 chế độ màu
        Button {
            id: themeBtn
            text: Theme.darkMode ? "Giao diện: Tối" : "Giao diện: Y tế"
            implicitHeight: 34
            leftPadding: 11; rightPadding: 11
            onClicked: Theme.toggle()

            background: Rectangle {
                radius: 8
                color: Theme.bgCardAlt
                border.color: Theme.borderStrong
                border.width: 1
            }
            contentItem: RowLayout {
                spacing: 6
                Rectangle {
                    width: 10; height: 10; radius: 5
                    color: Theme.darkMode ? "#38BDF8" : Theme.medicalRed
                }
                Text {
                    text: themeBtn.text
                    color: Theme.textPrimary
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }
            }
        }

        // Nút giả lập té ngã
        Button {
            id: simBtn
            text: headerBar.simFallActive ? "Dừng Giả lập Ngã" : "Test Giả lập Ngã"
            implicitHeight: 34
            leftPadding: 13; rightPadding: 13
            onClicked: headerBar.toggleSimFall()

            background: Rectangle {
                radius: 8
                color: headerBar.simFallActive ? Theme.medicalRed : Theme.medicalRedSoft
                border.color: Theme.medicalRed
                border.width: 1
            }
            contentItem: Text {
                text: simBtn.text
                color: headerBar.simFallActive ? "#FFFFFF" : Theme.medicalRed
                font.pixelSize: 12
                font.bold: true
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
    }
}