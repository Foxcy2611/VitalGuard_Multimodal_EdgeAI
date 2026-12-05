# Hướng dẫn Tổ chức CMake & Cross-Compile (LuckFox RV1106)

Tài liệu này mô tả cách tổ chức hệ thống build CMake + Ninja cho module `Luckfox_Vision_Hub`, quy tắc tái sử dụng bộ công cụ `Tools/` cho các dự án độc lập bên ngoài workspace và danh sách lệnh build/clean chuẩn.

---

## 1. Kiến trúc tổ chức CMake trong dự án

Hệ thống build được tách làm **2 tầng độc lập** để tách biệt công cụ dùng chung của phần cứng và cấu hình riêng của từng ứng dụng:

```text
VitalGuard_Multimodal_EdgeAI/
├── Tools/                                     # Tầng 1: Công cụ & thư viện dùng chung
│   ├── arm-rockchip830-linux-uclibcgnueabihf/ # Cross-compiler GCC 8.3 (ARMv7 uClibc)
│   ├── opencv-mobile/                         # OpenCV 5.1.0 static (.a) cho RV1106
│   ├── rknn_model_zoo/3rdparty/               # Header & .so của rknpu2, librga, stb_image
│   └── toolchains/
│       └── luckfox-rv1106.cmake               # File cấu hình compiler & cờ phần cứng RV1106
│
└── Luckfox_Vision_Hub/                        # Tầng 2: Cấu hình riêng của module Vision
    ├── CMakeLists.txt                         # Khai báo thư viện liên kết & target vision_hub
    ├── CMakePresets.json                      # Chuẩn hóa generator Ninja & cấu hình Release/Debug
    ├── Inc/
    └── Src/
```

### Vai trò từng thành phần

* **`Tools/toolchains/luckfox-rv1106.cmake`:** Khai báo trình biên dịch `arm-rockchip830-linux-uclibcgnueabihf`, bật tập lệnh phần cứng Cortex-A7 (`-march=armv7-a -mfpu=neon-vfpv4 -mfloat-abi=hard`), nhúng tĩnh `libstdc++` và bật `-Wl,--gc-sections` để cắt bỏ mã thừa từ `opencv-mobile`.
* **`Luckfox_Vision_Hub/CMakeLists.txt`:** Gom mã nguồn bằng `file(GLOB ... CONFIGURE_DEPENDS)` (để Ninja tự nhận diện khi thêm file `.cpp` mới), xuất `compile_commands.json` cho IDE và liên kết `rknnmrt`, `rga`, `${OpenCV_LIBS}`.
* **`Luckfox_Vision_Hub/CMakePresets.json`:** Rút gọn cú pháp gọi CMake, ép sử dụng generator **Ninja** và xuất kết quả tách biệt vào `build/arm-release` hoặc `build/arm-debug`.

---

## 2. Lưu ý khi dùng chung `Tools/` cho các dự án ngoài workspace

Khi tạo một project C++ mới cho LuckFox Pico nằm **bên ngoài** thư mục `VitalGuard_Multimodal_EdgeAI`, cần tuân thủ 4 nguyên tắc sau để tránh lỗi đường dẫn và xung đột thư viện:

1. **Không hardcode đường dẫn tương đối `../Tools`:**
   File `Tools/toolchains/luckfox-rv1106.cmake` đã dùng `get_filename_component(TOOLS_ROOT "${CMAKE_CURRENT_LIST_DIR}/.." ABSOLUTE)` nên tự suy ra được gốc thư mục `Tools/` dù được gọi từ bất kỳ đâu. Trong `CMakeLists.txt` của dự án mới, hãy nhận đường dẫn qua biến cache `TOOLS_DIR` (hoặc biến môi trường `$ENV{LUCKFOX_TOOLS_DIR}`) thay vì viết cứng `../Tools`.
