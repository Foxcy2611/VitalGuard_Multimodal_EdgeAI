/**
 * @file mqtt_protocol.h
 * @brief Thống nhất dữ liệu dùng chung (Shared Data Contract) cho hệ thống VitalGuard.
 *
 * @details
 * File header này định nghĩa toàn bộ cấu hình mạng cục bộ, danh sách MQTT Topic,
 * chính sách QoS, các hằng số định thời DSP/AI, máy trạng thái 5 bước (FSM),
 * cấu trúc dữ liệu nội bộ (Queue / Double Buffer / Ring Buffer) và chuẩn bản tin JSON.
 *
 * Được biên dịch tương thích chuẩn C99 / C++17 để dùng chung trực tiếp cho cả 4 thành phần:
 *   1. Luckfox_Vision_Hub (ARM Linux C++17 + RKNN NPU + libmosquitto)
 *   2. S3_Gateway         (ESP32-S3 Dual-Core FreeRTOS + ESP-IDF / Arduino)
 *   3. Network_Hub        (ESP32 / ESP32-C3 SoftAP + Embedded MQTT Broker)
 *   4. Qt6_Monitoring_Console (PC C++17 / QML + QtMqtt)
 *
 * @project  VitalGuard_Multimodal_EdgeAI
 * @author   Nguyễn Ngọc Chiến (B23DCVT061 - PTIT)
 * @version  1.0.0
 */

#ifndef VITALGUARD_MQTT_PROTOCOL_H
#define VITALGUARD_MQTT_PROTOCOL_H

#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

/* ============================================================================
 * 1. CẤU HÌNH MẠNG CỤC BỘ TỰ TRỊ (ZERO-ROUTER LOCAL MESH & BROKER)
 * ============================================================================
 * Network_Hub đóng vai trò Mini-Router độc lập phát điểm truy cập Wi-Fi (SoftAP)
 * tích hợp sẵn Embedded MQTT Broker tại cổng 1883.
 * Khóa cứng kênh phát (Channel 6) để tránh hiện tượng rớt kết nối khi giao diện
 * STA của ESP32 đi quét tìm mạng ngoài.
 */
#define VG_WIFI_AP_SSID             "VitalGuard_Hub"
#define VG_WIFI_AP_PASS             "vitalguard2026"
#define VG_WIFI_AP_CHANNEL          6
#define VG_WIFI_MAX_CLIENTS         4       /**< Tối đa 4 client: Luckfox, S3_Gateway, PC Qt6, Dự phòng */

#define VG_BROKER_IP                "192.168.4.1"
#define VG_BROKER_PORT              1883
#define VG_MQTT_KEEPALIVE_SEC       15      /**< Chu kỳ Keep-Alive TCP/MQTT (giây) */

/* ============================================================================
 * 2. DANH SÁCH MQTT TOPICS & CHÍNH SÁCH QoS / RETAINED
 * ============================================================================
 * Quy tắc phân luồng băng thông cho Embedded MQTT Broker trên ESP32:
 *   - Luồng sóng ECG tốc độ cao (5 gói/giây) dùng QoS 0 để không gây nghẽn ACK.
 *   - Các bản tin sự kiện, cảnh báo và trạng thái quan trọng dùng QoS 1 (+ Retained)
 *     để đảm bảo không mất gói và Qt 6 cập nhật ngay trạng thái khi mới kết nối.
 */

/** [Luckfox -> Hub -> S3_Gateway, Qt6] | QoS 1 | Gửi ngay khi LSTM chốt ngã */
#define VG_TOPIC_VISION_FALL        "vitalguard/vision/fall"

/** [Luckfox -> Hub -> S3_Gateway, Qt6] | QoS 0 | Gửi định kỳ mỗi 3s báo còn sống */
#define VG_TOPIC_VISION_HEARTBEAT   "vitalguard/vision/heartbeat"

/** [S3_Gateway -> Hub -> Qt6] | QoS 0 | Gửi mỗi 200ms (5 Hz), mỗi gói 50 mẫu ECG */
#define VG_TOPIC_GW_ECG             "vitalguard/gateway/ecg"

/** [S3_Gateway -> Hub -> Qt6] | QoS 1 + Retained | Gửi định kỳ mỗi 5s */
#define VG_TOPIC_GW_TELEMETRY       "vitalguard/gateway/telemetry"

/** [S3_Gateway -> Hub -> Qt6, Luckfox] | QoS 1 + Retained | Gửi ngay khi đổi trạng thái FSM */
#define VG_TOPIC_GW_FSM             "vitalguard/gateway/fsm"

