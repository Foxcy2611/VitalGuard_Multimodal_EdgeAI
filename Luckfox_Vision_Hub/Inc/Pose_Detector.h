#pragma once

#include <array>
#include <cstdint>
#include <string>
#include <vector>
#include <opencv2/core.hpp>
#include "Config.h"
#include "rknn_api.h"

struct Keypoint2D {
    float x    = 0.0f; // Tọa độ pixel trên khung hình gốc
    float y    = 0.0f;
    float conf = 0.0f; // Độ tin cậy [0.0 .. 1.0]
};

struct PoseResult {
    bool  detected = false;
    float conf     = 0.0f;

    // Bounding box (x1, y1, x2, y2) tính theo pixel của khung hình gốc
    float x1 = 0.0f;
    float y1 = 0.0f;
    float x2 = 0.0f;
    float y2 = 0.0f;

    // 17 khớp xương chuẩn COCO
    std::array<Keypoint2D, VisionConfig::NUM_KEYPOINTS> keypoints{};
};

struct PoseDetector {
    rknn_context         ctx          = 0;
    bool                 initialized  = false;
    int                  model_w      = VisionConfig::POSE_INPUT_WIDTH;
    int                  model_h      = VisionConfig::POSE_INPUT_HEIGHT;
    int                  num_anchors  = 8400;
    bool                 out_is_nchw  = true; // true: [1, 56, 8400], false: [1, 8400, 56]

    // Bộ đệm cấp phát tĩnh 1 lần lúc Init để tránh phân mảnh RAM trong vòng lặp
    std::vector<uint8_t> rgb_input_buf;
    cv::Mat              aligned_bgr_buf;
};

bool PoseDetector_Init(PoseDetector* det, const std::string& model_path = VisionConfig::POSE_MODEL_PATH);
bool PoseDetector_Detect(PoseDetector* det, const cv::Mat& bgr_frame, PoseResult* out_pose);
void PoseDetector_DrawSkeleton(cv::Mat& bgr_frame, const PoseResult& pose);
void PoseDetector_Deinit(PoseDetector* det);