2. **Trỏ trực tiếp file toolchain hoặc dùng Symlink:**
   * **Cách 1 (Truyền tham số):** Gọi CMake kèm đường dẫn tuyệt đối tới file toolchain:
```bash
cmake -S . -B build -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE=/home/chien/Dev_Workspace/VitalGuard_Multimodal_EdgeAI/Tools/toolchains/luckfox-rv1106.cmake \
  -DTOOLS_DIR=/home/chien/Dev_Workspace/VitalGuard_Multimodal_EdgeAI/Tools
```
   * **Cách 2 (Dùng Symlink — khuyên dùng nếu dùng `CMakePresets.json`):** Tạo liên kết mềm tại thư mục gốc của project mới:
```bash
ln -s /home/chien/Dev_Workspace/VitalGuard_Multimodal_EdgeAI/Tools ./Tools
```
     Khi đó, project mới có thể dùng nguyên mẫu `CMakePresets.json` của `Luckfox_Vision_Hub` mà không cần sửa đường dẫn.
3. **Bắt buộc dùng `NO_DEFAULT_PATH` khi tìm thư viện bên thứ ba:**
   Khi gọi `find_package(OpenCV ...)` hoặc tìm thư viện ngoài, luôn kèm cờ `PATHS "${TOOLS_DIR}/..." NO_DEFAULT_PATH` để ngăn CMake nhận nhầm thư viện x86_64 cài sẵn trên máy Ubuntu host.
4. **Kiểm soát chuẩn `uClibc` vs `glibc`:**
   Mọi thư viện `.a` hoặc `.so` bổ sung thêm cho dự án ngoài bắt buộc phải biên dịch bằng toolchain `arm-rockchip830-linux-uclibcgnueabihf`. Tuyệt đối không lấy thư viện trong `rknn_model_zoo/3rdparty/.../armhf` (không có hậu tố `uclibc`) vì sẽ gây lỗi ABI khi link.

---

## 3. Các lệnh Build, Clean & Kiểm tra Binary

*(Các lệnh dưới đây thực hiện tại thư mục `VitalGuard_Multimodal_EdgeAI/Luckfox_Vision_Hub`)*

### Cấu hình & Biên dịch (Configure & Build)

```bash
# 1. Build bản Release (tối ưu tốc độ chạy trên board)
cmake --preset arm-release
cmake --build --preset arm-release

# 2. Build bản Debug (kèm symbol để debug với gdb)
cmake --preset arm-debug
cmake --build --preset arm-debug
```

*(Nếu đứng ở thư mục gốc `VitalGuard_Multimodal_EdgeAI`, thêm cờ `--source-dir Luckfox_Vision_Hub` vào sau lệnh `cmake`).*

### Các mức dọn dẹp (Clean)

```bash
# Mức 1: Xóa các file .o và binary đã biên dịch (giữ nguyên cache cấu hình CMake/Ninja)
cmake --build --preset arm-release --target clean

# Mức 2: Dọn dẹp và biên dịch lại toàn bộ trong 1 lệnh
cmake --build --preset arm-release --clean-first

# Mức 3 (Hard Clean): Xóa sạch thư mục build (dùng khi sửa CMakePresets.json, đổi toolchain hoặc lỗi cache)
rm -rf build/
```

### Kiểm tra file thực thi trước khi nạp lên LuckFox

```bash
# 1. Xác nhận đúng kiến trúc ARM 32-bit và trình nạp ld-uClibc.so.0
file build/arm-release/vision_hub

# 2. Kiểm tra danh sách thư viện động (.so) yêu cầu trên board
# (Chỉ được phép xuất hiện librknnmrt.so, librga.so và các thư viện chuẩn uClibc; không được có libopencv_*.so)
../Tools/arm-rockchip830-linux-uclibcgnueabihf/bin/arm-rockchip830-linux-uclibcgnueabihf-readelf -d build/arm-release/vision_hub | grep NEEDED
```