"""
Đây là bộ chuyển đổi toán học trung tâm: 
- Nó nhận đầu ra thô của YOLOv8n-pose (tọa độ pixel của 17 khớp xương + khung bao Bounding Box) ở từng khung hình 
- Tính ra vector 38 đặc trưng chuẩn hóa (34 hình học + 4 động học) theo đúng công thức trong file 02_LSTM_Architecture_and_Feature_Engineering.md
"""

import numpy as np
from Fall_Detection_Training.Config.Config import KP_CONF_THRESH, NUM_FEATURES

# Số thứ tự khớp xương dùng để chuẩn hóa
LEFT_SHOULDER   = 5     # Vai trái
RIGHT_SHOULDER  = 6     # Vai phải
LEFT_HIP        = 11    # Hông trái
RIGHT_HIP       = 12    # Hông phải

def Get_Midpoint(kps, idx1, idx2, conf_thresh):
    """
    Tính trung điểm 2 khớp đối xứng
    Nếu 1 bên bị che khuất (conf < conf_thresh) thì lấy khớp còn lại làm trung điểm
    """
    p1 = kps[idx1]
    p2 = kps[idx2]
    valid1 = p1[2] >= conf_thresh
    valid2 = p2[2] >= conf_thresh

    if valid1 and valid2:
        return (p1[:2] + p2[:2]) * 0.5
    elif valid1:
        return p1[:2].copy()
    elif valid2:
        return p2[:2].copy()
    else:
        return None

def Extract_Frame_Feature(keypoints, bbox, prev_hip=None, prev_theta=None, kp_conf_thresh=KP_CONF_THRESH):
    """
    keypoints: đầu ra thô của YOLOv8n-pose, shape = (17, 3)
    bbox: khung bao Bounding Box, shape = (4,)
    prev_hip: tọa độ hông trung bình của khung hình trước đó, shape = (2,)
    prev_theta: góc nghiêng của khung hình trước đó, scalar
    kp_conf_thresh: ngưỡng lọc khớp bị che khuất

    return: vector đặc trưng chuẩn hóa 38 chiều, shape = (38,)
    """

    x_min, y_min, x_max, y_max = bbox
    h_bbox      = max(float(y_max - y_min), 1e-6)
    bbox_center = np.array([(x_min + x_max) * 0.5, (y_min + y_max) * 0.5], dtype=np.float32)

    # 1. Xác định tâm hông và tâm vai
    curr_hip    = Get_Midpoint(keypoints, LEFT_HIP, RIGHT_HIP, kp_conf_thresh)
    if curr_hip is None:
        curr_hip = bbox_center

    curr_sh = Get_Midpoint(keypoints, LEFT_SHOULDER, RIGHT_SHOULDER, kp_conf_thresh)
    if curr_sh is None:
        curr_sh = np.array([bbox_center[0], bbox_center[1] - 0.25 * h_bbox], dtype=np.float32)

    # 2. Nhóm 1: 34 đặc trưng hình học chuẩn hóa (34 normalized geometric features)
    norm_kps = np.zeros((17, 2), dtype=np.float32)
    for i in range(17):
        if keypoints[i, 2] >= kp_conf_thresh:
            norm_kps[i, 0] = (keypoints[i, 0] - curr_hip[0]) / h_bbox
            norm_kps[i, 1] = (keypoints[i, 1] - curr_hip[1]) / h_bbox
    geom_features = norm_kps.flatten()  # shape = (34,)

    # 3. Nhóm 2: 4 đặc trưng động học (4 dynamic features)
    curr_theta = (2.0 / np.pi) * np.arctan2(
        abs(float(curr_sh[0] - curr_hip[0])),
        abs(float(curr_sh[1] - curr_hip[1])) + 1e-6,
    )

    if prev_hip is None or prev_theta is None:
        dy_hip  = 0.0
        dx_hip  = 0.0
        d_theta = 0.0
    else:
        dy_hip  = (curr_hip[1] - prev_hip[1]) / h_bbox
        dx_hip  = (curr_hip[0] - prev_hip[0]) / h_bbox
        d_theta = curr_theta - prev_theta

    kinematic_features = np.array([dy_hip, dx_hip, curr_theta, d_theta], dtype=np.float32)
    feature_vec = np.concatenate([geom_features, kinematic_features], axis=0)

    assert feature_vec.shape == (NUM_FEATURES,), f"Sai kích thước đặc trưng: {feature_vec.shape}"
    return feature_vec, curr_hip, curr_theta


# Chạy thử trực tiếp file này với dữ liệu giả lập để kiểm tra công thức
if __name__ == "__main__":
    # Frame 0: Đứng thẳng
    bbox_stand = np.array([100.0, 50.0, 200.0, 350.0], dtype=np.float32)
    kps_stand = np.zeros((17, 3), dtype=np.float32)
    kps_stand[:, 2] = 0.9
    kps_stand[LEFT_SHOULDER] = [130.0, 120.0, 0.9]
    kps_stand[RIGHT_SHOULDER] = [170.0, 120.0, 0.9]
    kps_stand[LEFT_HIP] = [135.0, 210.0, 0.9]
    kps_stand[RIGHT_HIP] = [165.0, 210.0, 0.9]

    # Frame 1: Đổ ngang xuống sàn
    bbox_fall = np.array([80.0, 240.0, 320.0, 360.0], dtype=np.float32)
    kps_fall = kps_stand.copy()
    kps_fall[LEFT_SHOULDER] = [110.0, 290.0, 0.9]
    kps_fall[RIGHT_SHOULDER] = [110.0, 310.0, 0.9]
    kps_fall[LEFT_HIP] = [230.0, 300.0, 0.9]
    kps_fall[RIGHT_HIP] = [230.0, 320.0, 0.9]

    f0, hip0, theta0 = Extract_Frame_Feature(kps_stand, bbox_stand)
    f1, hip1, theta1 = Extract_Frame_Feature(kps_fall, bbox_fall, prev_hip=hip0, prev_theta=theta0)    

    print(f"Frame 0 shape: {f0.shape} | Kinematic [dy, dx, theta, d_theta]: {np.round(f0[34:], 4)}")
    print(f"Frame 1 shape: {f1.shape} | Kinematic [dy, dx, theta, d_theta]: {np.round(f1[34:], 4)}")