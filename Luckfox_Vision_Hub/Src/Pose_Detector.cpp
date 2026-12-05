#include "Pose_Detector.h"
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <fstream>
#include <opencv2/imgproc.hpp>
#include "im2d.h"
#include "rga.h"

using namespace std;

namespace {

struct RawDetection {
    float x1 = 0.0f;
    float y1 = 0.0f;
    float x2 = 0.0f;
    float y2 = 0.0f;
    float conf = 0.0f;
    array<Keypoint2D, VisionConfig::NUM_KEYPOINTS> kps{};
};

constexpr int SKELETON_EDGES[16][2] = {
    {0, 1}, {0, 2}, {1, 3}, {2, 4},           // Đầu & mặt
    {5, 6}, {5, 7}, {7, 9}, {6, 8}, {8, 10},  // Vai & hai tay
    {5, 11}, {6, 12}, {11, 12},               // Thân mình
    {11, 13}, {13, 15}, {12, 14}, {14, 16}    // Hai chân
};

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

float ComputeIoU(const RawDetection& a, const RawDetection& b) {
    const float xx1 = max(a.x1, b.x1);
    const float yy1 = max(a.y1, b.y1);
    const float xx2 = min(a.x2, b.x2);
    const float yy2 = min(a.y2, b.y2);

    const float inter_w = max(0.0f, xx2 - xx1);
    const float inter_h = max(0.0f, yy2 - yy1);
    const float inter_area = inter_w * inter_h;

    const float area_a = max(0.0f, a.x2 - a.x1) * max(0.0f, a.y2 - a.y1);
    const float area_b = max(0.0f, b.x2 - b.x1) * max(0.0f, b.y2 - b.y1);
    const float union_area = area_a + area_b - inter_area;

    return (union_area > 1e-6f) ? (inter_area / union_area) : 0.0f;
}

void PreprocessLetterboxRGA(
    PoseDetector* det,
    const cv::Mat& bgr_frame,
    float& out_scale_x,
    float& out_scale_y,
    int& out_pad_x,
    int& out_pad_y
) {
    const int orig_w = bgr_frame.cols;
    const int orig_h = bgr_frame.rows;
    const int dst_w  = det->model_w;
    const int dst_h  = det->model_h;

    const float scale = min(
        static_cast<float>(dst_w) / static_cast<float>(orig_w),
        static_cast<float>(dst_h) / static_cast<float>(orig_h)
    );

    const int new_w = max(2, static_cast<int>(round(orig_w * scale)) & ~1);
    const int new_h = max(2, static_cast<int>(round(orig_h * scale)) & ~1);
    out_pad_x = ((dst_w - new_w) / 2) & ~1;
    out_pad_y = ((dst_h - new_h) / 2) & ~1;

    out_scale_x = static_cast<float>(new_w) / static_cast<float>(orig_w);
    out_scale_y = static_cast<float>(new_h) / static_cast<float>(orig_h);

    memset(det->rgb_input_buf.data(), 114, det->rgb_input_buf.size());

    const int aligned_w = (orig_w + 15) & ~15;
    const int aligned_h = (orig_h + 15) & ~15;

    const cv::Mat* src_ptr = &bgr_frame;
    if (aligned_w != orig_w || aligned_h != orig_h || !bgr_frame.isContinuous()) {
        cv::copyMakeBorder(
            bgr_frame,
            det->aligned_bgr_buf,
            0,
            aligned_h - orig_h,
            0,
            aligned_w - orig_w,
            cv::BORDER_CONSTANT,
            cv::Scalar(114, 114, 114)
        );
        src_ptr = &det->aligned_bgr_buf;
    }

    rga_buffer_t src_rga = wrapbuffer_virtualaddr(
        const_cast<uint8_t*>(src_ptr->data),
        aligned_w,
        aligned_h,
        RK_FORMAT_BGR_888
    );
    rga_buffer_t dst_rga = wrapbuffer_virtualaddr(
        det->rgb_input_buf.data(),
        dst_w,
        dst_h,
        RK_FORMAT_RGB_888
    );

    im_rect srect = {0, 0, orig_w & ~1, orig_h & ~1};
    im_rect drect = {out_pad_x, out_pad_y, new_w, new_h};
    im_rect prect = {0, 0, 0, 0};
    rga_buffer_t pat{};

    const IM_STATUS status = improcess(src_rga, dst_rga, pat, srect, drect, prect, 0);
    if (status != IM_STATUS_SUCCESS) {
        cv::Mat resized_bgr, resized_rgb;
        cv::resize(bgr_frame, resized_bgr, cv::Size(new_w, new_h), 0, 0, cv::INTER_LINEAR);
        cv::cvtColor(resized_bgr, resized_rgb, cv::COLOR_BGR2RGB);

        cv::Mat dst_mat(dst_h, dst_w, CV_8UC3, det->rgb_input_buf.data());
        resized_rgb.copyTo(dst_mat(cv::Rect(out_pad_x, out_pad_y, new_w, new_h)));
    }
}

} // namespace

