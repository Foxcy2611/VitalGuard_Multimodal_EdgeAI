#include "Fall_Classifier.h"
#include <cmath>
#include <cstdio>
#include <fstream>
#include <vector>

using namespace std;

namespace {

bool LoadBinaryFile(const string& path, vector<uint8_t>& out_data) {
    ifstream file(path, ios::binary | ios::ate);
    if (!file.is_open()) {
        return false;
    }
    const streamsize size = file.tellg();
    if (size <= 0) {
        return false;
    }
    file.seekg(0, ios::beg);
    out_data.resize(static_cast<size_t>(size));
    return static_cast<bool>(file.read(reinterpret_cast<char*>(out_data.data()), size));
}

inline float Sigmoid(float x) {
    if (x >= 0.0f) {
        const float z = exp(-x);
        return 1.0f / (1.0f + z);
    }
    const float z = exp(x);
    return z / (1.0f + z);
}

} // namespace

bool FallClassifier_Init(FallClassifier* clf, const string& model_path, float prob_thresh) {
    if (!clf) {
        return false;
    }
    FallClassifier_Deinit(clf);
    clf->prob_thresh = prob_thresh;

    vector<uint8_t> model_data;
    if (!LoadBinaryFile(model_path, model_data)) {
        fprintf(stderr, "[FallClassifier] Loi: Khong doc duoc file RKNN: %s\n", model_path.c_str());
        return false;
    }

    int ret = rknn_init(&clf->ctx, model_data.data(), static_cast<uint32_t>(model_data.size()), 0, nullptr);
    if (ret < 0) {
        fprintf(stderr, "[FallClassifier] Loi rknn_init (code=%d)\n", ret);
        return false;
    }

    rknn_tensor_attr in_attr{};
    in_attr.index = 0;
    if (rknn_query(clf->ctx, RKNN_QUERY_INPUT_ATTR, &in_attr, sizeof(in_attr)) == 0) {
        clf->input_fmt = in_attr.fmt;
    }

    clf->initialized = true;
    printf("[FallClassifier] Khoi tao thanh cong (%s | Input: [1,%d,%d] | Thresh: %.2f)\n",
           model_path.c_str(), VisionConfig::SEQ_LEN, VisionConfig::NUM_FEATURES, clf->prob_thresh);
    return true;
}

bool FallClassifier_Predict(FallClassifier* clf, const float* seq_input_760, FallResult* out_res) {
    if (!clf || !clf->initialized || !seq_input_760 || !out_res) {
        return false;
    }
    *out_res = FallResult{};

    constexpr uint32_t kInputBytes = VisionConfig::SEQ_LEN * VisionConfig::NUM_FEATURES * sizeof(float);

    rknn_input inputs[1]{};
    inputs[0].index        = 0;
    inputs[0].type         = RKNN_TENSOR_FLOAT32;
    inputs[0].size         = kInputBytes;
    inputs[0].fmt          = clf->input_fmt;
    inputs[0].pass_through = 0;
    inputs[0].buf          = const_cast<float*>(seq_input_760);

    if (rknn_inputs_set(clf->ctx, 1, inputs) < 0) {
        return false;
    }

    if (rknn_run(clf->ctx, nullptr) < 0) {
        return false;
    }

    rknn_output outputs[1]{};
    outputs[0].want_float  = 1;
    outputs[0].is_prealloc = 0;
    if (rknn_outputs_get(clf->ctx, 1, outputs, nullptr) < 0) {
        return false;
    }

    const float logit = static_cast<const float*>(outputs[0].buf)[0];
    rknn_outputs_release(clf->ctx, 1, outputs);

    const float prob = Sigmoid(logit);
    clf->last_logit  = logit;
    clf->last_prob   = prob;

    if (prob >= clf->prob_thresh) {
        ++clf->fall_streak;
        clf->recover_streak = 0;

        if (!clf->fall_latched && clf->fall_streak >= VisionConfig::FALL_CONFIRM_COUNT) {
            clf->fall_latched       = true;
            out_res->just_triggered = true;
        }
    } else if (prob < VisionConfig::FALL_RECOVER_THRESH) {
        clf->fall_streak = 0;
        if (clf->fall_latched) {
            ++clf->recover_streak;
            if (clf->recover_streak >= VisionConfig::RECOVER_CONFIRM_COUNT) {
                clf->fall_latched   = false;
                clf->recover_streak = 0;
            }
        }
    } else {
        clf->fall_streak    = 0;
        clf->recover_streak = 0;
    }

    out_res->valid         = true;
    out_res->logit         = logit;
    out_res->prob          = prob;
    out_res->fall_detected = clf->fall_latched;
    return true;
}

void FallClassifier_ResetAlert(FallClassifier* clf) {
    if (!clf) {
        return;
    }
    clf->fall_streak    = 0;
    clf->recover_streak = 0;
    clf->fall_latched   = false;
}

void FallClassifier_Deinit(FallClassifier* clf) {
    if (!clf) {
        return;
    }
    if (clf->ctx != 0) {
        rknn_destroy(clf->ctx);
        clf->ctx = 0;
    }
    clf->fall_streak    = 0;
    clf->recover_streak = 0;
    clf->fall_latched   = false;
    clf->initialized    = false;
}