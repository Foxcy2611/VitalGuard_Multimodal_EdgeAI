#pragma once

#include <array>
#include "Config.h"
#include "Pose_Detector.h"

struct FallFeatureBuffer {
    // Bộ đệm vòng (Ring Buffer) lưu tối đa 20 vector 38 chiều
    std::array<std::array<float, VisionConfig::NUM_FEATURES>, VisionConfig::SEQ_LEN> ring{};

    int   head        = 0;     // Vị trí ghi tiếp theo [0 .. 19]
    int   count       = 0;     // Số frame hợp lệ đang có trong cửa sổ [0 .. 20]
    int   lost_frames = 0;     // Số frame liên tiếp bị mất dấu người

    // Trạng thái khung hình trước để tính vận tốc rơi & vận tốc góc
    bool  has_prev    = false;
    float prev_hip_x  = 0.0f;
    float prev_hip_y  = 0.0f;
    float prev_theta  = 0.0f;

    // Lưu 4 đặc trưng động học gần nhất phục vụ log / telemetry
    float last_dy_hip = 0.0f;
    float last_dx_hip = 0.0f;
    float last_theta  = 0.0f;
    float last_dtheta = 0.0f;
};

void FallFeature_Reset(FallFeatureBuffer* buf);

// Cập nhật 1 frame Pose mới. Trả về true khi cửa sổ đã tích lũy đủ 20 frame sẵn sàng cho LSTM.
bool FallFeature_Update(FallFeatureBuffer* buf, const PoseResult& pose);

// Trải phẳng 20 frame theo đúng thứ tự thời gian (cũ -> mới) thành mảng [1, 20, 38] (760 float)
bool FallFeature_GetSequence(const FallFeatureBuffer* buf, float* out_seq_760);