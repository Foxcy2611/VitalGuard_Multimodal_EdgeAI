"""
Script tiền xử lý dữ liệu video:
- Quét các video ngắn trong Data/Raw_Videos/Fall và Normal
- Chạy YOLOv8n-pose lấy 17 khớp xương -> trích xuất vector 38 chiều qua từng frame
- Cắt thành các cửa sổ trượt (SEQ_LEN = 20) và lưu ra file .npy trong Data/Processed/
"""

import random
from pathlib import Path
import cv2
import numpy as np
from ultralytics import YOLO

from Fall_Detection_Training.Config.Config import (
    DET_CONF_THRESH,
    KP_CONF_THRESH,
    MODELS_DIR,
    POSE_WEIGHTS,
    PROCESSED_DIR,
    RANDOM_SEED,
    RAW_FALL_DIR,
    RAW_NORMAL_DIR,
    SEQ_LEN,
    STRIDE_FALL,
    STRIDE_NORMAL,
    VAL_RATIO,
)
from Fall_Detection_Training.Src.Feature_Extractor import Extract_Frame_Feature

VIDEO_EXTS = {".mp4", ".avi", ".mov", ".mkv"}


def List_Videos(folder):
    """Lấy danh sách đường dẫn tất cả file video hợp lệ trong thư mục."""
    if not folder.exists():
        return []
    return sorted([p for p in folder.iterdir() if p.suffix.lower() in VIDEO_EXTS])


def Process_Video(video_path, pose_model):
    """
    Đọc 1 video và trích xuất thành các đoạn đặc trưng liên tục.
    Mỗi phần tử trả về là 1 mảng numpy shape = (số_frame_liên_tục, 38).
    """
    cap = cv2.VideoCapture(str(video_path))
    segments = []
    current_segment = []

    prev_hip = None
    prev_theta = None

    while True:
        ret, frame = cap.read()
        if not ret:
            break

        # Chạy YOLOv8n-pose trên từng frame
        results = pose_model(frame, conf=DET_CONF_THRESH, verbose=False)[0]

        # Nếu khung hình không phát hiện được người -> ngắt đoạn liên tục & reset trạng thái động học
        if results.boxes is None or len(results.boxes) == 0 or results.keypoints is None:
            if len(current_segment) > 0:
                segments.append(np.array(current_segment, dtype=np.float32))
                current_segment = []
            prev_hip = None
            prev_theta = None
            continue

        # Chọn đối tượng có diện tích Bounding Box lớn nhất làm người chính
        boxes = results.boxes.xyxy.cpu().numpy()
        areas = (boxes[:, 2] - boxes[:, 0]) * (boxes[:, 3] - boxes[:, 1])
        best_idx = int(np.argmax(areas))

        bbox = boxes[best_idx]
        kps = results.keypoints.data[best_idx].cpu().numpy()  # shape = (17, 3)

        # Trích xuất vector 38 chiều và cập nhật trạng thái frame trước
        feat, prev_hip, prev_theta = Extract_Frame_Feature(
            kps, bbox, prev_hip=prev_hip, prev_theta=prev_theta, kp_conf_thresh=KP_CONF_THRESH
        )
        current_segment.append(feat)

    cap.release()
    if len(current_segment) > 0:
        segments.append(np.array(current_segment, dtype=np.float32))

    return segments


def Build_Windows(segments, seq_len, stride):
    """Trượt cửa sổ độ dài seq_len với bước nhảy stride trên các đoạn liên tục."""
    windows = []
    for seg in segments:
        if len(seg) < seq_len:
            continue
        for start in range(0, len(seg) - seq_len + 1, stride):
            windows.append(seg[start : start + seq_len])
    return windows


def Main():
    fall_videos = List_Videos(RAW_FALL_DIR)
    normal_videos = List_Videos(RAW_NORMAL_DIR)

    if len(fall_videos) == 0 or len(normal_videos) == 0:
        print("[LỖI] Chưa có đủ video đầu vào!")
        print(f" -> Thư mục Fall ({RAW_FALL_DIR}): {len(fall_videos)} video")
        print(f" -> Thư mục Normal ({RAW_NORMAL_DIR}): {len(normal_videos)} video")
        print("Hãy bỏ ít nhất 2 video vào mỗi thư mục rồi chạy lại script.")
        return

    # Trộn ngẫu nhiên và chia Train/Val theo từng file video để tránh rò rỉ dữ liệu
    rng = random.Random(RANDOM_SEED)
    rng.shuffle(fall_videos)
    rng.shuffle(normal_videos)

    n_fall_val = max(1, int(len(fall_videos) * VAL_RATIO))
    n_norm_val = max(1, int(len(normal_videos) * VAL_RATIO))

    splits = {
        "train": [
            (fall_videos[n_fall_val:], 1, STRIDE_FALL),
            (normal_videos[n_norm_val:], 0, STRIDE_NORMAL),
        ],
        "val": [
            (fall_videos[:n_fall_val], 1, STRIDE_FALL),
            (normal_videos[:n_norm_val], 0, STRIDE_NORMAL),
        ],
    }

    # Nạp trọng số YOLOv8n-pose (tự động tải vào thư mục Models/ nếu chưa có)
    MODELS_DIR.mkdir(parents=True, exist_ok=True)
    weights_path = Path(POSE_WEIGHTS)
    if not weights_path.is_absolute():
        weights_path = MODELS_DIR / weights_path

    print(f"[INFO] Đang nạp mô hình Pose từ: {weights_path}")
    pose_model = YOLO(str(weights_path))

    PROCESSED_DIR.mkdir(parents=True, exist_ok=True)

    for split_name, groups in splits.items():
        X_list = []
        y_list = []

        print(f"\n--- Đang xử lý tập {split_name.upper()} ---")
        for video_list, label, stride in groups:
            label_name = "Fall" if label == 1 else "Normal"
            for vp in video_list:
                segs = Process_Video(vp, pose_model)
                wins = Build_Windows(segs, seq_len=SEQ_LEN, stride=stride)
                X_list.extend(wins)
                y_list.extend([label] * len(wins))
                print(f"[{label_name}] {vp.name} -> {len(wins)} windows")

        X_arr = np.array(X_list, dtype=np.float32)
        y_arr = np.array(y_list, dtype=np.float32)

        np.save(PROCESSED_DIR / f"X_{split_name}.npy", X_arr)
        np.save(PROCESSED_DIR / f"y_{split_name}.npy", y_arr)

        n_fall = int(y_arr.sum()) if len(y_arr) > 0 else 0
        n_norm = len(y_arr) - n_fall
        print(f"[DONE] X_{split_name}.npy: {X_arr.shape} | Fall={n_fall}, Normal={n_norm}")


if __name__ == "__main__":
    Main()