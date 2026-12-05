#pragma once

#include <string>
#include "Config.h"
#include "rknn_api.h"

struct FallResult {
    bool  valid          = false; // True nếu cửa sổ đã đủ 20 frame và suy luận thành công
    float logit          = 0.0f;  // Đầu ra thô từ mạng FallLSTM
    float prob           = 0.0f;  // Xác suất Sigmoid [0.0 .. 1.0]
    bool  fall_detected  = false; // Trạng thái cảnh báo đã chốt (Hysteresis)
    bool  just_triggered = false; // Cờ xung đơn: true đúng 1 lần tại frame bắt đầu báo ngã
};

struct FallClassifier {
    rknn_context        ctx            = 0;
    bool                initialized    = false;
    rknn_tensor_format  input_fmt      = RKNN_TENSOR_NHWC;
    float               prob_thresh    = VisionConfig::FALL_PROB_THRESH;

    // Máy trạng thái chống nhiễu & chốt cảnh báo
    int                 fall_streak    = 0;
    int                 recover_streak = 0;
    bool                fall_latched   = false;
    float               last_logit     = 0.0f;
    float               last_prob      = 0.0f;
};

bool FallClassifier_Init(
    FallClassifier* clf,
    const std::string& model_path = VisionConfig::FALL_MODEL_PATH,
    float prob_thresh = VisionConfig::FALL_PROB_THRESH
);

bool FallClassifier_Predict(FallClassifier* clf, const float* seq_input_760, FallResult* out_res);

// Giải phóng trạng thái chốt cảnh báo (dùng khi nhận lệnh reset từ Qt6 hoặc mất dấu người)
void FallClassifier_ResetAlert(FallClassifier* clf);

void FallClassifier_Deinit(FallClassifier* clf);