cmake_minimum_required(VERSION 3.20)
project(Luckfox_Vision_Hub LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

add_compile_options(-Wall -Wextra)

# Đường dẫn thư mục Tools dùng chung (có thể ghi đè qua CMakePresets)
if(NOT DEFINED TOOLS_DIR)
    get_filename_component(TOOLS_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../Tools" ABSOLUTE)
endif()

# 1. RKNN Runtime & RGA phần cứng từ rknn_model_zoo
set(THIRDPARTY_DIR "${TOOLS_DIR}/rknn_model_zoo/3rdparty")
set(RKNN_INC_DIR   "${THIRDPARTY_DIR}/rknpu2/include")
set(RKNN_LIB_DIR   "${THIRDPARTY_DIR}/rknpu2/Linux/armhf-uclibc")
set(RGA_INC_DIR    "${THIRDPARTY_DIR}/librga/include")
set(RGA_LIB_DIR    "${THIRDPARTY_DIR}/librga/Linux/armhf_uclibc")
set(STB_INC_DIR    "${THIRDPARTY_DIR}/stb_image")

# 2. OpenCV-Mobile 5.1.0 (thư viện tĩnh .a tương thích uClibc)
set(OpenCV_DIR "${TOOLS_DIR}/opencv-mobile/lib/cmake/opencv5")
find_package(OpenCV REQUIRED CONFIG PATHS "${OpenCV_DIR}" NO_DEFAULT_PATH)

# 3. Tự động cập nhật danh sách file nguồn khi thêm .cpp mới với Ninja
file(GLOB SRC_FILES CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/Src/*.cpp")

add_executable(vision_hub ${SRC_FILES})

target_include_directories(vision_hub PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/Inc
    ${RKNN_INC_DIR}
    ${RGA_INC_DIR}
    ${STB_INC_DIR}
    ${OpenCV_INCLUDE_DIRS}
)

target_link_directories(vision_hub PRIVATE
    ${RKNN_LIB_DIR}
    ${RGA_LIB_DIR}
)

target_link_libraries(vision_hub PRIVATE
    rknnmrt
    rga
    ${OpenCV_LIBS}
    pthread
    atomic
    m
    dl
)