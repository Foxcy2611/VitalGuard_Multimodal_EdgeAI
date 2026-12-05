#pragma once

#include <cstdint>
#include <string>
#include <vector>
#include <opencv2/core.hpp>

enum class SourceMode {
    DUMMY,    // Ảnh giả lập 640x480 (test tốc độ NPU & RAM khi chưa có dữ liệu)
    IMAGE,    // Lặp lại 1 ảnh tĩnh .jpg/.png (test Pose & vẽ 17 khớp xương)
    SEQUENCE, // Đọc chuỗi ảnh tuần tự trong thư mục (test chuỗi trượt 20 frame LSTM)
    CAMERA    // Cảm biến MIPI SC3336 qua RKMPI (ghép ở giai đoạn phần cứng)
};

struct FrameSource {
    SourceMode               mode      = SourceMode::DUMMY;
    std::string              uri       = "";
    bool                     loop      = false;
    uint64_t                 frame_idx = 0;

    // Bộ đệm nội bộ ứng với từng chế độ
    cv::Mat                  canvas;
    cv::Mat                  static_img;
    std::vector<std::string> seq_files;
    size_t                   seq_cursor = 0;
};

bool FrameSource_Init(FrameSource* src, SourceMode mode, const std::string& uri = "", bool loop = false);
bool FrameSource_Read(FrameSource* src, cv::Mat& out_bgr);
void FrameSource_Deinit(FrameSource* src);