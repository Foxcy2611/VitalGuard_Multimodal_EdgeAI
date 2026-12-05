# Kiến trúc Pipeline C++ & Triển khai Thời gian thực trên Luckfox RV1106

Tài liệu này quy định kiến trúc đa luồng, cấu trúc module C++ (`Luckfox_Vision_Hub`), hợp đồng dữ liệu với mô hình RKNN và các ràng buộc phần cứng bắt buộc trên bo mạch **Luckfox Pico Max (RV1106)**.

---

## 1. Mục tiêu hiệu năng & Ràng buộc phần cứng RV1106

Bo mạch Luckfox Pico Max sở hữu cấu hình giới hạn (**1 nhân CPU ARM Cortex-A7 1.2 GHz, 256 MB RAM, 1 lõi NPU 0.5 TOPS**, tích hợp bộ tăng tốc 2D **RGA** và bộ mã hóa **VENC H.264**). Thiết kế C++ phải giải quyết 3 bài toán cốt lõi:

1. **Giữ vững nhịp lấy mẫu 25–30 FPS:** Trong `Feature_Extractor.py`, vận tốc rơi `dy_hip` và vận tốc góc `d_theta` được tính bằng sai phân trực tiếp giữa 2 frame kề nhau (không chia cho $\Delta t$)[cite: 5]. Nếu FPS bị tụt do chờ mạng MQTT hoặc xử lý ảnh bằng CPU, giá trị vận tốc sẽ bị phóng đại sai lệch và gây báo té ngã giả.
2. **Không cấp phát động trong vòng lặp (Zero-Allocation Loop):** Toàn bộ `rknn_context`, buffer ảnh `640x640x3` và bộ đệm chuỗi phải được cấp phát tĩnh một lần lúc khởi động để tránh phân mảnh bộ nhớ trên 256 MB RAM.
3. **Độc lập nguồn đầu vào (Decoupled Input):** Cho phép kiểm thử toàn bộ luồng AI và MQTT bằng ảnh tĩnh hoặc video mẫu trước khi ghép cảm biến camera MIPI SC3336 thật.

---

## 2. Kiến trúc đa luồng bất đồng bộ (3-Thread Pipeline)

Để không một tác vụ I/O nào làm nghẽn nhịp suy luận NPU, hệ thống được tách thành **3 luồng giao tiếp qua hàng đợi không khóa (Non-blocking Queue)**:

```text
[Tầng 1: Nguồn ảnh - FrameSource]
  ├── --dummy  (Ảnh giả lập 640x480 -> test tốc độ NPU & tải RAM)
  ├── --image  (Ảnh tĩnh .jpg/.png -> test Pose & vẽ 17 khớp xương)
  ├── --video  (File .avi MJPEG -> test chuỗi trượt 20 frame LSTM)
  └── --camera (Cảm biến SC3336 qua RKMPI -> ghép ở giai đoạn phần cứng)
         │
         ▼  (cv::Mat BGR khung hình gốc)
[Luồng 1: Main AI Pipeline - Ưu tiên thời gian thực (~30-35 ms/frame)]
  1. Pose_Detector   : RGA letterbox (640x640 RGB) -> NPU YOLOv8n-Pose -> NMS -> 1 người lớn nhất
  2. Fall_Feature    : Tính vector 38 đặc trưng -> Đẩy vào Ring Buffer 20 frame
  3. Fall_Classifier : NPU Fall-LSTM [1, 20, 38] -> Logit & bộ lọc trễ 3 cửa sổ
         │
         ├──► (Đẩy struct TelemetryResult vào Queue, < 0.01 ms) ──┐
         │                                                        ▼
         │                                     [Luồng 2: MQTT Worker Thread]
         │                                       - Đóng gói 1 bản tin JSON duy nhất
         │                                       - Gửi 10 Hz + bắn ngay lập tức khi ngã
         │                                       - Nhận lệnh {"cmd":"reset_alert"} từ Qt6
         │
         └──► [Luồng 3: Demo / RTSP Output (Tùy chọn)]
                - Vẽ BBox + 17 khớp xương bằng opencv-mobile (zero-copy)
                - Xuất ảnh/video debug hoặc đẩy sang VENC H.264 phát RTSP về Laptop
```

