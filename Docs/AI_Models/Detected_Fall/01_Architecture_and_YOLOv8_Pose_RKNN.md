# Quy trình Phát hiện Té ngã (Fall Detection) — Kiến trúc & YOLOv8n-Pose RKNN

## 1. Quy tắc kiến trúc hai giai đoạn

Hệ thống phát hiện té ngã trên Luckfox Pico Max (RV1106) được thiết kế theo mô hình **2 giai đoạn nối tiếp (Two-Stage Sequential AI)**:
* **Model 1 — YOLOv8n-Pose (chạy trên NPU):** Trích xuất tọa độ 17 điểm khớp xương (Keypoints) của người từ khung hình camera.
* **Model 2 — LSTM tự train (chạy trên CPU):** Phân tích chuỗi biến thiên động học theo thời gian để phân loại hành vi té ngã.

> **Nguyên tắc cốt lõi:** **OUTPUT của Model 1** (chuỗi vector đặc trưng 17 khớp xương) chính là **INPUT của Model 2**.

---

## 2. Vai trò của vận tốc ($\Delta y$) và chuỗi 20 frame

### Bẫy học vẹt của dáng tĩnh (Static Pose Trap)

Khác với nhận diện cử chỉ tay (chỉ cần nhìn 1 khung hình tĩnh là phân biệt được ngón trỏ với nắm đấm), bài toán toàn thân người gặp phải hiện tượng trùng lặp hình học:
> Tư thế *"nằm bệt trên sàn sau khi ngã"* có hình học 17 điểm khớp gần như giống hệt tư thế *"từ từ nằm xuống nệm/giường"* hoặc *"cúi gập người buộc dây giày"*. Nếu chỉ đưa tọa độ tĩnh của từng frame đơn lẻ, mô hình sẽ học vẹt quy luật *"cứ nằm ngang là ngã"* và gây báo động giả liên tục.

### Động học vật lý qua vận tốc ($\Delta y$) và góc nghiêng ($\theta$)
Khi đưa thêm **vận tốc rơi theo trục dọc của tâm hông ($\Delta y_{\text{HIP}}$)** và **tốc độ biến thiên góc nghiêng trục vai–hông ($\Delta \theta$)** vào cửa sổ trượt **20 frame (~1.5 giây)**, mạng LSTM buộc phải học đúng diễn biến vật lý của một cú ngã thực tế:
* **Giai đoạn 1 (Rơi tự do):** Tâm hông hạ độ cao đột ngột, vận tốc $\Delta y_{\text{HIP}}$ tăng vọt trong khoảng `0.3 – 0.5 giây` (trong khi ngồi xuống ghế hay nằm lên giường có $\Delta y_{\text{HIP}}$ rất nhỏ).
* **Giai đoạn 2 (Xoay trục cơ thể):** Góc thân người $\theta$ xoay nhanh từ phương thẳng đứng sang nằm ngang gần $90^\circ$.
* **Giai đoạn 3 (Bất động sau va chạm):** Vận tốc của toàn bộ 17 khớp xương giảm về gần $0$ duy trì ở các frame cuối chuỗi.

---

## 3. Triển khai Model 1: YOLOv8n-Pose sang RKNN INT8

### Thành phần mã nguồn từ Rockchip (`rknn_model_zoo`)
Lựa chọn `YOLOv8n-pose` vì cân bằng tốt giữa tốc độ NPU RV1106 và độ chính xác 17 khớp. Bốn thành phần chính được rút ra từ kho mẫu Rockchip:
* `model/download_model.sh`: Kéo file `yolov8n-pose.onnx` đã được Rockchip tinh chỉnh lại phần đầu ra (Head) tương thích hoàn toàn với phần cứng NPU.
* `python/convert.py`: Script tham khảo quy trình gọi `rknn-toolkit2` trên Ubuntu PC để lượng tử hóa `.onnx` sang `.rknn` (INT8) cho chip `rv1106`.
* `python/yolov8_pose.py`: Chạy mô phỏng kiểm tra trên PC xem sau khi ép INT8 thì 17 điểm khớp có bị lệch tọa độ hay không trước khi nạp xuống mạch.
* `cpp/` (`main.cc`, `postprocess.cc`): Bộ code C++ gọi thư viện NPU (`librknnmrt`), giải mã tensor đầu ra thành 17 khớp xương và vẽ khung lên ảnh, kèm `build-linux.sh` để cross-compile sang ARM.

### Quy trình thực hiện trên Ubuntu PC

```bash
# Đứng tại thư mục gốc dự án: ~/Dev_Workspace/VitalGuard_Multimodal_EdgeAI

# 1. Vào Tools/, clone khung rknn_model_zoo v1.6.0 và rút riêng mẫu yolov8_pose
cd Tools
git clone --depth 1 --branch v1.6.0 https://github.com/airockchip/rknn_model_zoo.git
cd rknn_model_zoo
git fetch --depth 1 origin main
git checkout FETCH_HEAD -- examples/yolov8_pose
cd ..

# 2. Kích hoạt môi trường ảo .venv-rknn và khóa NumPy < 2 (tránh crash ABI với RKNN 1.6.0)
source .venv-rknn/bin/activate
pip install --no-cache-dir "numpy<2"

# 3. Tải file yolov8n-pose.onnx chuẩn của Rockchip
cd rknn_model_zoo/examples/yolov8_pose/model
chmod +x download_model.sh && ./download_model.sh

# 4. Lượng tử hóa INT8 sang .rknn cho chip RV1106
cd ../python
echo "../model/bus.jpg" > ../model/dataset.txt
python -c 'from rknn.api import RKNN; r=RKNN(); r.config(mean_values=[[0,0,0]], std_values=[[255,255,255]], target_platform="rv1106"); r.load_onnx("../model/yolov8n-pose.onnx"); r.build(do_quantization=True, dataset="../model/dataset.txt"); r.export_rknn("../model/yolov8n_pose_rv1106.rknn")'

# 5. Copy thành phẩm vào thư mục triển khai của Luckfox_Vision_Hub và dọn .git con
cp ../model/yolov8n_pose_rv1106.rknn ~/Dev_Workspace/VitalGuard_Multimodal_EdgeAI/Luckfox_Vision_Hub/Models/
rm -rf ~/Dev_Workspace/VitalGuard_Multimodal_EdgeAI/Tools/rknn_model_zoo/.git
```