bool PoseDetector_Init(PoseDetector* det, const string& model_path) {
    if (!det) {
        return false;
    }
    PoseDetector_Deinit(det);

    vector<uint8_t> model_data;
    if (!LoadBinaryFile(model_path, model_data)) {
        fprintf(stderr, "[PoseDetector] Loi: Khong doc duoc file RKNN: %s\n", model_path.c_str());
        return false;
    }

    int ret = rknn_init(&det->ctx, model_data.data(), static_cast<uint32_t>(model_data.size()), 0, nullptr);
    if (ret < 0) {
        fprintf(stderr, "[PoseDetector] Loi rknn_init (code=%d)\n", ret);
        return false;
    }

    rknn_input_output_num io_num{};
    ret = rknn_query(det->ctx, RKNN_QUERY_IN_OUT_NUM, &io_num, sizeof(io_num));
    if (ret < 0 || io_num.n_input < 1 || io_num.n_output < 1) {
        fprintf(stderr, "[PoseDetector] Loi truy van IN_OUT_NUM (code=%d)\n", ret);
        PoseDetector_Deinit(det);
        return false;
    }

    rknn_tensor_attr in_attr{};
    in_attr.index = 0;
    rknn_query(det->ctx, RKNN_QUERY_INPUT_ATTR, &in_attr, sizeof(in_attr));
    if (in_attr.fmt == RKNN_TENSOR_NHWC) {
        det->model_h = static_cast<int>(in_attr.dims[1]);
        det->model_w = static_cast<int>(in_attr.dims[2]);
    } else {
        det->model_h = static_cast<int>(in_attr.dims[2]);
        det->model_w = static_cast<int>(in_attr.dims[3]);
    }

    rknn_tensor_attr out_attr{};
    out_attr.index = 0;
    rknn_query(det->ctx, RKNN_QUERY_OUTPUT_ATTR, &out_attr, sizeof(out_attr));

    if (out_attr.n_dims >= 3 && out_attr.dims[1] == 56) {
        det->out_is_nchw = true;
        det->num_anchors = static_cast<int>(out_attr.dims[2]);
    } else if (out_attr.n_dims >= 3 && out_attr.dims[2] == 56) {
        det->out_is_nchw = false;
        det->num_anchors = static_cast<int>(out_attr.dims[1]);
    } else {
        fprintf(stderr, "[PoseDetector] Canh bao: Output dims la [%u, %u, %u], mac dinh 56x8400\n",
                out_attr.dims[0], out_attr.dims[1], out_attr.dims[2]);
        det->out_is_nchw = true;
        det->num_anchors = 8400;
    }

    det->rgb_input_buf.resize(static_cast<size_t>(det->model_w * det->model_h * 3));
    det->initialized = true;

    printf("[PoseDetector] Khoi tao thanh cong (%s | Input: %dx%d | Anchors: %d | Layout: %s)\n",
           model_path.c_str(), det->model_w, det->model_h, det->num_anchors,
           det->out_is_nchw ? "NCHW[1,56,8400]" : "NHWC[1,8400,56]");
    return true;
}

