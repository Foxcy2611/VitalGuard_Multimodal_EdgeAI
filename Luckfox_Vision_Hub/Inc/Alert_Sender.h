#pragma once

#include <array>
#include <atomic>
#include <cstdint>
#include <deque>
#include <mutex>
#include <string>
#include <thread>
#include "Config.h"
#include "Pose_Detector.h"

struct TelemetryPacket {
    uint64_t uptime_ms       = 0;
    float    fps             = 0.0f;
    bool     person_detected = false;
    bool     fall_detected   = false;
    bool     just_triggered  = false;
    float    fall_prob       = 0.0f;

    // Tọa độ chuẩn hóa [0.0 .. 1.0] theo kích thước khung hình gốc để Qt6 vẽ overlay
    std::array<float, 4> bbox{};
    std::array<Keypoint2D, VisionConfig::NUM_KEYPOINTS> norm_keypoints{};
};

struct AlertSender {
    std::string                 broker_ip   = VisionConfig::MQTT_BROKER_IP;
    int                         broker_port = VisionConfig::MQTT_BROKER_PORT;
    std::string                 client_id   = VisionConfig::MQTT_CLIENT_ID;
    bool                        enabled     = true;

    std::atomic<bool>           running{false};
    std::atomic<bool>           connected{false};
    std::atomic<bool>           reset_cmd_received{false};

    std::mutex                  queue_mtx;
    std::deque<TelemetryPacket> tx_queue;
    std::thread                 worker_thread;
};

bool AlertSender_Init(
    AlertSender* sender,
    const std::string& broker_ip = VisionConfig::MQTT_BROKER_IP,
    int broker_port = VisionConfig::MQTT_BROKER_PORT,
    bool enabled = true
);

// Đẩy gói tin vào hàng đợi nền (không bao giờ block luồng AI)
void AlertSender_Push(AlertSender* sender, const TelemetryPacket& pkt);

// Kiểm tra và xóa cờ lệnh {"cmd":"reset_alert"} nhận từ Qt6
bool AlertSender_ConsumeResetCmd(AlertSender* sender);

void AlertSender_Deinit(AlertSender* sender);