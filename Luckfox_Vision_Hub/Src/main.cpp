#include <algorithm>
#include <array>
#include <atomic>
#include <chrono>
#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <opencv2/highgui.hpp>
#include <opencv2/imgproc.hpp>

#include "Alert_Sender.h"
#include "Config.h"
#include "Fall_Classifier.h"
#include "Fall_Feature.h"
#include "Frame_Source.h"
#include "Pose_Detector.h"

using namespace std;

namespace {

atomic<bool> g_keep_running{true};

void SignalHandler(int /*sig*/) {
    g_keep_running.store(false);
}

struct AppArgs {
    SourceMode mode         = SourceMode::DUMMY;
    string     uri          = "";
    bool       loop_seq     = false;
    string     pose_model   = VisionConfig::POSE_MODEL_PATH;
    string     fall_model   = VisionConfig::FALL_MODEL_PATH;
    float      fall_thresh  = VisionConfig::FALL_PROB_THRESH;
    string     broker_ip    = VisionConfig::MQTT_BROKER_IP;
    int        broker_port  = VisionConfig::MQTT_BROKER_PORT;
    bool       enable_mqtt  = true;
    string     save_demo    = "";
    int        max_frames   = 0; // 0 = chạy liên tục tới khi hết dữ liệu hoặc nhấn Ctrl+C
};

void PrintUsage(const char* prog) {
    printf("Su dung: %s [tuy chon]\n"
           "  --dummy               Chay anh gia lap 640x480 (mac dinh)\n"
           "  --image <file>        Chay test tren 1 anh tinh (.jpg/.png)\n"
           "  --seq <dir>           Chay test tren thu muc chuoi anh\n"
           "  --camera <dev>        Chay voi camera MIPI SC3336 (RKMPI)\n"
           "  --loop                Lap lai chuoi anh --seq khi het\n"
           "  --pose-model <path>   Duong dan yolov8n_pose_rv1106.rknn\n"
           "  --fall-model <path>   Duong dan fall_lstm_rv1106.rknn\n"
           "  --thresh <float>      Nguong xac suat te nga (mac dinh: %.2f)\n"
           "  --broker <ip>         Dia chi IP MQTT Broker (mac dinh: %s)\n"
           "  --port <int>          Cong MQTT Broker (mac dinh: %d)\n"
           "  --no-mqtt             Tat gui MQTT (chay doc lap tren board)\n"
           "  --save-demo <file>    Luu anh ket qua ve khung xuong (vd: out.jpg)\n"
           "  --max-frames <n>      Dung sau n frame (huu ich khi benchmark)\n",
           prog,
           VisionConfig::FALL_PROB_THRESH,
           VisionConfig::MQTT_BROKER_IP,
           VisionConfig::MQTT_BROKER_PORT);
}

bool ParseArgs(int argc, char** argv, AppArgs& args) {
    for (int i = 1; i < argc; ++i) {
        const string opt(argv[i]);
        if (opt == "--help" || opt == "-h") {
            PrintUsage(argv[0]);
            return false;
        } else if (opt == "--dummy") {
            args.mode = SourceMode::DUMMY;
        } else if (opt == "--image" && i + 1 < argc) {
            args.mode = SourceMode::IMAGE;
            args.uri  = argv[++i];
            if (args.max_frames == 0) {
                args.max_frames = 1; // Mặc định chạy 1 frame rồi xuất kết quả nếu test ảnh tĩnh
            }
        } else if (opt == "--seq" && i + 1 < argc) {
            args.mode = SourceMode::SEQUENCE;
            args.uri  = argv[++i];
        } else if (opt == "--camera") {
            args.mode = SourceMode::CAMERA;
            if (i + 1 < argc && argv[i + 1][0] != '-') {
                args.uri = argv[++i];
            }
        } else if (opt == "--loop") {
            args.loop_seq = true;
        } else if (opt == "--pose-model" && i + 1 < argc) {
            args.pose_model = argv[++i];
        } else if (opt == "--fall-model" && i + 1 < argc) {
            args.fall_model = argv[++i];
        } else if (opt == "--thresh" && i + 1 < argc) {
            args.fall_thresh = strtof(argv[++i], nullptr);
        } else if (opt == "--broker" && i + 1 < argc) {
            args.broker_ip = argv[++i];
        } else if (opt == "--port" && i + 1 < argc) {
            args.broker_port = atoi(argv[++i]);
        } else if (opt == "--no-mqtt") {
            args.enable_mqtt = false;
        } else if (opt == "--save-demo" && i + 1 < argc) {
            args.save_demo = argv[++i];
        } else if (opt == "--max-frames" && i + 1 < argc) {
            args.max_frames = atoi(argv[++i]);
        } else {
            fprintf(stderr, "[Main] Tham so khong hop le: %s\n", opt.c_str());
            PrintUsage(argv[0]);
            return false;
        }
    }
    return true;
}

TelemetryPacket BuildTelemetry(
    uint64_t uptime_ms,
    float fps,
    int frame_w,
    int frame_h,
    const PoseResult& pose,
    const FallResult& fall
) {
    TelemetryPacket pkt{};
    pkt.uptime_ms       = uptime_ms;
    pkt.fps             = fps;
    pkt.person_detected = pose.detected;
    pkt.fall_detected   = fall.fall_detected;
    pkt.just_triggered  = fall.just_triggered;
    pkt.fall_prob       = fall.prob;

    if (pose.detected && frame_w > 0 && frame_h > 0) {
        const float inv_w = 1.0f / static_cast<float>(frame_w);
        const float inv_h = 1.0f / static_cast<float>(frame_h);

        pkt.bbox[0] = clamp(pose.x1 * inv_w, 0.0f, 1.0f);
        pkt.bbox[1] = clamp(pose.y1 * inv_h, 0.0f, 1.0f);
        pkt.bbox[2] = clamp(pose.x2 * inv_w, 0.0f, 1.0f);
        pkt.bbox[3] = clamp(pose.y2 * inv_h, 0.0f, 1.0f);

        for (int k = 0; k < VisionConfig::NUM_KEYPOINTS; ++k) {
            const size_t idx = static_cast<size_t>(k);
            pkt.norm_keypoints[idx].x    = clamp(pose.keypoints[idx].x * inv_w, 0.0f, 1.0f);
            pkt.norm_keypoints[idx].y    = clamp(pose.keypoints[idx].y * inv_h, 0.0f, 1.0f);
            pkt.norm_keypoints[idx].conf = pose.keypoints[idx].conf;
        }
    }
    return pkt;
}

} // namespace