/** [Qt6 -> Hub -> S3_Gateway, Luckfox] | QoS 1 | Lệnh điều khiển từ xa (ACK, PRIVACY) */
#define VG_TOPIC_CMD_CONTROL        "vitalguard/cmd/control"

/* ============================================================================
 * 3. HẰNG SỐ XỬ LÝ TÍN HIỆU (DSP), MÔ HÌNH AI & ĐỊNH THỜI HỢP NHẤT
 * ============================================================================ */

/* --- 3.1. Điện tâm đồ (AD8232 ECG 250 Hz & Double Buffer) --- */
#define VG_ECG_SAMPLE_RATE_HZ       250     /**< Tần số lấy mẫu cứng qua Timer ngắt 4ms */
#define VG_ECG_BATCH_SIZE           50      /**< Số mẫu mỗi gói MQTT (50 mẫu = 200ms) */
#define VG_ECG_DOUBLE_BUF_COUNT     2       /**< Ping-Pong Buffer (2 ngăn luân phiên Core 1 <-> Core 0) */
#define VG_ECG_HR_MIN_BPM           45      /**< Ngưỡng nhịp tim chậm bất thường (BPM) */
#define VG_ECG_HR_MAX_BPM           130     /**< Ngưỡng nhịp tim nhanh bất thường (BPM) */

/* --- 3.2. Bộ đệm chống giật trên Qt 6 (Jitter Ring Buffer) --- */
#define VG_QT_JITTER_DELAY_MS       350     /**< Độ trễ đệm chủ động (~85 mẫu) triệt tiêu jitter Wi-Fi */
#define VG_QT_RING_BUF_CAPACITY     250     /**< Sức chứa Ring Buffer trên PC (1 giây dữ liệu = 250 mẫu) */
#define VG_QT_RENDER_TICK_MS        16      /**< Chu kỳ vẽ QTimer (~60 FPS, rút 4 mẫu/nhịp) */

/* --- 3.3. Âm thanh khẩn cấp (INMP441 16 kHz & KWS 4 lớp) --- */
#define VG_AUDIO_SAMPLE_RATE_HZ     16000   /**< Tần số lấy mẫu chuẩn hóa I2S (16 kHz, Mono, 16-bit) */
#define VG_AUDIO_WINDOW_SAMPLES     16000   /**< Cửa sổ suy luận 1.0 giây */
#define VG_AUDIO_HOP_SAMPLES        4000    /**< Bước trượt 250ms (4 lần suy luận/giây) */
#define VG_KWS_NUM_CLASSES          4       /**< Số lớp đầu ra của mô hình TinyML INT8 */
#define VG_KWS_PROB_THRESHOLD       0.90f   /**< Lớp lọc 1: Ngưỡng xác suất tối thiểu */
#define VG_KWS_VOTE_MIN             2       /**< Lớp lọc 2: Tối thiểu 2/3 cửa sổ liên tiếp đạt ngưỡng */
#define VG_KWS_VOTE_WINDOW          3       /**< Lớp lọc 2: Kích thước cửa sổ bỏ phiếu đa số */
#define VG_KWS_REFRACTORY_MS        2500    /**< Lớp lọc 2: Thời gian trơ chống kích hoạt lặp (2.5 giây) */

/* --- 3.4. Thị giác không gian - thời gian (Pose 17 khớp + LSTM) --- */
#define VG_POSE_NUM_KEYPOINTS       17      /**< 17 điểm khớp chuẩn COCO */
#define VG_LSTM_SEQ_LEN             20      /**< Chuỗi trượt 20 khung hình (~1.5s ở 13 FPS) */
#define VG_LSTM_FEATURE_DIM         53      /**< 17*(x,y,conf) + vận tốc rơi dy + góc nghiêng thân */
#define VG_FALL_CONF_PREALARM       0.75f   /**< Ngưỡng ngã đơn luồng kích hoạt S1_PRE_ALARM */
#define VG_FALL_CONF_FUSION         0.70f   /**< Ngưỡng ngã khi kết hợp đa phương thức (Late-Fusion) */

