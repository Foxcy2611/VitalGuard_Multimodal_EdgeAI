# `Src/` — Mã nguồn Pipeline Huấn luyện & Đóng gói Mô hình

Thư mục chứa các module Python thực hiện toàn bộ quy trình từ trích xuất đặc trưng khung xương, huấn luyện mạng LSTM cho tới lượng tử hóa mô hình sang định dạng RKNN cho chip **RV1106**.

## Chức năng từng file

| File | Vai trò & Chức năng | Đầu vào $\rightarrow$ Đầu ra | Môi trường |
| :--- | :--- | :--- | :--- |
| **`Feature_Extractor.py`** | Lõi toán học trích xuất vector đặc trưng **38 chiều** cho từng khung hình (34 tọa độ hình học chuẩn hóa theo tâm hông và chiều cao BBox + 4 đặc trưng động học `dy_hip`, `dx_hip`, `theta`, `d_theta`). | Keypoints `(17, 3)` + BBox `(4,)` $\rightarrow$ Vector `(38,)` | `~/.venv-py311` |
| **`Extract_Dataset.py`** | Quét video thô, chạy `YOLOv8n-pose` lấy 17 khớp xương, gọi `Feature_Extractor.py` và cắt thành các cửa sổ trượt `20 frames` (chia tập Train/Val theo cấp độ file video). | `Data/Raw_Videos/{Fall,Normal}/*.mp4` $\rightarrow$ `Data/Processed/{X,y}_{train,val}.npy` | `~/.venv-py311` |
| **`Model.py`** | Định nghĩa kiến trúc mạng **Stacked LSTM 2 tầng** (`38 -> 64 -> 32 -> 1`, 39,201 tham số), trả về giá trị Logit thô để tối ưu suy luận biên. | Tensor `(Batch, 20, 38)` $\rightarrow$ Logit `(Batch, 1)` | `~/.venv-py311` |
| **`Train.py`** | Huấn luyện mạng `FallLSTM` với bộ giám sát (Checkpoint, Backup/Restore, CSVLogger, LR Scheduler, TerminateOnNaN) và xuất báo cáo, biểu đồ đánh giá. *(Tự chạy dữ liệu giả lập nếu chưa có file `.npy`)*. | `Data/Processed/*.npy` $\rightarrow$ `Models/fall_lstm_best.pt` + `Runs/*` | `~/.venv-py311` |
| **`Export_ONNX.py`** | Chuyển đổi trọng số PyTorch tốt nhất sang đồ thị ONNX tĩnh (`opset=12`, kích thước đầu vào khóa cứng `(1, 20, 38)`). | `Models/fall_lstm_best.pt` $\rightarrow$ `Models/fall_lstm.onnx` | `~/.venv-py311` |
| **`Convert_RKNN.py`** | Lượng tử hóa INT8 kèm tập mẫu hiệu chuẩn (Calibration) và biên dịch sang định dạng NPU Rockchip RV1106, đồng thời chạy kiểm thử trên simulator. | `Models/fall_lstm.onnx` $\rightarrow$ `Models/fall_lstm_rv1106.rknn` | `Tools/.venv-rknn` |

## Luồng xử lý dữ liệu

```text
Raw Videos (.mp4)
   │
   ▼  [Extract_Dataset.py + Feature_Extractor.py]
Processed Windows (.npy)  ──▶  (Batch, 20, 38)
   │
   ▼  [Train.py + Model.py]
Best Weights (.pt) + Evaluation Artifacts (Runs/)
   │
   ▼  [Export_ONNX.py]
Static Graph (.onnx)
   │
   ▼  [Convert_RKNN.py]
Quantized INT8 Edge Model (fall_lstm_rv1106.rknn)