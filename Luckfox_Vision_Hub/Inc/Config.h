#pragma once

#include <cstdint>

namespace VisionConfig {

    // ==================== ĐƯỜNG DẪN MÔ HÌNH RKNN ====================
    constexpr const char* POSE_MODEL_PATH = "./Models/yolov8n_pose_rv1106.rknn";
    constexpr const char* FALL_MODEL_PATH = "./Models/fall_lstm_rv1106.rknn";

    // ==================== THAM SỐ YOLOV8N-POSE ====================
    constexpr int   POSE_INPUT_WIDTH  = 640;
    constexpr int   POSE_INPUT_HEIGHT = 640;
    constexpr int   NUM_KEYPOINTS     = 17;
    constexpr float DET_CONF_THRESH   = 0.45f; // Ngưỡng lọc Bounding Box người
    constexpr float NMS_IOU_THRESH    = 0.45f; // Ngưỡng gộp khung trùng lặp (NMS)
    constexpr float KP_CONF_THRESH    = 0.30f; // Khớp với KP_CONF_THRESH trong Feature_Extractor.py

    // ==================== THAM SỐ FALL-LSTM & BỘ LỌC TRẠNG THÁI ====================
    constexpr int   SEQ_LEN               = 20;    // Cửa sổ trượt 20 frame
    constexpr int   NUM_FEATURES          = 38;    // 34 đặc trưng hình học + 4 đặc trưng động học
    constexpr float FALL_PROB_THRESH      = 0.80f; // Ngưỡng kích hoạt cảnh báo (mặc định 0.80)
    constexpr float FALL_RECOVER_THRESH   = 0.30f; // Ngưỡng trễ (Hysteresis) xác nhận đã đứng dậy
    constexpr int   FALL_CONFIRM_COUNT    = 3;     // Số cửa sổ liên tiếp >= FALL_PROB_THRESH để chốt ngã
    constexpr int   RECOVER_CONFIRM_COUNT = 15;    // Số cửa sổ liên tiếp < FALL_RECOVER_THRESH để tự nhả cảnh báo
    constexpr int   MAX_LOST_FRAMES       = 5;     // Mất dấu quá 5 frame liên tiếp -> Reset cửa sổ 20 frame

    // ==================== THAM SỐ MQTT & TELEMETRY ====================
    constexpr const char* MQTT_BROKER_IP        = "192.168.1.100";
    constexpr int         MQTT_BROKER_PORT      = 1883;
    constexpr const char* MQTT_CLIENT_ID        = "luckfox_rv1106_01";
    constexpr const char* MQTT_TOPIC_TELEMETRY  = "vitalguard/vision/telemetry";
    constexpr const char* MQTT_TOPIC_CMD        = "vitalguard/vision/cmd";
    constexpr int         TELEMETRY_INTERVAL_MS = 100; // Chu kỳ gửi trạng thái bình thường (10 Hz)

} // namespace VisionConfig