int main(int argc, char** argv) {
    AppArgs args{};
    if (!ParseArgs(argc, argv, args)) {
        return 0;
    }

    signal(SIGINT, SignalHandler);
    signal(SIGTERM, SignalHandler);

    printf("============================================================\n");
    printf("  VitalGuard Luckfox Vision Hub (RV1106 NPU Edge AI)\n");
    printf("============================================================\n");

    FrameSource src{};
    if (!FrameSource_Init(&src, args.mode, args.uri, args.loop_seq)) {
        return 1;
    }

    PoseDetector pose_det{};
    if (!PoseDetector_Init(&pose_det, args.pose_model)) {
        FrameSource_Deinit(&src);
        return 1;
    }

    FallClassifier fall_clf{};
    const bool has_fall_model = FallClassifier_Init(&fall_clf, args.fall_model, args.fall_thresh);
    if (!has_fall_model) {
        printf("[Main] Canh bao: Chay o che do Pose-Only (chua nap duoc fall_lstm_rv1106.rknn).\n");
    }

    AlertSender alert_sender{};
    AlertSender_Init(&alert_sender, args.broker_ip, args.broker_port, args.enable_mqtt);

    FallFeatureBuffer feat_buf{};
    FallFeature_Reset(&feat_buf);

    array<float, VisionConfig::SEQ_LEN * VisionConfig::NUM_FEATURES> seq_flat{};
    cv::Mat frame;

    const auto boot_time    = chrono::steady_clock::now();
    auto       last_tx_time = boot_time - chrono::milliseconds(VisionConfig::TELEMETRY_INTERVAL_MS);
    auto       fps_win_time = boot_time;
    int        fps_win_cnt  = 0;
    float      current_fps  = 0.0f;
    int        total_frames = 0;

    while (g_keep_running.load()) {
        if (args.max_frames > 0 && total_frames >= args.max_frames) {
            break;
        }

        // 1. Nhận lệnh reset cảnh báo từ giao diện Qt6 (nếu có)
        if (AlertSender_ConsumeResetCmd(&alert_sender)) {
            FallClassifier_ResetAlert(&fall_clf);
            FallFeature_Reset(&feat_buf);
        }

        // 2. Đọc khung hình tiếp theo
        if (!FrameSource_Read(&src, frame)) {
            printf("[Main] Da doc het du lieu nguon.\n");
            break;
        }
        ++total_frames;
        ++fps_win_cnt;

        // 3. Suy luận YOLOv8n-Pose trên NPU
        PoseResult pose_res{};
        if (!PoseDetector_Detect(&pose_det, frame, &pose_res)) {
            fprintf(stderr, "[Main] Loi suy luan Pose tai frame #%d\n", total_frames);
            continue;
        }

        // 4. Trích xuất 38 đặc trưng & chạy Fall-LSTM khi đủ cửa sổ 20 frame
        FallResult fall_res{};
        const bool seq_ready = FallFeature_Update(&feat_buf, pose_res);
        if (seq_ready && has_fall_model && FallFeature_GetSequence(&feat_buf, seq_flat.data())) {
            FallClassifier_Predict(&fall_clf, seq_flat.data(), &fall_res);
        }

        // 5. Tính FPS trung bình mỗi 1 giây
        const auto now = chrono::steady_clock::now();
        const double win_sec = chrono::duration<double>(now - fps_win_time).count();
        if (win_sec >= 1.0) {
            current_fps  = static_cast<float>(fps_win_cnt / win_sec);
            fps_win_cnt  = 0;
            fps_win_time = now;
        }

        // 6. Đẩy gói tin MQTT (gửi ngay lập tức khi vừa phát hiện ngã, hoặc định kỳ 10 Hz)
        const auto elapsed_tx_ms = chrono::duration_cast<chrono::milliseconds>(now - last_tx_time).count();
        if (fall_res.just_triggered || elapsed_tx_ms >= VisionConfig::TELEMETRY_INTERVAL_MS) {
            const uint64_t uptime_ms = static_cast<uint64_t>(
                chrono::duration_cast<chrono::milliseconds>(now - boot_time).count()
            );
            const TelemetryPacket pkt = BuildTelemetry(
                uptime_ms, current_fps, frame.cols, frame.rows, pose_res, fall_res
            );
            AlertSender_Push(&alert_sender, pkt);
            last_tx_time = now;
        }

        // 7. Xuất ảnh demo nếu người dùng bật cờ --save-demo
        if (!args.save_demo.empty()) {
            PoseDetector_DrawSkeleton(frame, pose_res);
            char hud[128];
            snprintf(hud, sizeof(hud), "FPS:%.1f | Prob:%.2f | %s",
                     current_fps, fall_res.prob, fall_res.fall_detected ? "FALL ALERT!" : "NORMAL");
            cv::putText(
                frame,
                hud,
                cv::Point(12, 28),
                cv::FONT_HERSHEY_SIMPLEX,
                0.7,
                fall_res.fall_detected ? cv::Scalar(0, 0, 255) : cv::Scalar(0, 255, 0),
                2
            );
            cv::imwrite(args.save_demo, frame);
        }

        // 8. In log kiểm tra
        if (fall_res.just_triggered) {
            printf("[CANH BAO TE NGA!] Frame #%d | Prob=%.3f (Logit=%.2f) | Theta=%.2f\n",
                   total_frames, fall_res.prob, fall_res.logit, feat_buf.last_theta);
        } else if (total_frames == 1 || (total_frames % 30) == 0) {
            printf("[Frame #%04d] FPS: %.1f | Person: %s | Win: %02d/%d | FallProb: %.3f | State: %s\n",
                   total_frames,
                   current_fps,
                   pose_res.detected ? "YES" : "NO ",
                   feat_buf.count,
                   VisionConfig::SEQ_LEN,
                   fall_res.prob,
                   fall_res.fall_detected ? "FALL" : "OK");
        }
    }

    printf("\n[Main] Dang giai phong tai nguyen NPU, RGA va MQTT...\n");

    AlertSender_Deinit(&alert_sender);
    FallClassifier_Deinit(&fall_clf);
    PoseDetector_Deinit(&pose_det);
    FrameSource_Deinit(&src);
    printf("[Main] Da dung an toan (Tong so frame: %d).\n", total_frames);
    
    return 0;
}