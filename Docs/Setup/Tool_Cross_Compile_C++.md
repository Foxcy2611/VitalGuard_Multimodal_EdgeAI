# Chuẩn bị Công cụ Cross-Compile C++ (Luckfox Pico Max — RV1106)

Tài liệu này hướng dẫn thiết lập 3 thành phần cần thiết trong `Tools/` để biên dịch chéo và chạy `Luckfox_Vision_Hub` trên bo mạch Luckfox Pico Max (RV1106) từ máy chủ Ubuntu x86_64:

- **`opencv-mobile/`** — bản OpenCV rút gọn, tối ưu riêng cho RV1106; dùng để xử lý ảnh và khung hình cơ bản (đọc ảnh, thao tác ma trận, chuyển đổi và vẽ lên ảnh) mà không làm nặng file chạy hay tốn RAM trên bo nhúng.
- **`arm-rockchip830-linux-uclibcgnueabihf/`** — bộ trình biên dịch chéo (cross-compiler GCC 8.3.0 kèm thư viện chuẩn uClibc); dùng để dịch mã nguồn C++17 trên máy Ubuntu x86_64 thành file thực thi ARMv7 chạy trực tiếp trên Linux nhúng của Luckfox.
- **`rknn_model_zoo/`** — được lấy về chủ yếu để dùng bộ header và thư viện động (`.so`) gồm **`rknpu2`** (giao tiếp với NPU để nạp và chạy model `.rknn` lượng tử hóa INT8) và **`librga`** (gọi bộ tăng tốc phần cứng 2D RGA để resize, cắt và đổi hệ màu ảnh nhanh, giảm tải cho CPU).

Sau khi làm xong các bước bên dưới, các thành phần phục vụ build C++ trong `Tools/` sẽ có cấu trúc:

```text
Tools/
├── arm-rockchip830-linux-uclibcgnueabihf/  # [Copy từ SDK] Toolchain GCC 8.3.0
│   └── bin/
│       └── arm-rockchip830-linux-uclibcgnueabihf-g++
├── opencv-mobile/                          # [Tải .zip] OpenCV cho RV1106
│   └── lib/cmake/opencv4/
├── rknn_model_zoo/                         # [git clone] Thư viện NPU & RGA
│   └── 3rdparty/
│       ├── librga/Linux/armhf_uclibc/
│       └── rknpu2/Linux/armhf-uclibc/
└── toolchains/                             # (Có sẵn trong repo)
    └── luckfox-rv1106.cmake
```

> **Lưu ý:** Các thư mục công cụ và thư viện tải hoặc copy về ở trên đều nằm trong `.gitignore` để tránh đẩy file dung lượng lớn lên Git. Trong `Tools/`, chỉ theo dõi trên Git các file cấu hình và tài liệu (`README.md`, `toolchains/luckfox-rv1106.cmake`).
---

## 1. Tải và Giải nén `opencv-mobile`

Tại thư mục gốc của dự án (`VitalGuard_Multimodal_EdgeAI/`), tải bản phát hành mới nhất của `opencv-mobile` đã tối ưu riêng cho dòng chip Rockchip RV1106 (Luckfox Pico):

```bash
URL=$(curl -s https://api.github.com/repos/nihui/opencv-mobile/releases/latest | grep -oE 'https://[^"]+luckfox-pico\.zip' | head -n 1)

wget -O /tmp/opencv-mobile-luckfox.zip "$URL"

unzip -q /tmp/opencv-mobile-luckfox.zip -d Tools/

mv Tools/opencv-mobile-*-luckfox-pico Tools/opencv-mobile

rm /tmp/opencv-mobile-luckfox.zip

ls Tools/opencv-mobile/lib/cmake/opencv4
```

---

## 2. Sao chép Toolchain ARMv7 uClibc & Thư viện RKNN / RGA

Từ thư mục SDK `luckfox-pico` đã cài đặt trên máy, sao chép trình biên dịch chéo và bộ thư viện runtime `rknpu2` / `librga` vào `Tools/`:

```bash
# 1. Copy toolchain ARMv7 uClibc (GCC 8.3.0) từ SDK vào Tools/
cp -r ~/Dev_Workspace/Luckfox_Pico_Max_Workspace/luckfox-pico/tools/linux/toolchain/arm-rockchip830-linux-uclibcgnueabihf Tools/

# 2. Copy hoặc clone rknn_model_zoo (cung cấp header & thư viện .so cho NPU RKNN2 và RGA)
git clone --depth 1 https://github.com/airockchip/rknn_model_zoo.git Tools/rknn_model_zoo```

---

## 3. Kiểm tra Cấu trúc `Tools/` & Trình biên dịch

Chạy lệnh kiểm tra phiên bản trình biên dịch chéo và sự tồn tại của 3 thư mục thư viện cốt lõi tại VitalGuard/:

```bash
./Tools/arm-rockchip830-linux-uclibcgnueabihf/bin/arm-rockchip830-linux-uclibcgnueabihf-g++ --version

ls -d \
    Tools/opencv-mobile/lib/cmake/opencv4 \
    Tools/rknn_model_zoo/3rdparty/rknpu2/Linux/armhf-uclibc \
    Tools/rknn_model_zoo/3rdparty/librga/Linux/armhf_uclibc
```

### Kết quả đầu ra cần đạt

```text
arm-rockchip830-linux-uclibcgnueabihf-g++ (crosstool-NG 1.24.0...) 8.3.0
Tools/opencv-mobile/lib/cmake/opencv4
Tools/rknn_model_zoo/3rdparty/librga/Linux/armhf_uclibc
Tools/rknn_model_zoo/3rdparty/rknpu2/Linux/armhf-uclibc
```

---

## 4. Biên dịch Chéo `Luckfox_Vision_Hub`

Sau khi đủ bộ công cụ trong `Tools/`, tiến hành cấu hình và biên dịch file thực thi ARMv7 cho bo mạch Luckfox Pico Max:

```bash
cd Luckfox_Vision_Hub
cmake --preset luckfox-rv1106
cmake --build --preset luckfox-rv1106
```