/* --- 3.5. Định thời Máy trạng thái (FSM) & Cửa sổ Hợp nhất 3 luồng --- */
#define VG_FUSION_WINDOW_MS         5000    /**< Cửa sổ 5s xác nhận chéo (Pose + KWS / ECG) -> S3 */
#define VG_GRACE_VISION_ECG_MS      10000   /**< Cửa sổ ân hạn 10s cho cảnh báo từ Camera hoặc ECG */
#define VG_GRACE_AUDIO_MS           3000    /**< Cửa sổ ân hạn 3s cho cảnh báo từ giọng nói/ho sặc */
#define VG_VISION_HB_INTERVAL_MS    3000    /**< Chu kỳ Luckfox gửi Heartbeat (3 giây) */
#define VG_NODE_HB_TIMEOUT_MS       15000   /**< Mất Heartbeat quá 15s (lỡ 5 nhịp) -> S2_NODE_FAULT */

/* ============================================================================
 * 4. CÁC KIỂU LIỆT KÊ (ENUMERATIONS)
 * ============================================================================ */

/**
 * @brief 5 trạng thái hoạt động chính của hệ thống (Quản lý tập trung tại S3_Gateway)
 */
typedef enum {
    VG_FSM_S0_NORMAL     = 0,   /**< Giám sát bình thường (Pose-LSTM + KWS + ECG 250Hz) */
    VG_FSM_S1_PRE_ALARM  = 1,   /**< Tiền cảnh báo: Đếm ngược Grace Timer, bíp nhắc tại chỗ */
    VG_FSM_S2_NODE_FAULT = 2,   /**< Lỗi phần cứng/kết nối: Mất Heartbeat Luckfox hoặc tuột điện cực */
    VG_FSM_S3_EMERGENCY  = 3,   /**< Khẩn cấp: Hú còi cường độ cao + Gọi thoại & SMS qua SIM 4G */
    VG_FSM_S4_PRIVACY    = 4    /**< Chế độ riêng tư: Tạm dừng camera, vẫn duy trì KWS & ECG 24/7 */
} VG_FSM_State_t;

/**
 * @brief 4 lớp nhãn đầu ra của mô hình nhận diện âm thanh khẩn cấp (TinyML KWS)
 */
typedef enum {
    VG_KWS_KW_SOS         = 0,  /**< Từ khóa cầu cứu chủ động (ví dụ: "Help") */
    VG_KWS_DISTRESS_VOCAL = 1,  /**< Âm thanh bệnh lý phi ngôn ngữ: ho sặc, rên đau, thở dốc */
    VG_KWS_COMMUNICATION  = 2,  /**< Hội thoại giao tiếp thông thường trong phòng */
    VG_KWS_SILENCE_NOISE  = 3   /**< Tiếng ồn nền (quạt, điều hòa, bước chân, va chạm) */
} VG_KWS_Class_t;

/**
 * @brief Nguyên nhân kích hoạt chuyển đổi trạng thái FSM (Dùng để log & hiển thị UI)
 */
typedef enum {
    VG_TRIG_NONE           = 0, /**< Không có sự kiện / Đã xác nhận hủy (ACK) */
    VG_TRIG_VISION_FALL    = 1, /**< Phát hiện té ngã từ mạng Pose-LSTM */
    VG_TRIG_AUDIO_SOS      = 2, /**< Phát hiện từ khóa cầu cứu (KW_SOS) */
    VG_TRIG_AUDIO_DISTRESS = 3, /**< Phát hiện tiếng ho sặc / rên đau (DISTRESS_VOCAL) */
    VG_TRIG_ECG_ABNORMAL   = 4, /**< Nhịp tim vượt ngưỡng an toàn (< 45 hoặc > 130 BPM) */
    VG_TRIG_FUSION_5S      = 5, /**< Hợp nhất đa phương thức trong <= 5 giây (Leo thang thẳng S3) */
    VG_TRIG_NODE_TIMEOUT   = 6, /**< Mất gói Heartbeat từ Luckfox quá 15 giây */
    VG_TRIG_ECG_LEAD_OFF   = 7  /**< Tuột miếng dán điện cực ECG (LO+ / LO-) */
} VG_Trigger_Reason_t;

/**
 * @brief Các lệnh điều khiển từ xa (RPC) gửi từ Qt 6 Console xuống các mạch
 */
typedef enum {
    VG_CMD_ACK         = 0,     /**< Xác nhận hủy S1_PRE_ALARM hoặc tắt báo động S3 -> về S0 */
    VG_CMD_PRIVACY_ON  = 1,     /**< Bật chế độ riêng tư -> tạm dừng suy luận camera (S4) */
    VG_CMD_PRIVACY_OFF = 2      /**< Tắt chế độ riêng tư -> khôi phục giám sát camera (S0) */
} VG_Cmd_Type_t;

/**
 * @brief Chỉ số 17 khớp xương chuẩn COCO (Đồng bộ khớp nối giữa Luckfox và QML Canvas)
 */
