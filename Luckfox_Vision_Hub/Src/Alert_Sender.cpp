#include "Alert_Sender.h"
#include <arpa/inet.h>
#include <chrono>
#include <cstdio>
#include <cstring>
#include <fcntl.h>
#include <netinet/in.h>
#include <poll.h>
#include <sys/socket.h>
#include <unistd.h>
#include <vector>

using namespace std;

namespace {

constexpr size_t MAX_TX_QUEUE_SIZE = 4;

void EncodeRemainingLength(size_t len, vector<uint8_t>& out) {
    do {
        uint8_t encoded = static_cast<uint8_t>(len % 128);
        len /= 128;
        if (len > 0) {
            encoded |= 0x80;
        }
        out.push_back(encoded);
    } while (len > 0);
}

void AppendMqttString(const string& str, vector<uint8_t>& out) {
    const uint16_t len = static_cast<uint16_t>(str.size());
    out.push_back(static_cast<uint8_t>((len >> 8) & 0xFF));
    out.push_back(static_cast<uint8_t>(len & 0xFF));
    out.insert(out.end(), str.begin(), str.end());
}

bool SendAll(int sock_fd, const uint8_t* data, size_t len) {
    size_t sent_total = 0;
    while (sent_total < len) {
        const ssize_t n = send(sock_fd, data + sent_total, len - sent_total, MSG_NOSIGNAL);
        if (n <= 0) {
            return false;
        }
        sent_total += static_cast<size_t>(n);
    }
    return true;
}

int ConnectBrokerSocket(const string& ip, int port, const string& client_id) {
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    if (fd < 0) {
        return -1;
    }

    // Timeout gửi/nhận 1 giây để tránh treo luồng mạng
    timeval tv{};
    tv.tv_sec  = 1;
    tv.tv_usec = 0;
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));

    sockaddr_in addr{};
    addr.sin_family = AF_INET;
    addr.sin_port   = htons(static_cast<uint16_t>(port));
    if (inet_pton(AF_INET, ip.c_str(), &addr.sin_addr) <= 0) {
        close(fd);
        return -1;
    }

    if (connect(fd, reinterpret_cast<sockaddr*>(&addr), sizeof(addr)) < 0) {
        close(fd);
        return -1;
    }

    // 1. Gửi gói MQTT CONNECT (Protocol 3.1.1, Clean Session, KeepAlive = 60s)
    vector<uint8_t> var_and_payload = {
        0x00, 0x04, 'M', 'Q', 'T', 'T', // Protocol Name
        0x04,                           // Protocol Level 4 (3.1.1)
        0x02,                           // Clean Session
        0x00, 0x3C                      // Keep Alive = 60s
    };
    AppendMqttString(client_id, var_and_payload);

    vector<uint8_t> pkt;
    pkt.push_back(0x10); // CONNECT
    EncodeRemainingLength(var_and_payload.size(), pkt);
    pkt.insert(pkt.end(), var_and_payload.begin(), var_and_payload.end());

    if (!SendAll(fd, pkt.data(), pkt.size())) {
        close(fd);
        return -1;
    }

    // Chờ CONNACK (4 bytes: 0x20 0x02 0x00 0x00)
    uint8_t connack[4]{};
    if (recv(fd, connack, sizeof(connack), MSG_WAITALL) != 4 || connack[0] != 0x20 || connack[3] != 0x00) {
        close(fd);
        return -1;
    }

    // 2. Đăng ký nhận lệnh từ Qt6 qua topic CMD (SUBSCRIBE QoS 0)
    vector<uint8_t> sub_body = {0x00, 0x01}; // Packet ID = 1
    AppendMqttString(VisionConfig::MQTT_TOPIC_CMD, sub_body);
    sub_body.push_back(0x00); // QoS 0

    vector<uint8_t> sub_pkt;
    sub_pkt.push_back(0x82); // SUBSCRIBE
    EncodeRemainingLength(sub_body.size(), sub_pkt);
    sub_pkt.insert(sub_pkt.end(), sub_body.begin(), sub_body.end());

    if (!SendAll(fd, sub_pkt.data(), sub_pkt.size())) {
        close(fd);
        return -1;
    }

    return fd;
}

