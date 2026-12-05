#include "Fall_Feature.h"
#include <algorithm>
#include <cmath>
#include <cstring>

using namespace std;

namespace {

constexpr float PI_F           = 3.14159265358979323846f;
constexpr int   LEFT_SHOULDER  = 5;
constexpr int   RIGHT_SHOULDER = 6;
constexpr int   LEFT_HIP       = 11;
constexpr int   RIGHT_HIP      = 12;

bool GetMidpoint(
    const array<Keypoint2D, VisionConfig::NUM_KEYPOINTS>& kps,
    int idx1,
    int idx2,
    float conf_thresh,
    float& out_x,
    float& out_y
) {
    const bool valid1 = (kps[idx1].conf >= conf_thresh);
    const bool valid2 = (kps[idx2].conf >= conf_thresh);

    if (valid1 && valid2) {
        out_x = 0.5f * (kps[idx1].x + kps[idx2].x);
        out_y = 0.5f * (kps[idx1].y + kps[idx2].y);
        return true;
    }
    if (valid1) {
        out_x = kps[idx1].x;
        out_y = kps[idx1].y;
        return true;
    }
    if (valid2) {
        out_x = kps[idx2].x;
        out_y = kps[idx2].y;
        return true;
    }
    return false;
}

} // namespace

void FallFeature_Reset(FallFeatureBuffer* buf) {
    if (!buf) {
        return;
    }
    buf->head        = 0;
    buf->count       = 0;
    buf->lost_frames = 0;
    buf->has_prev    = false;
    buf->prev_hip_x  = 0.0f;
    buf->prev_hip_y  = 0.0f;
    buf->prev_theta  = 0.0f;
    buf->last_dy_hip = 0.0f;
    buf->last_dx_hip = 0.0f;
    buf->last_theta  = 0.0f;
    buf->last_dtheta = 0.0f;
}

bool FallFeature_Update(FallFeatureBuffer* buf, const PoseResult& pose) {
    if (!buf) {
        return false;
    }

    if (!pose.detected) {
        ++buf->lost_frames;
        if (buf->lost_frames > VisionConfig::MAX_LOST_FRAMES) {
            FallFeature_Reset(buf);
        }
        return false;
    }
    buf->lost_frames = 0;

    const float h_bbox   = max(pose.y2 - pose.y1, 1e-6f);
    const float center_x = 0.5f * (pose.x1 + pose.x2);
    const float center_y = 0.5f * (pose.y1 + pose.y2);

    float curr_hip_x = center_x;
    float curr_hip_y = center_y;
    GetMidpoint(pose.keypoints, LEFT_HIP, RIGHT_HIP, VisionConfig::KP_CONF_THRESH, curr_hip_x, curr_hip_y);

    float curr_sh_x = center_x;
    float curr_sh_y = center_y - 0.25f * h_bbox;
    GetMidpoint(pose.keypoints, LEFT_SHOULDER, RIGHT_SHOULDER, VisionConfig::KP_CONF_THRESH, curr_sh_x, curr_sh_y);

    array<float, VisionConfig::NUM_FEATURES> feat{};
    for (int i = 0; i < VisionConfig::NUM_KEYPOINTS; ++i) {
        if (pose.keypoints[i].conf >= VisionConfig::KP_CONF_THRESH) {
            feat[2 * i + 0] = (pose.keypoints[i].x - curr_hip_x) / h_bbox;
            feat[2 * i + 1] = (pose.keypoints[i].y - curr_hip_y) / h_bbox;
        } else {
            feat[2 * i + 0] = 0.0f;
            feat[2 * i + 1] = 0.0f;
        }
    }

    const float curr_theta = (2.0f / PI_F) * atan2(
        abs(curr_sh_x - curr_hip_x),
        abs(curr_sh_y - curr_hip_y) + 1e-6f
    );

    float dy_hip  = 0.0f;
    float dx_hip  = 0.0f;
    float d_theta = 0.0f;

    if (buf->has_prev) {
        dy_hip  = (curr_hip_y - buf->prev_hip_y) / h_bbox;
        dx_hip  = (curr_hip_x - buf->prev_hip_x) / h_bbox;
        d_theta = curr_theta - buf->prev_theta;
    }

    feat[34] = dy_hip;
    feat[35] = dx_hip;
    feat[36] = curr_theta;
    feat[37] = d_theta;

    buf->prev_hip_x  = curr_hip_x;
    buf->prev_hip_y  = curr_hip_y;
    buf->prev_theta  = curr_theta;
    buf->has_prev    = true;

    buf->last_dy_hip = dy_hip;
    buf->last_dx_hip = dx_hip;
    buf->last_theta  = curr_theta;
    buf->last_dtheta = d_theta;

    buf->ring[static_cast<size_t>(buf->head)] = feat;
    buf->head = (buf->head + 1) % VisionConfig::SEQ_LEN;
    if (buf->count < VisionConfig::SEQ_LEN) {
        ++buf->count;
    }

    return (buf->count == VisionConfig::SEQ_LEN);
}

bool FallFeature_GetSequence(const FallFeatureBuffer* buf, float* out_seq_760) {
    if (!buf || !out_seq_760 || buf->count < VisionConfig::SEQ_LEN) {
        return false;
    }

    for (int t = 0; t < VisionConfig::SEQ_LEN; ++t) {
        const int ring_idx = (buf->head + t) % VisionConfig::SEQ_LEN;
        memcpy(
            out_seq_760 + (t * VisionConfig::NUM_FEATURES),
            buf->ring[static_cast<size_t>(ring_idx)].data(),
            VisionConfig::NUM_FEATURES * sizeof(float)
        );
    }
    return true;
}