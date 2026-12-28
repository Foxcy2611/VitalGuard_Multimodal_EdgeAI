<div align="center">

# VitalGuard Multimodal EdgeAI

**Hệ thống Giám sát Bệnh nhân Đa phương thức Tự trị tại Biên (24/7 Offline-First)**

*VitalGuard: Autonomous Offline-First Multimodal Edge-AI System for Patient Monitoring*

![ESP32-S3](https://img.shields.io/badge/MCU-ESP32--S3%20N16R8-E7352C?logo=espressif&logoColor=white)
![Luckfox](https://img.shields.io/badge/SoC-Luckfox%20RV1106G3-green)
![RKNN](https://img.shields.io/badge/NPU-RKNN%20INT8-blueviolet)
![TFLite Micro](https://img.shields.io/badge/TinyML-TFLite%20Micro%20INT8-FF6F00?logo=tensorflow&logoColor=white)
![ECG](https://img.shields.io/badge/sensor-AD8232%20ECG-red)

![C++17](https://img.shields.io/badge/lang-C%2B%2B17-00599C?logo=cplusplus&logoColor=white)
![Python](https://img.shields.io/badge/lang-Python-3776AB?logo=python&logoColor=white)
![Edge Server](https://img.shields.io/badge/server-CivetWeb%20%2B%20SQLite-009688)
![Web](https://img.shields.io/badge/UI-HTML%20%7C%20CSS%20%7C%20JS-E34F26?logo=html5&logoColor=white)
![MQTT](https://img.shields.io/badge/protocol-MQTT%20%2B%20WebSocket-660066?logo=mqtt&logoColor=white)
![Buildroot](https://img.shields.io/badge/OS-Buildroot%20Linux-4B5563?logo=linux&logoColor=white)

![Offline-First](https://img.shields.io/badge/network-Offline--First%2024%2F7-success)
![Privacy](https://img.shields.io/badge/privacy-COCO--17%20Keypoints%20Only-brightgreen)
![License](https://img.shields.io/badge/license-MIT-blue)

[Tổng quan](#-tổng-quan) • [Kiến trúc](#-kiến-trúc-2-hộp) • [Tính năng](#-tính-năng-chính) • [Cấu trúc](#-cấu-trúc-thư-mục) • [Lưu ý](#-lưu-ý) • [Tác giả](#-tác-giả)

<br/>

<img src="Assets/Hero_Banner.svg" width="100%" alt="VitalGuard Architecture Banner"/>

</div>

---

## 📌 Tổng quan

**VitalGuard** là hệ thống AIoT giám sát bệnh nhân liên tục 24/7 cho phòng khám nhỏ, trạm y tế hoặc buồng bệnh lưu trú - phát hiện sớm **té ngã**, **rối loạn nhịp tim cấp** và **âm thanh khẩn cấp** hoàn toàn tại biên, **không cần cắm laptop thường trực** và **không truyền/lưu video RGB thô**.

| Luồng | Thiết bị | Xử lý chính |
|---|---|---|
| 🎥 Thị giác | `Luckfox_Edge_Hub` (`RV1106G3` + `SC3336`) | `YOLOv8n-Pose` INT8 (NPU) + `Fall-LSTM` (20 frame) + `posture_ctx` |
| 🎙️ Âm thanh | `S3_Gateway` (`ESP32-S3` + `INMP441` I2S) | `VAD` + `KWS` TinyML INT8 (4 lớp, vote `2/3`, trơ `2.5 s`) |
| 🫀 ECG | `S3_Gateway` (`ESP32-S3` + `AD8232` Lead I) | `250 Hz`, `LO±` / `SQI Gate`, `Pan-Tompkins` + `1D-CNN INT8` |
| 🌐 Web 24/7 | `vitalguard_server` (`C++17` / `CivetWeb`) | `MQTT :1883` + `SQLite WAL` + Web Dashboard PWA (`:8000`) |

Bạn có thể xem qua tài liệu đặc tả kỹ thuật của dự án này [tại đây](./Docs/VitalGuard_System_Overview.docx) để hiểu rõ về dự án.

---

## 🏗️ Kiến trúc 2 hộp

```text
 [Hộp 1: S3_Gateway - Đầu giường]        [Hộp 2: Luckfox_Edge_Hub - Buildroot 24/7]
  ESP32-S3 N16R8 • Tự trị khi mất Wi-Fi   RV1106G3 + SC3336 (~256 MB RAM)
  AD8232 • INMP441 • TFT 3 vùng • Còi    ┌─ vision_app (Pose INT8 + LSTM + hb 3 s)
               │                         ├─ mosquitto (LAN :1883 + 127.0.0.1, ACL/LWT)
               └─── Wi-Fi (2 SSID) ─────►└─ vitalguard_server (CivetWeb + SQLite WAL)
                    MQTT :1883                         │
                                              HTTP / WS :8000 (vitalguard.local)
                                           ┌───────────┴───────────┐
                                  /ws/viewer (1 Hz)        /ws/admin (Token)
                                  Người nhà (mặc định)     Bác sĩ / Điều dưỡng
```

*Tùy chọn mở rộng:* `mosquitto` trên Luckfox bắc cầu **Outbound TLS `:8883`** đẩy gói tóm tắt nhẹ (`BPM`, `S0–S4`) lên Cloud khi cần xem từ xa - `ESP32-S3` không gánh `mbedTLS`.

---

## ⚡ Tính năng chính

* **Giảm báo động giả (Late-Fusion `5 s`):** Hợp nhất 3 luồng qua `SQI Gate` (khóa nhiễu/tuột dây), `Reverse Gating` theo tư thế `posture_ctx` và **FSM `S0 → S4`** (`S3_GRACE` `10 s` Cam/ECG, `3 s` KWS, đồng thuận đa phương thức cắt thẳng **`0 s`** lên `S4_EMERGENCY`).
* **Bảo vệ riêng tư & tự trị:** `PRIVACY_ON/OFF` tách riêng khỏi FSM (dừng camera, giữ `KWS + ECG` 24/7), mất Wi-Fi vẫn chạy AI, `TFT 3 vùng` và còi `Piezo / LED` tại giường.
* **Web Dashboard phân quyền (100% offline + PWA):**
  * `/ws/viewer` *(mặc định, không login)*: chỉ xem `BPM`, trạng thái `S0–S4` và thông báo trấn an.
  * `/ws/admin` *(auth token)*: sóng ECG `250 Hz`, `BPM Trends`, `Poincaré`, khung xương `COCO-17`, `Replay 20 frame`, `ACK`, cấu hình ngưỡng và xuất `CSV/JSON`.
* **Demo Injection MIT-BIH:** Bơm mẫu chuẩn `250 Hz` (`Normal`, `AFib`, `PVC`, `VT/VF`, `Asystole`) từ Flash sau khâu ADC để kiểm thử thực tế, bắt buộc gắn nhãn đỏ **`DỮ LIỆU GIẢ LẬP`**.

*(Đặc tả chi tiết mạch, MQTT Topic, RAM ESP32-S3, SQLite WAL và kế hoạch 5 nhóm kiểm thử NCKH nằm trong thư mục [Docs/](/Docs/).)*

---

## 📂 Cấu trúc thư mục

```text
VitalGuard_Multimodal_EdgeAI/
├── Assets/                     # Hero banner & sơ đồ minh họa
├── Docs/                       # Tài liệu tổng quan kiến trúc & đặc tả kỹ thuật
├── Shared/mqtt_protocol.h      # Khế ước dữ liệu dùng chung (topic, FSM, QoS)
├── ESP32_Firmware/
│   ├── Board_S3/               # Cấu hình phần cứng S3_Gateway
│   ├── Components/kws_runtime/ # DSP Mel-64 + TFLite Micro INT8
│   └── S3_Gateway/             # ECG Hybrid + KWS + FSM + TFT + Piezo/LED
├── Luckfox_Edge_Hub/           # Buildroot 3 tiến trình (vision_app, mosquitto, vitalguard_server)
├── Fall_Detection_Training/    # Huấn luyện & xuất Pose-LSTM (.rknn)
├── KWS_Training/               # Huấn luyện & xuất KWS INT8
├── Web_Dashboard/              # Giao diện Dashboard hỗ trợ theo dõi
│   ├── Frontend/               # HTML5 / CSS3 / Vanilla JS + Canvas + PWA
│   └── Backend/                # Hỗ trợ thu thập dữ liệu từ Node ESP32 24/7
├── Tools/                      # Cross-compile toolchain (RV1106) & RKNN-Toolkit2
├── LICENSE
└── README.md
```

---

## ⚠️ Lưu ý

* **Ranh giới y khoa:** `AD8232 Lead I` chỉ hỗ trợ sàng lọc rối loạn nhịp và biến cố nhịp tim cấp, **không dùng để chẩn đoán nhồi máu cơ tim hay bệnh lý đoạn ST–T**, và không thay thế nhân viên y tế.
* **Bảo mật & riêng tư:** Không lưu video/âm thanh thô. Triển khai thực tế bắt buộc bật `User/Pass` + `ACL` trên `mosquitto` và đổi thông tin đăng nhập mặc định.
* **Giấy phép:** Dự án dùng **MIT** ([`LICENSE`](LICENSE)). Stack biên gồm `CivetWeb` (MIT), `SQLite` (Public Domain), `Mosquitto` (EPL-2.0/EDL-1.0), `Buildroot/Linux` (GPLv2). Lưu ý `YOLOv8n-Pose` dùng **`AGPL-3.0`** - cần kiểm tra lại nếu thương mại hóa kín mã nguồn.

---

## 👤 Tác giả

| Họ tên | MSV | Đơn vị | Liên hệ |
|---|---|---|---|
| **Nguyễn Ngọc Chiến** | `B23DCVT061` | PTIT - Điện tử Viễn thông | [GitHub](https://github.com/Foxcy2611) · [Email](mailto:foeveralone2611@gmail.com) |