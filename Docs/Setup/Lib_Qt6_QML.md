# Cài đặt Môi trường & Thư viện Qt6 / QML (Ubuntu 22.04)

Khác với Windows, trên môi trường Ubuntu Linux không bắt buộc phải cài đặt IDE nặng như Qt Creator. Toàn bộ giao diện `Qt6_Monitoring_Console` được tổ chức và biên dịch trực tiếp bằng **CMake** thông qua các gói thư viện phát triển chính thức của Qt6.

---

## 1. Công cụ Biên dịch (CMake & Build Essentials)

Cài đặt trình biên dịch C++17, CMake và Ninja để hỗ trợ cấu hình qua `CMakePresets.json`:

```bash
sudo apt update && sudo apt install -y \
    build-essential \
    cmake \
    ninja-build \
    git
```

---

## 2. Bộ Thư viện Cốt lõi Qt6 & Module Đồ họa QML

Cài đặt đầy đủ thư viện lõi Qt6, QML Engine, Qt Quick Controls/Layouts, Multimedia (phát còi cảnh báo âm thanh) và các gói tương thích đồ họa:

```bash
sudo apt update && sudo apt install -y \
    qt6-base-dev \
    qt6-declarative-dev \
    qt6-declarative-dev-tools \
    qt6-multimedia-dev \
    qml6-module-qtqml \
    qml6-module-qtqml-models \
    qml6-module-qtqml-workerscript \
    qml6-module-qtquick \
    qml6-module-qtquick-controls \
    qml6-module-qtquick-layouts \
    qml6-module-qtquick-templates \
    qml6-module-qtquick-window \
    qml6-module-qtmultimedia \
    qml6-module-qt5compat-graphicaleffects \
    libqt6core5compat6-dev \
    libqt6charts6-dev \
    libqt6serialport6-dev \
    libqt6svg6-dev
```

---

## 3. Thư viện Đồ họa Tầng thấp (OpenGL / EGL / XKB)

Cài đặt các thư viện hiển thị cửa sổ X11/OpenGL bắt buộc để tránh lỗi thiếu plugin nền tảng hoặc thiếu header `GL/gl.h` khi biên dịch Qt Quick trên Ubuntu:

```bash
sudo apt install -y \
    libgl-dev \
    libopengl-dev \
    libegl-dev \
    libxkbcommon-dev \
    libxkbcommon-x11-0 && sudo apt clean
```

---

## 4. Kiểm tra Môi trường & Biên dịch Thử

Xác nhận phiên bản CMake và công cụ QML đã sẵn sàng:

```bash
cmake --version
/usr/lib/qt6/bin/qmake --version
```

Biên dịch trạm giám sát `Qt6_Monitoring_Console`:

```bash
cd Qt6_Monitoring_Console
cmake --preset linux-release
cmake --build --preset linux-release
./build/linux-release/vitalguard_console
```