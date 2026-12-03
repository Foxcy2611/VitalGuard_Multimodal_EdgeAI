<div align="center">

# 🫀 VitalGuard_Multimodal_EdgeAI_PoseLSTM_KWS_ECG

**Hệ thống AIoT đa phương thức tự trị tại biên: mạng Pose-LSTM phát hiện té ngã, nhận diện âm thanh khẩn cấp (KWS) và giám sát điện tâm đồ (ECG) thời gian thực, giám sát qua Qt 6 QML Console**

*VitalGuard: Infrastructure-Independent Multimodal Edge-AI System for Spatio-Temporal Fall Detection, Acoustic Distress Recognition, and Real-Time ECG Monitoring*

![ESP32-S3](https://img.shields.io/badge/MCU-ESP32--S3%20N16R8-E7352C?logo=espressif&logoColor=white)
![Luckfox](https://img.shields.io/badge/SoC-Luckfox%20Pico%20RV1106-green)
![RKNN](https://img.shields.io/badge/NPU-RKNN%20INT8-blueviolet)
![TFLite Micro](https://img.shields.io/badge/TinyML-TFLite%20Micro%20INT8-FF6F00?logo=tensorflow&logoColor=white)
![ECG](https://img.shields.io/badge/sensor-AD8232%20ECG-red)
![4G](https://img.shields.io/badge/4G-A7680C-lightgrey)

![Qt 6](https://img.shields.io/badge/HMI-Qt%206-41CD52?logo=qt&logoColor=white)
![QML](https://img.shields.io/badge/UI-QML-41CD52?logo=qt&logoColor=white)
![C++](https://img.shields.io/badge/lang-C%2B%2B-00599C?logo=cplusplus&logoColor=white)
![Python](https://img.shields.io/badge/lang-Python-3776AB?logo=python&logoColor=white)
![MQTT](https://img.shields.io/badge/protocol-MQTT-660066?logo=mqtt&logoColor=white)

![Zero-Router](https://img.shields.io/badge/network-Zero--Router%20Local%20Mesh-success)
![Privacy](https://img.shields.io/badge/privacy-no%20video%20streaming-brightgreen)

[Tổng quan](#-tổng-quan) • [Kiến trúc](#️-kiến-trúc-tổng-quát) • [Tài liệu](#-tài-liệu-chi-tiết) • [Bắt đầu nhanh](#-bắt-đầu-nhanh) • [Lưu ý](#️-lưu-ý-quan-trọng) • [Tác giả](#-tác-giả)

<br/>

<img src="Assets/Hero_Banner.svg" width="100%" alt="VitalGuard Architecture Banner"/>

</div>

---

## 📌 Tổng quan

**VitalGuard** là trạm giám sát hỗ trợ và cảnh báo sớm sự cố sức khỏe, xử lý hoàn toàn tại biên (Edge-AI), dành cho trạm y tế tuyến cơ sở, phòng hồi sức quy mô nhỏ và môi trường chăm sóc người cao tuổi tại gia đình, nơi thiếu nhân lực trực liên tục.

**Thông điệp cốt lõi:** hợp nhất đa phương thức (hình ảnh, âm thanh, điện tâm đồ) ngay tại biên để **giảm báo động giả**, chạy **hoàn toàn không cần Internet** và **không đưa hình ảnh ra khỏi thiết bị**.

Ba luồng nhận thức bổ trợ nhau: camera và microphone cho biết *có sự cố hay không*, ECG cho biết *sự cố nghiêm trọng đến mức nào*.

| Luồng | Thiết bị | Nhiệm vụ |
|---|---|---|
| 🎥 Thị giác | Luckfox Pico (RV1106) | Pose INT8 + LSTM phát hiện té ngã |
| 🎙️ Âm thanh | ESP32-S3 | KWS 4 lớp: từ khóa cầu cứu, ho, rên, thở dốc |
| 🫀 ECG | ESP32-S3 + AD8232 | Nhịp tim, bất thường, tuột điện cực |

---

## 🎯 Bài toán đặt ra

### 🏥 1. Thực trạng & "Khoảng trống giám sát" tại tuyến cơ sở
Tại các trạm y tế tuyến xã, phòng bệnh nhỏ hoặc hộ gia đình chăm sóc người cao tuổi, việc theo dõi sức khỏe hiện chủ yếu dựa vào quan sát thủ công. Giữa các lượt kiểm tra của nhân viên y tế hoặc người nhà luôn tồn tại những **khoảng trống giám sát nguy hiểm**: khi người bệnh té ngã đột ngột, sặc đường thở hoặc gặp biến cố tim mạch thầm lặng, họ thường **không kịp hoặc không thể với tới nút chuông gọi cứu hộ**.

### 🚧 2. Bốn rào cản của các giải pháp hiện có
* 🌐 **Phụ thuộc hạ tầng Wi-Fi / Internet:** Nhiều buồng bệnh tuyến cơ sở không có sẵn router Wi-Fi cố định, hoặc mạng phụ thuộc vào điểm phát di động của người nhà — chỉ cần người phát rời phòng là toàn bộ hệ thống mất kết nối.
* 👁️ **Xâm phạm quyền riêng tư & tốn băng thông:** Truyền luồng video trực tiếp ra ngoài gây e ngại lớn trong không gian sinh hoạt/điều trị, đồng thời đòi hỏi đường truyền băng thông cao.
* 🚨 **Báo động giả ở hệ thống đơn cảm biến:** Chỉ dùng camera tĩnh dễ nhầm hành động cúi nhặt đồ, ngồi bệt với té ngã; chỉ dùng micro dễ bị kích hoạt nhầm bởi tiếng TV hoặc hội thoại bình thường.
* 💸 **Chi phí duy trì dữ liệu di động (4G):** Đẩy dữ liệu liên tục lên Cloud qua SIM 4G gây tốn kém cước phí vận hành dài hạn.

### 🛡️ 3. Giải pháp đối ứng của VitalGuard

| Thách thức thực tế | Giải pháp kỹ thuật trên VitalGuard |
|---|---|
| 📡 Không có Wi-Fi / Internet tại điểm lắp đặt | **Zero-Router Local Mesh:** `Network_Hub` tự phát Wi-Fi nội bộ (`SoftAP`) kèm Embedded MQTT Broker (`192.168.4.1:1883`); cắm điện là chạy độc lập. |
| 🔒 Lo ngại lộ hình ảnh bệnh nhân | **Privacy-by-Design:** Xử lý ảnh cục bộ trên NPU RV1106, tuyệt đối không lưu/gửi video thô; chỉ xuất tọa độ 17 khớp số học để Qt 6 dựng lại tư thế. |
| 🧠 Nhiễu & báo động giả khi giám sát 24/7 | **Hợp nhất đa phương thức + Lọc 3 lớp:** Kết hợp Pose-LSTM, KWS 4 lớp và nhịp tim ECG trong cửa sổ 5 giây kèm Grace Timer hủy báo giả. |
| 🛟 Rớt mạng cục bộ hoặc tốn data 4G | **Dual-Path Fail-Safe:** Mạng LAN gánh toàn bộ sóng ECG 60 FPS (0 KB data 4G); kênh **SIM A7680C** chỉ kích hoạt gọi thoại & SMS khi có sự cố khẩn cấp. |

### ✨ Điểm nổi bật

- 📡 **Zero-Router Local Mesh:** `Network_Hub` phát Wi-Fi nội bộ kèm MQTT Broker; cắm điện là chạy, không tốn dữ liệu 4G cho Dashboard.
- 🧩 **Hợp nhất 3 luồng:** Pose-LSTM, KWS và ECG cùng tham gia luật quyết định.
- 🔒 **Riêng tư theo thiết kế:** không lưu, không truyền video thô; chỉ xuất tọa độ 17 khớp.
- 🛟 **Dual-Path Fail-Safe:** cảnh báo tại chỗ và trên Qt 6, kèm kênh SIM 4G (gọi thoại + SMS) độc lập mạng nội bộ.
- 📈 **ECG mượt 60 FPS** trên Qt 6 Console nhờ cơ chế Double Buffer + Jitter Ring Buffer.

---

## 🏗️ Kiến trúc tổng quát

```text
 Luckfox_Vision_Hub ──┐                        ┌── S3_Gateway ──► SIM A7680C ──► 📱 Gọi thoại + SMS
 (Pose INT8 + LSTM)   │  Wi-Fi / MQTT          │   (ECG · KWS · FSM · TFT)
                      ▼                        ▼
              ┌──────────────────────────────────────┐
              │ Network_Hub: SoftAP + MQTT Broker    │
              └───────────────────┬──────────────────┘
                                  ▼
                   🖥️ Qt6_Monitoring_Console (PC)
```

- **🎥 Luckfox_Vision_Hub**: camera góc cao, chạy Pose trên NPU và LSTM trên CPU.
- **🫀 S3_Gateway**: lấy mẫu ECG, chạy KWS và máy trạng thái (FSM), điều khiển còi, màn hình và SIM.
- **📡 Network_Hub**: ESP32 phát mạng `VitalGuard_Hub` và chạy MQTT Broker nhúng.
- **🖥️ Qt6_Monitoring_Console**: hiển thị ECG, khung xương, cảnh báo; gửi lệnh `ACK` và `PRIVACY_ON/OFF`.

---

## 📂 Cấu trúc thư mục

```text
VitalGuard_Multimodal_EdgeAI_PoseLSTM_KWS_ECG/
├── Docs/                      # Tài liệu đặc tả (Assets/, Hardware/, Protocol/)
├── Shared/                    # mqtt_protocol.h: khế ước dữ liệu dùng chung
├── Luckfox_Vision_Hub/        # Khối 1: Pose INT8 (NPU) + LSTM + MQTT Client
├── ESP32_Firmware/
│   ├── Components/kws_runtime/  # MFCC C++ + TFLite Micro
│   ├── S3_Gateway/            # Khối 2: ECG + KWS + FSM + TFT + SIM
│   └── Network_Hub/           # Khối 3: SoftAP + MQTT Broker
├── KWS_Training/              # Pipeline huấn luyện và xuất INT8
└── Qt6_Monitoring_Console/    # Ứng dụng PC (C++/QML)
```

---

## ⚠️ Lưu ý quan trọng

- **Phạm vi y tế:** VitalGuard là nguyên mẫu nghiên cứu hỗ trợ giám sát và cảnh báo sớm, **không phải thiết bị chẩn đoán** và không thay thế nhân viên y tế. Module ECG một đạo trình chưa được kiểm chuẩn lâm sàng.
- **Quyền riêng tư:** người tham gia thử nghiệm được thông báo và đồng ý trước; hệ thống không lưu video hay âm thanh thô, chỉ giữ dữ liệu số cần thiết ở dạng ẩn danh.
- **Bảo mật MQTT:** bản demo chạy trong mạng cục bộ; nếu mở ra ngoài cần bật xác thực và mã hóa vì topic `cmd/control` có thể tắt báo động.
- **Hạn chế:** mô hình chưa kiểm chứng đầy đủ; gọi thoại phụ thuộc nhà mạng; Pose phụ thuộc góc camera và ánh sáng. Chi tiết trong [`Docs/Research_And_Evaluation.md`](Docs/Research_And_Evaluation.md).

---

## 📄 Giấy phép & Đóng góp

Phân phối theo giấy phép **MIT** (xem [`LICENSE`](LICENSE)). Dữ liệu, mô hình và thư viện bên thứ ba tuân theo giấy phép riêng của từng nguồn (lưu ý Qt MQTT thường theo GPL/thương mại). Góp ý và pull request đều được hoan nghênh; vui lòng mở issue trước khi gửi PR lớn.

---

## 👤 Tác giả

| Họ tên | MSV | Vai trò | Liên hệ |
|---|---|---|---|
| **Nguyễn Ngọc Chiến** | B23DCVT061 | Thiết kế hệ thống, firmware, huấn luyện AI, Qt 6 Console | [GitHub](https://github.com/Foxcy2611) · [Gmail](foeveralone2611@example.com) |

<div align="center">

⭐ Nếu thấy dự án hữu ích, hãy cho repo một star nhé!

</div>