typedef enum {
    VG_KPT_NOSE            = 0,
    VG_KPT_LEFT_EYE        = 1,
    VG_KPT_RIGHT_EYE       = 2,
    VG_KPT_LEFT_EAR        = 3,
    VG_KPT_RIGHT_EAR       = 4,
    VG_KPT_LEFT_SHOULDER   = 5,
    VG_KPT_RIGHT_SHOULDER  = 6,
    VG_KPT_LEFT_ELBOW      = 7,
    VG_KPT_RIGHT_ELBOW     = 8,
    VG_KPT_LEFT_WRIST      = 9,
    VG_KPT_RIGHT_WRIST     = 10,
    VG_KPT_LEFT_HIP        = 11,
    VG_KPT_RIGHT_HIP       = 12,
    VG_KPT_LEFT_KNEE       = 13,
    VG_KPT_RIGHT_KNEE      = 14,
    VG_KPT_LEFT_ANKLE      = 15,
    VG_KPT_RIGHT_ANKLE     = 16
} VG_COCO_Joint_t;

/* ============================================================================
 * 5. CẤU TRÚC DỮ LIỆU NỘI BỘ (QUEUE / RING BUFFER / PARSED PAYLOAD)
 * ============================================================================ */

/** @brief Tọa độ một điểm khớp xương đã chuẩn hóa [0.0, 1.0] */
typedef struct {
    float x;                    /**< Tọa độ ngang chuẩn hóa theo chiều rộng khung hình */
    float y;                    /**< Tọa độ dọc chuẩn hóa theo chiều cao khung hình */
    float conf;                 /**< Độ tin cậy của điểm khớp [0.0, 1.0] */
} VG_Keypoint_t;

/** @brief Bản tin sự kiện té ngã từ Luckfox_Vision_Hub */
typedef struct {
    bool          is_fall;                          /**< true nếu vượt ngưỡng ngã LSTM */
    float         fall_conf;                        /**< Xác suất ngã đầu ra của mạng LSTM [0.0, 1.0] */
    VG_Keypoint_t kpts[VG_POSE_NUM_KEYPOINTS];      /**< Mảng 17 khớp xương để Qt 6 dựng hình */
} VG_Vision_Fall_Msg_t;

/** @brief Bản tin nhịp sống (Heartbeat) từ Luckfox_Vision_Hub */
typedef struct {
    uint8_t  alive;             /**< 1 = Đang hoạt động bình thường */
    uint8_t  fps;               /**< Tốc độ xử lý NPU hiện tại (khung hình/giây) */
    bool     privacy_paused;    /**< true nếu camera đang tạm dừng theo lệnh S4_PRIVACY */
} VG_Vision_HB_Msg_t;

/** @brief Gói lô 50 mẫu ECG (200ms) truyền từ S3_Gateway sang Qt 6 */
typedef struct {
    uint32_t seq;                                   /**< Số thứ tự gói tăng dần để Qt 6 phát hiện rớt gói */
    uint16_t fs;                                    /**< Tần số lấy mẫu (250 Hz) */
    uint8_t  lead_off;                              /**< 1 = Tuột điện cực (LO+/LO-), 0 = Tiếp xúc tốt */
    int16_t  samples[VG_ECG_BATCH_SIZE];            /**< 50 mẫu biên độ ECG đã lọc Notch 50Hz & BP */
} VG_ECG_Batch_Msg_t;

/** @brief Bản tin chỉ số sinh tồn & trạng thái phần cứng định kỳ 5 giây */
typedef struct {
    uint16_t       hr_bpm;      /**< Nhịp tim tính từ khoảng R-R (BPM), 0 nếu đang tuột điện cực */
    uint8_t        lead_off;    /**< Trạng thái điện cực ECG (0 hoặc 1) */
    VG_KWS_Class_t kws_state;   /**< Nhãn âm thanh mới nhất nhận diện được */
    int8_t         wifi_rssi;   /**< Cường độ sóng Wi-Fi tới Network_Hub (dBm) */
    uint8_t        sim_csq;     /**< Chất lượng sóng mạng di động SIM A7680C (0..31, 99=lỗi) */
} VG_Telemetry_Msg_t;

/** @brief Bản tin đồng bộ trạng thái FSM của toàn hệ thống */
typedef struct {
    VG_FSM_State_t      state;              /**< Trạng thái hiện tại (S0..S4) */
    VG_Trigger_Reason_t trigger;            /**< Nguyên nhân dẫn đến trạng thái này */
    uint16_t            grace_remaining_ms; /**< Thời gian đếm ngược còn lại nếu đang ở S1 (ms) */
} VG_FSM_Msg_t;

