# Chuẩn bị Công cụ Chuyển đổi RKNN-Toolkit2 (Luckfox Pico Max — RV1106)

Tài liệu này hướng dẫn thiết lập 2 thành phần cần thiết trong `Tools/` để chuyển đổi và lượng tử hóa mô hình `ONNX -> RKNN` (INT8) chạy trên NPU của Luckfox Pico Max (RV1106):

- **`.venv-rknn/`** — môi trường ảo Python tách biệt riêng cho việc convert model từ `.onnx` sang `.rknn` phù hợp cho Luckfox 
- **`rknn-toolkit2-v1.6.0/`** — bộ công cụ RKNN-Toolkit2 bản 1.6.0 lấy từ GitHub (`rockchip-linux/rknn-toolkit2`), chứa danh sách thư viện phụ thuộc (`requirements_*.txt`) và gói cài đặt `.whl` khớp với **RKNN Runtime 1.6.0** đang chạy trên bo mạch Luckfox để hỗ trợ `venv-rknn` convert model.

Sau khi làm xong các bước bên dưới, các thành phần phục vụ chuyển đổi model RKNN trong `Tools/` sẽ có cấu trúc:

```text
Tools/
├── .venv-rknn/                      # [python3 -m venv] Môi trường ảo Python cho RKNN
└── rknn-toolkit2-v1.6.0/            # [git clone -b v1.6.0] Đã xóa .git con
    └── rknn-toolkit2/
        └── packages/
            ├── requirements_cp310-1.6.0.txt
            └── rknn_toolkit2-1.6.0*.whl
```

> **Lưu ý:**
> - **Toàn bộ các lệnh dưới đây chạy trên máy Ubuntu x86_64**, không chạy qua SSH vào Luckfox.
> - **Phiên bản ưu tiên:** Luckfox đang dùng **RKNN Runtime 1.6.0**, nên giữ đúng **RKNN-Toolkit2 1.6.0** để tránh lỗi lệch phiên bản khi nạp model trên bo mạch.
> - **Git:** Cả `.venv-rknn/` và `rknn-toolkit2-v1.6.0/` đều nằm trong `.gitignore` để tránh đẩy file nặng và môi trường ảo lên kho lưu trữ.

## 1. Tạo môi trường RKNN riêng

Ubuntu 22.04 mặc định dùng `python3` bản **3.10 (`cp310`)** — bộ `RKNN-Toolkit2 1.6.0` hỗ trợ chính thức cả `cp310` lẫn `cp311` nên dùng thẳng `python3` hệ thống để tránh lỗi thiếu `python3.11`.

```bash
cd ~/Dev_Workspace/VitalGuard_Multimodal_EdgeAI/Tools

# Tạo 1 venv lấy tên là .venv-rknn
python3 -m venv .venv-rknn

source .venv-rknn/bin/activate

python -m pip install --upgrade pip --no-cache-dir
```

> Nếu báo thiếu module `venv`, chạy `sudo apt update && sudo apt install -y python3-venv` rồi tạo lại. Môi trường TensorFlow/Keras hay PyTorch dùng để train model vẫn giữ tách biệt bên ngoài venv này.

Bật / tắt nhanh môi trường tại thư mục `Tools/`:

```bash
# Bật
source ~/Dev_Workspace/VitalGuard_Multimodal_EdgeAI/Tools/.venv-rknn/bin/activate

# Tắt
deactivate
```

## 2. Lấy bộ RKNN-Toolkit2 1.6.0 (bỏ `.git` tránh repo lồng nhau)

```bash
cd ~/Dev_Workspace/VitalGuard_Multimodal_EdgeAI/Tools

git clone --depth 1 -b v1.6.0 \
  https://github.com/rockchip-linux/rknn-toolkit2.git \
  rknn-toolkit2-v1.6.0

# Xóa thư mục .git con để tránh xung đột với repo chính VitalGuard
rm -rf rknn-toolkit2-v1.6.0/.git
```

## 3. Cài dependency tối giản (bỏ `torch` và `tensorflow`)

```bash
cd ~/Dev_Workspace/VitalGuard_Multimodal_EdgeAI/Tools

PY_TAG=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")

REQ="rknn-toolkit2-v1.6.0/rknn-toolkit2/packages/requirements_${PY_TAG}-1.6.0.txt"

grep -vE '^(torch|tensorflow)==' "$REQ" > /tmp/rknn-requirements.txt

python -m pip install --no-cache-dir -r /tmp/rknn-requirements.txt
```

Vì chỉ dùng venv này để chuyển đổi `ONNX -> RKNN` (việc train làm ở môi trường riêng), tạm loại bỏ `torch` và `tensorflow` giúp tiết kiệm vài GB ổ cứng. Nếu lúc convert báo thiếu gói phụ nào thì cài bổ sung theo lỗi thực tế.

## 4. Cài RKNN-Toolkit2 từ file `.whl`

```bash
cd ~/Dev_Workspace/VitalGuard_Multimodal_EdgeAI/Tools

PY_TAG=$(python -c "import sys; print(f'cp{sys.version_info.major}{sys.version_info.minor}')")

WHL=$(find rknn-toolkit2-v1.6.0/rknn-toolkit2/packages -name "*${PY_TAG}*linux_x86_64.whl" | head -n 1)

echo "Đang cài file: $WHL"

python -m pip install --no-cache-dir --no-deps "$WHL"
```

> Cờ `--no-deps` ngăn `pip` tự tải lại PyTorch/TensorFlow; tự động lọc đúng kiến trúc `linux_x86_64` trên PC.

## 5. Kiểm tra import RKNN

```bash
python -m pip show rknn-toolkit2

python -c 'from rknn.api import RKNN; print("RKNN 1.6.0 OK")'
```

Khi đã in ra `RKNN 1.6.0 OK` là xong.

## 6. Dùng lại & Dọn dẹp dung lượng

```bash
# Lần sau chỉ cần kích hoạt lại:
source ~/Dev_Workspace/VitalGuard_Multimodal_EdgeAI/Tools/.venv-rknn/bin/activate

# Khi làm xong:
deactivate

# Xóa cache pip nếu cần giải phóng bộ nhớ:
pip cache purge
```