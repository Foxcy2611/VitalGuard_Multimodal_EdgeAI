# Custom Board Definition: ESP32-S3-N16R8V

Thư mục này lưu file cấu hình phần cứng (`esp32-s3-n16r8v.json`) dành cho module **ESP32-S3-WROOM-1-N16R8V** (16MB Quad/Octal Flash, 8MB Octal PSRAM) sử dụng trong PlatformIO.

## Hướng dẫn tích hợp vào PlatformIO

Để PlatformIO nhận diện board này trên máy mới, copy file `esp32-s3-n16r8v.json` vào **1 trong 2 vị trí** sau:

1. **Dùng chung cho toàn bộ các dự án trên máy (Khuyên dùng):**
   - **Linux / macOS:** `~/.platformio/platforms/espressif32/boards/`
   - **Windows:** `C:\Users\<Ten_User>\.platformio\platforms\espressif32\boards\`

2. **Chỉ dùng riêng cho dự án hiện tại:**
   - Copy vào thư mục `boards/` nằm ngang hàng với file `platformio.ini`.

## Khai báo trong `platformio.ini`

```ini
[env:esp32-s3-n16r8v]
platform = espressif32
board = esp32-s3-n16r8v
framework = arduino