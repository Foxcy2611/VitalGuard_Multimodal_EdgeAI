# Chuẩn bị Công cụ Cross-Compile C++ (Luckfox Pico Max — RV1106)

Tài liệu hướng dẫn thiết lập bộ công cụ biên dịch chéo (`arm-rockchip830-linux-uclibcgnueabihf`) cùng các thư viện nhúng (`opencv-mobile`, `rknpu2`, `librga`) vào thư mục `Tools/` để biên dịch chương trình `Luckfox_Vision_Hub` từ máy chủ Ubuntu x86_64.

> **Lưu ý:** Toàn bộ nội dung nhị phân trong `Tools/` đã được loại trừ trong `.gitignore` (chỉ giữ lại các file `.gitkeep`), tránh đẩy các bộ SDK dung lượng lớn lên kho lưu trữ Git.

---

## 1. Tải và Giải nén `opencv-mobile`

Tại thư mục gốc của dự án (`VitalGuard_Multimodal_EdgeAI/`), tải bản phát hành mới nhất của `opencv-mobile` đã tối ưu riêng cho dòng chip Rockchip RV1106 (Luckfox Pico):

```bash
URL=$(curl -s [https://api.github.com/repos/nihui/opencv-mobile/releases/latest](https://api.github.com/repos/nihui/opencv-mobile/releases/latest) | grep -oE 'https://[^"]+luckfox-pico\.zip' | head -n 1)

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
git clone --depth 1 [https://github.com/airockchip/rknn_model_zoo.git](https://github.com/airockchip/rknn_model_zoo.git) Tools/rknn_model_zoo
```

---

## 3. Kiểm tra Cấu trúc `Tools/` & Trình biên dịch

Chạy lệnh kiểm tra phiên bản trình biên dịch chéo và sự tồn tại của 3 thư mục thư viện cốt lõi:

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