string BuildTelemetryJson(const string& device_id, const TelemetryPacket& pkt) {
    char buf[2048];
    int offset = snprintf(
        buf,
        sizeof(buf),
        "{\"device_id\":\"%s\",\"uptime_ms\":%llu,\"fps\":%.1f,"
        "\"person_detected\":%s,\"fall_detected\":%s,\"fall_prob\":%.3f,"
        "\"bbox\":[%.4f,%.4f,%.4f,%.4f],\"keypoints\":[",
        device_id.c_str(),
        static_cast<unsigned long long>(pkt.uptime_ms),
        pkt.fps,
        pkt.person_detected ? "true" : "false",
        pkt.fall_detected ? "true" : "false",
        pkt.fall_prob,
        pkt.bbox[0], pkt.bbox[1], pkt.bbox[2], pkt.bbox[3]
    );

    for (int k = 0; k < VisionConfig::NUM_KEYPOINTS; ++k) {
        if (offset < 0 || static_cast<size_t>(offset) >= sizeof(buf) - 64) {
            break;
        }
        offset += snprintf(
            buf + offset,
            sizeof(buf) - static_cast<size_t>(offset),
            "%s[%.4f,%.4f,%.2f]",
            (k == 0) ? "" : ",",
            pkt.norm_keypoints[static_cast<size_t>(k)].x,
            pkt.norm_keypoints[static_cast<size_t>(k)].y,
            pkt.norm_keypoints[static_cast<size_t>(k)].conf
        );
    }

    if (offset > 0 && static_cast<size_t>(offset) < sizeof(buf) - 3) {
        snprintf(buf + offset, sizeof(buf) - static_cast<size_t>(offset), "]}");
    }
    return string(buf);
}

bool PublishMqttMessage(int sock_fd, const string& topic, const string& payload) {
    vector<uint8_t> body;
    body.reserve(topic.size() + payload.size() + 4);
    AppendMqttString(topic, body);
    body.insert(body.end(), payload.begin(), payload.end());

    vector<uint8_t> pkt;
    pkt.reserve(body.size() + 5);
    pkt.push_back(0x30); // PUBLISH QoS 0
    EncodeRemainingLength(body.size(), pkt);
    pkt.insert(pkt.end(), body.begin(), body.end());

    return SendAll(sock_fd, pkt.data(), pkt.size());
}

bool PollIncomingCommands(int sock_fd, atomic<bool>& reset_flag) {
    pollfd pfd{};
    pfd.fd     = sock_fd;
    pfd.events = POLLIN;

    const int ret = poll(&pfd, 1, 20); // Chờ tối đa 20 ms
    if (ret < 0) {
        return false;
    }
    if (ret == 0 || !(pfd.revents & POLLIN)) {
        return true;
    }

    uint8_t hdr = 0;
    const ssize_t n = recv(sock_fd, &hdr, 1, 0);
    if (n <= 0) {
        return false; // Broker đã ngắt kết nối
    }

    // Giải mã Remaining Length
    size_t rem_len    = 0;
    size_t multiplier = 1;
    uint8_t digit     = 0;
    do {
        if (recv(sock_fd, &digit, 1, 0) <= 0) {
            return false;
        }
        rem_len += static_cast<size_t>(digit & 0x7F) * multiplier;
        multiplier *= 128;
    } while ((digit & 0x80) != 0);

    if (rem_len > 0 && rem_len <= 4096) {
        vector<char> buf(rem_len + 1, 0);
        size_t got = 0;
        while (got < rem_len) {
            const ssize_t r = recv(sock_fd, buf.data() + got, rem_len - got, 0);
            if (r <= 0) {
                return false;
            }
            got += static_cast<size_t>(r);
        }

        // Nếu nhận gói PUBLISH chứa chuỗi "reset_alert" từ Qt6 -> bật cờ reset
        if ((hdr & 0xF0) == 0x30) {
            const string raw_msg(buf.data(), rem_len);
            if (raw_msg.find("reset_alert") != string::npos) {
                reset_flag.store(true);
                printf("[AlertSender] Nhan lenh RESET_ALERT tu Qt6 Console!\n");
            }
        }
    }
    return true;
}