---

## 3. Phân rã 6 Module C++ & Lộ trình triển khai

Mã nguồn trong `Luckfox_Vision_Hub/` được chia làm 6 module độc lập, triển khai cuốn chiếu theo **3 chặng** để dễ kiểm tra biên dịch từng phần:

| Chặng | Module | File triển khai | Nhiệm vụ chính |
| :---: | :--- | :--- | :--- |
| **1** | **Config & Source** | `Inc/Config.hpp`<br>`Inc/Frame_Source.hpp`<br>`Src/Frame_Source.cpp` | Tập trung hằng số hệ thống; trừu tượng hóa nguồn vào (`--dummy`, `--image`, `--video`, `--camera`). |
| **2** | **Pose Detector** | `Inc/Pose_Detector.hpp`<br>`Src/Pose_Detector.cpp` | Tiền xử lý RGA (căn lề 16px, letterbox), chạy `yolov8n_pose_rv1106.rknn`, giải mã `[1, 56, 8400]` + NMS, vẽ skeleton. |
| **3** | **Feature, LSTM & MQTT** | `Inc/Fall_Feature.hpp/.cpp`<br>`Inc/Fall_Classifier.hpp/.cpp`<br>`Inc/Alert_Sender.hpp/.cpp`<br>`Src/main.cpp` | Trích xuất 38D + Ring Buffer 20 frame; chạy `fall_lstm_rv1106.rknn`; client MQTT nền và vòng lặp điều phối chính. |

---

## 4. Các quy tắc kỹ thuật & Ràng buộc bắt buộc

### 4.1. Đồng bộ toán học đặc trưng (Khớp 1-1 với `Feature_Extractor.py`)
* **Cấu trúc vector 38 chiều:**
  * `[0..33]`: Tọa độ `(x, y)` của 17 khớp COCO chuẩn hóa theo tâm hông và chiều cao khung bao `h_bbox = max(y_max - y_min, 1e-6f)`[cite: 5].
  * `[34..37]`: 4 đặc trưng động học `[dy_hip, dx_hip, curr_theta, d_theta]`[cite: 5].
* **Xử lý che khuất (Occlusion Fallback):**
  * Khớp có `conf < KP_CONF_THRESH (0.30f)` bắt buộc gán tọa độ chuẩn hóa về `(0.0f, 0.0f)`[cite: 5].
  * Tâm hông lấy trung điểm khớp `11` và `12` (thiếu 1 bên lấy bên còn lại; thiếu cả 2 lấy tâm BBox)[cite: 5].
  * Tâm vai lấy trung điểm khớp `5` và `6` (thiếu cả 2 lấy `[bbox_center_x, bbox_center_y - 0.25f * h_bbox]`)[cite: 5].
* **Công thức góc nghiêng thân người:**
  ```cpp
  float curr_theta = (2.0f / static_cast<float>(M_PI)) * std::atan2(
      std::abs(sh_x - hip_x),
      std::abs(sh_y - hip_y) + 1e-6f
  );
  ```
  *(Đứng thẳng cho giá trị $\approx 0.0$, nằm ngang cho giá trị $\approx 1.0$)*[cite: 5].

### 4.2. Quản lý chuỗi trượt 20 frame & Chống nhiễu
* **Chọn đối tượng chính:** Khi khung hình có nhiều người, luôn chọn người có diện tích Bounding Box `(x2 - x1) * (y2 - y1)` lớn nhất[cite: 4].
* **Khởi tạo đầu chuỗi:** Tại frame đầu tiên bắt được người (`prev_hip` chưa tồn tại), gán `dy_hip = 0.0f`, `dx_hip = 0.0f`, `d_theta = 0.0f`[cite: 5].
* **Xử lý mất dấu người (Tracking Loss):**
  * Mất dấu `1–4` frame: Giữ nguyên trạng thái cũ, không đẩy vector rác vào bộ đệm.
  * Mất dấu quá `MAX_LOST_FRAMES = 5` frame liên tiếp: Xóa sạch cửa sổ 20 frame, xóa `prev_hip`/`prev_theta` và đưa bộ đếm xác nhận ngã về `0` để tránh nhảy vọt vận tốc giả khi người xuất hiện lại.

