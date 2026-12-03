# Tools — Bộ công cụ chuyển đổi & triển khai Edge AI (RV1106)

Thư mục này chứa các công cụ phục vụ việc lượng tử hóa (Quantization) và triển khai mô hình AI lên board **Luckfox Pico Max (NPU RV1106)**. Toàn bộ thư mục được đưa vào `.gitignore` để giữ repository chính gọn nhẹ.

## Cấu trúc thành phần

1. **`.venv-rknn/`**
   * **Vai trò:** Môi trường ảo Python độc lập (`Python 3.10`) đã cài sẵn `rknn-toolkit2 v1.6.0` và các thư viện phụ thuộc tối giản.
   * **Mục đích:** Cô lập phiên bản thư viện cũ của Rockchip khỏi môi trường train AI (TensorFlow/PyTorch) trên máy Ubuntu.

2. **`rknn-toolkit2-v1.6.0/`**
   * **Vai trò:** Bộ SDK/bánh cài đặt (`.whl`) chính thức của Rockchip dùng để chuyển đổi mô hình từ định dạng trung gian (`.onnx`) sang định dạng nhị phân chạy trên phần cứng NPU (`.rknn` INT8).
   * **Mục đích:** Lưu trữ cục bộ gói cài đặt khớp phiên bản với RKNN Runtime `v1.6.0` trên board Luckfox.

3. **`rknn_model_zoo/`**
   * **Vai trò:** Kho mã nguồn mẫu chính chủ Rockchip (chứa các script tải model tối ưu, script `convert.py` và mã nguồn C++ tiền/hậu xử lý cho từng kiến trúc mạng như `yolov8_pose`).
   * **Mục đích:** Cung cấp sẵn quy trình chuẩn hóa và hàm giải mã đầu ra NPU cho bước trích xuất 17 điểm khớp xương.

## Thao tác nhanh

```bash
# Kích hoạt môi trường trước khi chạy script convert
source ~/Dev_Workspace/VitalGuard_Multimodal_EdgeAI/Tools/.venv-rknn/bin/activate

# Thoát môi trường sau khi hoàn tất
deactivate
```

> Xem hướng dẫn cài đặt chi tiết từ đầu tại: [`Docs/Down_RKNN_Toolkit2.md`](../Docs/Down_RKNN_Toolkit2.md)