void MqttWorkerLoop(AlertSender* sender) {
    int  sock_fd        = -1;
    auto last_reconnect = chrono::steady_clock::now() - chrono::seconds(10);
    auto last_ping      = chrono::steady_clock::now();

    while (sender->running.load()) {
        // 1. Duy trì kết nối tới MQTT Broker (thử lại mỗi 3 giây nếu mất mạng)
        if (sock_fd < 0) {
            sender->connected.store(false);
            const auto now = chrono::steady_clock::now();
            if (chrono::duration_cast<chrono::seconds>(now - last_reconnect).count() >= 3) {
                last_reconnect = now;
                sock_fd = ConnectBrokerSocket(sender->broker_ip, sender->broker_port, sender->client_id);
                if (sock_fd >= 0) {
                    sender->connected.store(true);
                    last_ping = now;
                    printf("[AlertSender] Da ket noi MQTT Broker %s:%d\n",
                           sender->broker_ip.c_str(), sender->broker_port);
                }
            } else {
                this_thread::sleep_for(chrono::milliseconds(50));
                continue;
            }
        }

        if (sock_fd < 0) {
            continue;
        }

        // 2. Lấy gói tin từ hàng đợi ra gửi
        bool has_pkt = false;
        TelemetryPacket pkt{};
        {
            lock_guard<mutex> lock(sender->queue_mtx);
            if (!sender->tx_queue.empty()) {
                pkt = sender->tx_queue.front();
                sender->tx_queue.pop_front();
                has_pkt = true;
            }
        }

        if (has_pkt) {
            const string json = BuildTelemetryJson(sender->client_id, pkt);
            if (!PublishMqttMessage(sock_fd, VisionConfig::MQTT_TOPIC_TELEMETRY, json)) {
                fprintf(stderr, "[AlertSender] Mat ket noi khi gui MQTT, se tu dong ket noi lai...\n");
                close(sock_fd);
                sock_fd = -1;
                continue;
            }
            last_ping = chrono::steady_clock::now();
        }

        // 3. Gửi PINGREQ mỗi 25s để giữ kết nối sống
        const auto now = chrono::steady_clock::now();
        if (chrono::duration_cast<chrono::seconds>(now - last_ping).count() >= 25) {
            const uint8_t ping[2] = {0xC0, 0x00};
            if (!SendAll(sock_fd, ping, 2)) {
                close(sock_fd);
                sock_fd = -1;
                continue;
            }
            last_ping = now;
        }

        // 4. Đọc lệnh phản hồi từ Qt6 (non-blocking 20 ms)
        if (!PollIncomingCommands(sock_fd, sender->reset_cmd_received)) {
            close(sock_fd);
            sock_fd = -1;
        }
    }

    if (sock_fd >= 0) {
        const uint8_t disconnect_pkt[2] = {0xE0, 0x00};
        SendAll(sock_fd, disconnect_pkt, 2);
        close(sock_fd);
    }
    sender->connected.store(false);
}

} // namespace

bool AlertSender_Init(AlertSender* sender, const string& broker_ip, int broker_port, bool enabled) {
    if (!sender) {
        return false;
    }
    AlertSender_Deinit(sender);

    sender->broker_ip   = broker_ip;
    sender->broker_port = broker_port;
    sender->enabled     = enabled;
    sender->reset_cmd_received.store(false);

    if (!enabled) {
        printf("[AlertSender] Che do OFFLINE (--no-mqtt), bo qua gui MQTT.\n");
        return true;
    }

    sender->running.store(true);
    sender->worker_thread = thread(MqttWorkerLoop, sender);
    return true;
}

void AlertSender_Push(AlertSender* sender, const TelemetryPacket& pkt) {
    if (!sender || !sender->enabled || !sender->running.load()) {
        return;
    }

    lock_guard<mutex> lock(sender->queue_mtx);
    if (sender->tx_queue.size() >= MAX_TX_QUEUE_SIZE) {
        // Ưu tiên giữ lại gói vừa kích hoạt cảnh báo ngã, chỉ loại bỏ gói telemetry thường cũ nhất
        if (!sender->tx_queue.front().just_triggered) {
            sender->tx_queue.pop_front();
        } else if (sender->tx_queue.size() > 1) {
            sender->tx_queue.erase(sender->tx_queue.begin() + 1);
        }
    }
    sender->tx_queue.push_back(pkt);
}

bool AlertSender_ConsumeResetCmd(AlertSender* sender) {
    if (!sender) {
        return false;
    }
    return sender->reset_cmd_received.exchange(false);
}

void AlertSender_Deinit(AlertSender* sender) {
    if (!sender) {
        return;
    }
    if (sender->running.exchange(false)) {
        if (sender->worker_thread.joinable()) {
            sender->worker_thread.join();
        }
    }
    lock_guard<mutex> lock(sender->queue_mtx);
    sender->tx_queue.clear();
}