/* ============================================================================
 * 6. ĐẶC TẢ CHUẨN CHUỖI JSON TRÊN TỪNG MQTT TOPIC
 * ============================================================================
 * 1) vitalguard/vision/fall (QoS 1):
 *    {"event":"FALL","conf":0.94,"kpts":[[0.51,0.72],[0.52,0.70],...]}
 *    (Mảng kpts gồm đúng 17 cặp [x, y] làm tròn 2-3 chữ số thập phân để nhẹ gói tin)
 *
 * 2) vitalguard/vision/heartbeat (QoS 0, mỗi 3s):
 *    {"alive":1,"fps":12,"privacy":0}
 *
 * 3) vitalguard/gateway/ecg (QoS 0, mỗi 200ms = 5 Hz):
 *    {"seq":1024,"fs":250,"lead_off":0,"samples":[12,-5,38,142,-45,...]}
 *    (Mảng samples chứa đúng 50 số nguyên int16_t)
 *
 * 4) vitalguard/gateway/telemetry (QoS 1 + Retained, mỗi 5s):
 *    {"hr":78,"lead_off":0,"kws":"SILENCE_NOISE","rssi":-58,"sim_csq":24}
 *
 * 5) vitalguard/gateway/fsm (QoS 1 + Retained, ngay khi chuyển trạng thái):
 *    {"state":"S3_EMERGENCY","trigger":"FUSION_5S","grace_ms":0}
 *
 * 6) vitalguard/cmd/control (QoS 1, theo thao tác trên Qt 6):
 *    {"cmd":"ACK"} | {"cmd":"PRIVACY_ON"} | {"cmd":"PRIVACY_OFF"}
 * ========================================================================== */

/* ============================================================================
 * 7. HÀM TIỆN ÍCH CHUYỂN ĐỔI ENUM <-> CHUỖI (DÙNG CHUNG CHO CẢ 3 KHỐI & QT 6)
 * ============================================================================ */

static inline const char* VG_FSM_State_to_str(VG_FSM_State_t state) {
    switch (state) {
        case VG_FSM_S0_NORMAL:     return "S0_NORMAL";
        case VG_FSM_S1_PRE_ALARM:  return "S1_PRE_ALARM";
        case VG_FSM_S2_NODE_FAULT: return "S2_NODE_FAULT";
        case VG_FSM_S3_EMERGENCY:  return "S3_EMERGENCY";
        case VG_FSM_S4_PRIVACY:    return "S4_PRIVACY";
        default:                   return "UNKNOWN";
    }
}

static inline const char* VG_KWS_Class_to_str(VG_KWS_Class_t cls) {
    switch (cls) {
        case VG_KWS_KW_SOS:         return "KW_SOS";
        case VG_KWS_DISTRESS_VOCAL: return "DISTRESS_VOCAL";
        case VG_KWS_COMMUNICATION:  return "COMMUNICATION";
        case VG_KWS_SILENCE_NOISE:  return "SILENCE_NOISE";
        default:                    return "UNKNOWN";
    }
}

static inline const char* VG_Trigger_Reason_to_str(VG_Trigger_Reason_t trig) {
    switch (trig) {
        case VG_TRIG_NONE:           return "NONE";
        case VG_TRIG_VISION_FALL:    return "VISION_FALL";
        case VG_TRIG_AUDIO_SOS:      return "AUDIO_SOS";
        case VG_TRIG_AUDIO_DISTRESS: return "AUDIO_DISTRESS";
        case VG_TRIG_ECG_ABNORMAL:   return "ECG_ABNORMAL";
        case VG_TRIG_FUSION_5S:      return "FUSION_5S";
        case VG_TRIG_NODE_TIMEOUT:   return "NODE_TIMEOUT";
        case VG_TRIG_ECG_LEAD_OFF:   return "ECG_LEAD_OFF";
        default:                     return "NONE";
    }
}

static inline const char* VG_Cmd_Type_to_str(VG_Cmd_Type_t cmd) {
    switch (cmd) {
        case VG_CMD_ACK:         return "ACK";
        case VG_CMD_PRIVACY_ON:  return "PRIVACY_ON";
        case VG_CMD_PRIVACY_OFF: return "PRIVACY_OFF";
        default:                 return "UNKNOWN";
    }
}

#ifdef __cplusplus
}
#endif

#endif /* VITALGUARD_MQTT_PROTOCOL_H */