bool PoseDetector_Detect(PoseDetector* det, const cv::Mat& bgr_frame, PoseResult* out_pose) {
    if (!det || !det->initialized || !out_pose || bgr_frame.empty()) {
        return false;
    }
    *out_pose = PoseResult{};

    float scale_x = 1.0f;
    float scale_y = 1.0f;
    int   pad_x   = 0;
    int   pad_y   = 0;
    PreprocessLetterboxRGA(det, bgr_frame, scale_x, scale_y, pad_x, pad_y);

    rknn_input inputs[1]{};
    inputs[0].index        = 0;
    inputs[0].type         = RKNN_TENSOR_UINT8;
    inputs[0].size         = static_cast<uint32_t>(det->rgb_input_buf.size());
    inputs[0].fmt          = RKNN_TENSOR_NHWC;
    inputs[0].pass_through = 0;
    inputs[0].buf          = det->rgb_input_buf.data();

    if (rknn_inputs_set(det->ctx, 1, inputs) < 0) {
        return false;
    }

    if (rknn_run(det->ctx, nullptr) < 0) {
        return false;
    }

    rknn_output outputs[1]{};
    outputs[0].want_float  = 1;
    outputs[0].is_prealloc = 0;
    if (rknn_outputs_get(det->ctx, 1, outputs, nullptr) < 0) {
        return false;
    }

    const float* raw = static_cast<const float*>(outputs[0].buf);
    const int n_anchors = det->num_anchors;
    const bool is_nchw  = det->out_is_nchw;

    auto read_val = [raw, n_anchors, is_nchw](int ch, int idx) -> float {
        return is_nchw ? raw[ch * n_anchors + idx] : raw[idx * 56 + ch];
    };

    const float orig_w_f = static_cast<float>(bgr_frame.cols);
    const float orig_h_f = static_cast<float>(bgr_frame.rows);

    vector<RawDetection> candidates;
    candidates.reserve(64);

    for (int i = 0; i < n_anchors; ++i) {
        const float conf = read_val(4, i);
        if (conf < VisionConfig::DET_CONF_THRESH) {
            continue;
        }

        const float cx = read_val(0, i);
        const float cy = read_val(1, i);
        const float w  = read_val(2, i);
        const float h  = read_val(3, i);

        RawDetection cand{};
        cand.conf = conf;
        cand.x1   = clamp(((cx - 0.5f * w) - pad_x) / scale_x, 0.0f, orig_w_f);
        cand.y1   = clamp(((cy - 0.5f * h) - pad_y) / scale_y, 0.0f, orig_h_f);
        cand.x2   = clamp(((cx + 0.5f * w) - pad_x) / scale_x, 0.0f, orig_w_f);
        cand.y2   = clamp(((cy + 0.5f * h) - pad_y) / scale_y, 0.0f, orig_h_f);

        if ((cand.x2 - cand.x1) < 2.0f || (cand.y2 - cand.y1) < 2.0f) {
            continue;
        }

        for (int k = 0; k < VisionConfig::NUM_KEYPOINTS; ++k) {
            const int base = 5 + k * 3;
            const float kx = read_val(base + 0, i);
            const float ky = read_val(base + 1, i);
            const float kc = read_val(base + 2, i);

            cand.kps[k].x    = clamp((kx - pad_x) / scale_x, 0.0f, orig_w_f);
            cand.kps[k].y    = clamp((ky - pad_y) / scale_y, 0.0f, orig_h_f);
            cand.kps[k].conf = kc;
        }

        candidates.push_back(cand);
    }

    rknn_outputs_release(det->ctx, 1, outputs);

    if (candidates.empty()) {
        return true;
    }

    sort(candidates.begin(), candidates.end(),
         [](const RawDetection& a, const RawDetection& b) { return a.conf > b.conf; });

    vector<bool> suppressed(candidates.size(), false);
    int   best_idx  = -1;
    float max_area  = -1.0f;

    for (size_t i = 0; i < candidates.size(); ++i) {
        if (suppressed[i]) {
            continue;
        }

        const float area = (candidates[i].x2 - candidates[i].x1) * (candidates[i].y2 - candidates[i].y1);
        if (area > max_area) {
            max_area = area;
            best_idx = static_cast<int>(i);
        }

        for (size_t j = i + 1; j < candidates.size(); ++j) {
            if (!suppressed[j] && ComputeIoU(candidates[i], candidates[j]) > VisionConfig::NMS_IOU_THRESH) {
                suppressed[j] = true;
            }
        }
    }

    if (best_idx >= 0) {
        const auto& winner  = candidates[static_cast<size_t>(best_idx)];
        out_pose->detected  = true;
        out_pose->conf      = winner.conf;
        out_pose->x1        = winner.x1;
        out_pose->y1        = winner.y1;
        out_pose->x2        = winner.x2;
        out_pose->y2        = winner.y2;
        out_pose->keypoints = winner.kps;
    }

    return true;
}

void PoseDetector_DrawSkeleton(cv::Mat& bgr_frame, const PoseResult& pose) {
    if (bgr_frame.empty() || !pose.detected) {
        return;
    }

    cv::rectangle(
        bgr_frame,
        cv::Point(static_cast<int>(pose.x1), static_cast<int>(pose.y1)),
        cv::Point(static_cast<int>(pose.x2), static_cast<int>(pose.y2)),
        cv::Scalar(0, 220, 0),
        2
    );

    for (const auto& edge : SKELETON_EDGES) {
        const auto& p1 = pose.keypoints[edge[0]];
        const auto& p2 = pose.keypoints[edge[1]];
        if (p1.conf >= VisionConfig::KP_CONF_THRESH && p2.conf >= VisionConfig::KP_CONF_THRESH) {
            cv::line(
                bgr_frame,
                cv::Point(static_cast<int>(p1.x), static_cast<int>(p1.y)),
                cv::Point(static_cast<int>(p2.x), static_cast<int>(p2.y)),
                cv::Scalar(255, 180, 0),
                2
            );
        }
    }

    for (int k = 0; k < VisionConfig::NUM_KEYPOINTS; ++k) {
        const auto& kp = pose.keypoints[k];
        if (kp.conf >= VisionConfig::KP_CONF_THRESH) {
            cv::circle(
                bgr_frame,
                cv::Point(static_cast<int>(kp.x), static_cast<int>(kp.y)),
                3,
                cv::Scalar(0, 60, 255),
                -1
            );
        }
    }
}

void PoseDetector_Deinit(PoseDetector* det) {
    if (!det) {
        return;
    }
    if (det->ctx != 0) {
        rknn_destroy(det->ctx);
        det->ctx = 0;
    }
    det->rgb_input_buf.clear();
    det->aligned_bgr_buf.release();
    det->initialized = false;
}