### 4.3. Hợp đồng Tensor RKNN & Lượng tử hóa INT8
* **`yolov8n_pose_rv1106.rknn`:**
  * Đầu vào: Ảnh `640x640x3` định dạng `RGB`, kiểu `RKNN_TENSOR_UINT8`, đặt `pass_through = 0` (vì bước chia `255.0` đã được nhúng vào model lúc convert RKNN).
  * Đầu ra: 1 tensor `[1, 56, 8400]` (`want_float = 1`). Tọa độ sau NMS phải trừ viền padding và chia hệ số scale của bước letterbox để quy đổi về hệ `[0.0 .. 1.0]` của ảnh gốc.
  * Ràng buộc RGA: Chiều rộng và chiều cao ảnh đưa vào RGA phải là **bội số của 16** (nếu ảnh test có kích thước lẻ, đệm viền nhẹ bằng `cv::copyMakeBorder` trước khi gọi RGA).
* **`fall_lstm_rv1106.rknn`:**
  * Đầu vào: Mảng phẳng `float32` kích thước `[1, 20, 38]` (`760` phần tử), không trừ `mean`/chia `std`[cite: 2, 3], đặt `pass_through = 0` để driver tự lượng tử hóa sang INT8.
  * Đầu ra: Tensor `[1, 1]` chứa giá trị **Logit thô** (chưa qua Sigmoid)[cite: 3, 6]. Xác suất tính theo $p = \frac{1}{1 + e^{-\text{logit}}}$[cite: 2].

### 4.4. Máy trạng thái chốt cảnh báo (Alert Latching & Hysteresis)
Để tránh mất cảnh báo khi người đã ngã nằm bất động (`dy_hip` về 0) và tránh nhiễu khung hình:
* **Kích hoạt (`fall_detected = true`):** Khi `fall_prob >= FALL_PROB_THRESH (0.80f)` trong `FALL_CONFIRM_COUNT = 3` cửa sổ trượt liên tiếp.
* **Giải phóng (`fall_detected = false`):** Khi `fall_prob < FALL_RECOVER_THRESH (0.30f)` trong `RECOVER_CONFIRM_COUNT = 15` cửa sổ liên tiếp, **hoặc** khi nhận lệnh `{"cmd": "reset_alert"}` từ giao diện Qt6.

### 4.5. Giao thức 1 gói tin MQTT thống nhất cho `Qt6_Monitoring_Console`
* **Topic dữ liệu (`vitalguard/vision/telemetry`):** Gửi định kỳ `10 Hz` (100 ms/lần) và gửi **ngay lập tức** tại thời điểm trạng thái `fall_detected` chuyển sang `true`:
  ```json
  {
    "device_id": "luckfox_rv1106_01",
    "uptime_ms": 145230,
    "fps": 26.8,
    "person_detected": true,
    "fall_detected": false,
    "fall_prob": 0.125,
    "bbox": [0.310, 0.180, 0.540, 0.890],
    "keypoints": [[0.425, 0.230, 0.94], ...]
  }
  ```
* **Lưu ý đồng bộ thời gian:** Do Luckfox Pico không có pin lưu giờ RTC, bản tin chỉ gửi `uptime_ms` (`steady_clock`). Phía `Qt6_Monitoring_Console` tự gắn dấu thời gian hệ thống lúc nhận gói tin để đồng bộ với node ESP32-S3.

### 4.6. Lưu ý vận hành thực tế trên bo mạch
* Trước khi chạy `vision_hub` trên Luckfox Pico, bắt buộc chạy `RkLunch-stop.sh` để tắt dịch vụ mặc định `rkipc` (giải phóng ~50 MB RAM và nhả quyền chiếm dụng camera).