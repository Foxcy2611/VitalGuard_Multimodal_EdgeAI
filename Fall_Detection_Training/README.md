# Fall Detection Training — Pipeline Huấn luyện & Lượng tử hóa Mô hình (RV1106)

> [!WARNING]
> **Trạng thái thử nghiệm (Simulation / Pipeline Verification):** Toàn bộ trọng số trong `Models/` (`fall_lstm_best.pt`, `fall_lstm.onnx`, `fall_lstm_rv1106.rknn`) và các biểu đồ/báo cáo trong `Runs/` hiện tại được huấn luyện trên **dữ liệu giả lập** nhằm kiểm thử tính thông suốt của luồng xử lý (PyTorch $\rightarrow$ ONNX $\rightarrow$ RKNN INT8). Không tải các file trọng số này về để suy luận thực tế cho đến khi cập nhật bộ dữ liệu video té ngã chuẩn.

## 1. Tổng quan kiến trúc

Module này chịu trách nhiệm trích xuất đặc trưng khung xương, huấn luyện mạng phân loại chuỗi thời gian và lượng tử hóa mô hình để triển khai trên NPU của bo mạch **Luckfox Pico Max (RV1106)**:

* **Trích xuất khung xương:** Sử dụng `YOLOv8n-pose` lấy tọa độ 17 khớp chuẩn COCO + Bounding Box.
* **Vector đặc trưng (`38 chiều / frame`):** Gồm 34 đặc trưng hình học chuẩn hóa bất biến tỷ lệ (dời gốc về tâm hông, chia cho chiều cao BBox) và 4 đặc trưng động học vật lý (`dy_hip`, `dx_hip`, `theta`, `d_theta`).
* **Kiến trúc mạng (`FallLSTM`):** Stacked LSTM 2 tầng hình phễu (`38 -> 64 -> 32 -> 1`, tổng cộng **39,201** tham số), cửa sổ trượt `SEQ_LEN = 20` khung hình, đầu ra là giá trị Logit thô (ngưỡng quyết định `FALL_LOGIT_THRESH = 1.3863` tương ứng xác suất `0.80`).
* **Tài liệu kỹ thuật chi tiết:** Xem thêm tại `../Docs/AI_Models/Detected_Fall/02_LSTM_Architecture_and_Feature_Engineering.md`.

Các script hỗ trợ quá trình huấn luyện mô hình xem tại [Src/](./Src/) và các đặc tả cho quá trình này xem [tại đây](../Docs/AI_Models/Detected_Fall/)

---

## 2. Cấu trúc thư mục

```text
Fall_Detection_Training/
├── Config/
│   ├── __init__.py
│   └── Config.py             # Quản lý tập trung toàn bộ đường dẫn & siêu tham số
├── Data/
│   ├── Raw_Videos/           # Video đầu vào chia theo 2 lớp (bỏ qua khi push Git)
│   │   ├── Fall/
│   │   └── Normal/
│   └── Processed/            # Mảng đặc trưng .npy sau tiền xử lý (bỏ qua khi push Git)
├── Models/                   # Trọng số xuất ra (.pt, .onnx, .rknn)
├── Runs/                     # Log huấn luyện (.csv), Classification Report & biểu đồ (.png)
├── Src/                      # Mã nguồn pipeline (xem chi tiết tại Src/README.md)
├── __init__.py
└── README.md
```

---

## 3. Hướng dẫn vận hành Pipeline

Tất cả các lệnh dưới đây được thực thi từ **thư mục gốc của dự án** (`VitalGuard_Multimodal_EdgeAI/`).

### Bước 1: Chuẩn bị dữ liệu video (Khi triển khai dữ liệu thật)
Đặt các đoạn video ngắn vào đúng thư mục phân lớp tương ứng (hỗ trợ `.mp4`, `.avi`, `.mov`, `.mkv`):
* Video chứa hành động té ngã $\rightarrow$ `Fall_Detection_Training/Data/Raw_Videos/Fall/`
* Video sinh hoạt bình thường (đi, đứng, ngồi, cúi người...) $\rightarrow$ `Fall_Detection_Training/Data/Raw_Videos/Normal/`

### Bước 2: Trích xuất đặc trưng (`~/.venv-py311`)
Chạy `YOLOv8n-pose` (tự động tải `yolov8n-pose.pt` vào `Models/` nếu chưa có), tính vector 38 chiều và cắt cửa sổ trượt `20 frames`:
```bash
PYTHONPATH=$(pwd) ~/.venv-py311/bin/python Fall_Detection_Training/Src/Extract_Dataset.py
```

### Bước 3: Huấn luyện mô hình LSTM (`~/.venv-py311`)
Huấn luyện mạng `FallLSTM`, lưu trọng số tốt nhất theo chỉ số `Val F1-Score` vào `Models/fall_lstm_best.pt` và xuất toàn bộ biểu đồ đánh giá vào `Runs/`:
```bash
PYTHONPATH=$(pwd) ~/.venv-py311/bin/python Fall_Detection_Training/Src/Train.py
```
*(Ghi chú: Nếu chưa có file `.npy` trong `Data/Processed/`, script sẽ tự động chạy 10 epoch với dữ liệu giả lập để kiểm tra luồng).*

### Bước 4: Xuất đồ thị ONNX tĩnh (`~/.venv-py311`)
Chuyển đổi trọng số PyTorch sang `Models/fall_lstm.onnx` với kích thước đầu vào khóa cứng `(1, 20, 38)` và `opset=12`:
```bash
PYTHONPATH=$(pwd) ~/.venv-py311/bin/python Fall_Detection_Training/Src/Export_ONNX.py
```

### Bước 5: Lượng tử hóa INT8 & Biên dịch sang RKNN (`Tools/.venv-rknn`)
Sử dụng `rknn-toolkit2` để lượng tử hóa INT8 và xuất file nhị phân `Models/fall_lstm_rv1106.rknn` sẵn sàng nạp cho bo mạch Luckfox:
```bash
PYTHONPATH=$(pwd) ./Tools/.venv-rknn/bin/python Fall_Detection_Training/Src/Convert_RKNN.py
```