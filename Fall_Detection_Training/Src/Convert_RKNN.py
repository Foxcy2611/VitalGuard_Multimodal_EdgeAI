"""
Chặng 2: Lượng tử hóa INT8 và biên dịch mô hình ONNX sang định dạng RKNN cho chip RV1106.
LƯU Ý: Chạy script này bằng môi trường .venv-rknn (có cài rknn-toolkit2 1.6.0).

Chạy script này bằng lệnh sau ở terminal gốc của dự án 
    PYTHONPATH=$(pwd) ./Tools/.venv-rknn/bin/python Fall_Detection_Training/Src/Convert_RKNN.py
"""

import shutil
import numpy as np
from rknn.api import RKNN

from Fall_Detection_Training.Config.Config import (
    MODELS_DIR,
    NUM_FEATURES,
    PROCESSED_DIR,
    RANDOM_SEED,
    RKNN_OUTPUT_PATH,
    SEQ_LEN,
)


def Prepare_Calibration_Dataset(calib_dir, list_txt_path, num_samples=60):
    """
    Tạo tập mẫu hiệu chuẩn (Calibration) gồm các file .npy kích thước (1, 20, 38)
    để rknn-toolkit2 tính toán dải lượng tử hóa INT8 chính xác.
    """
    if calib_dir.exists():
        shutil.rmtree(calib_dir)
    calib_dir.mkdir(parents=True, exist_ok=True)

    x_val_path = PROCESSED_DIR / "X_val.npy"
    x_train_path = PROCESSED_DIR / "X_train.npy"

    if x_val_path.exists():
        data = np.load(x_val_path)
        print(f"[INFO] Lấy mẫu hiệu chuẩn từ dữ liệu thật: {x_val_path}")
    elif x_train_path.exists():
        data = np.load(x_train_path)
        print(f"[INFO] Lấy mẫu hiệu chuẩn từ dữ liệu thật: {x_train_path}")
    else:
        print("[CẢNH BÁO] Chưa có dữ liệu thật -> Tạo 60 mẫu hiệu chuẩn giả lập để test convert!")
        rng = np.random.default_rng(RANDOM_SEED)
        data = rng.uniform(-1.0, 1.0, size=(num_samples, SEQ_LEN, NUM_FEATURES)).astype(np.float32)

    rng = np.random.default_rng(RANDOM_SEED)
    count = min(len(data), num_samples)
    indices = rng.choice(len(data), size=count, replace=False)

    with open(list_txt_path, "w", encoding="utf-8") as f:
        for idx_i, sample_idx in enumerate(indices):
            sample = data[sample_idx : sample_idx + 1].astype(np.float32)  # shape (1, 20, 38)
            sample_path = calib_dir / f"calib_{idx_i:03d}.npy"
            np.save(sample_path, sample)
            f.write(f"{sample_path.resolve()}\n")

    return data[indices[0] : indices[0] + 1].astype(np.float32)


def Convert_To_RKNN():
    onnx_path = MODELS_DIR / "fall_lstm.onnx"
    if not onnx_path.exists():
        print(f"[LỖI] Không tìm thấy file ONNX: {onnx_path}")
        print("Hãy chạy Src/Export_ONNX.py bằng .venv-py311 trước.")
        return

    calib_dir = MODELS_DIR / "calib_tmp"
    calib_txt = MODELS_DIR / "calib_dataset.txt"
    test_sample = Prepare_Calibration_Dataset(calib_dir, calib_txt, num_samples=60)

    RKNN_OUTPUT_PATH.parent.mkdir(parents=True, exist_ok=True)

    rknn = RKNN(verbose=False)

    # 1. Cấu hình biên dịch cho NPU RV1106
    # Không truyền mean_values/std_values vì đầu vào đã là vector float32 chuẩn hóa (không phải ảnh RGB 0..255)
    print("[1/4] Đang cấu hình RKNN cho nền tảng rv1106...")
    ret = rknn.config(target_platform="rv1106")
    if ret != 0:
        print("[LỖI] rknn.config thất bại!")
        return

    # 2. Nạp đồ thị ONNX
    print(f"[2/4] Đang nạp mô hình ONNX: {onnx_path}")
    ret = rknn.load_onnx(model=str(onnx_path))
    if ret != 0:
        print("[LỖI] rknn.load_onnx thất bại!")
        return

    # 3. Build và lượng tử hóa INT8
    print("[3/4] Đang biên dịch và lượng tử hóa INT8...")
    ret = rknn.build(do_quantization=True, dataset=str(calib_txt))
    if ret != 0:
        print("[LỖI] rknn.build thất bại!")
        return

    # 4. Xuất file .rknn
    print(f"[4/4] Đang xuất file RKNN ra: {RKNN_OUTPUT_PATH}")
    ret = rknn.export_rknn(str(RKNN_OUTPUT_PATH))
    if ret != 0:
        print("[LỖI] rknn.export_rknn thất bại!")
        return

    # 5. Chạy thử suy luận trên simulator PC để kiểm tra tính toàn vẹn của file .rknn
    print("\n[TEST] Đang chạy thử suy luận trên simulator RKNN...")
    ret = rknn.init_runtime()
    if ret == 0:
        outputs = rknn.inference(inputs=[test_sample])
        logit_val = float(outputs[0].flatten()[0])
        prob_val = 1.0 / (1.0 + np.exp(-logit_val))
        print(f"[OK] Suy luận thành công! Output shape: {outputs[0].shape} | Logit: {logit_val:.4f} | Prob: {prob_val:.4f}")
    else:
        print("[CẢNH BÁO] Không khởi tạo được simulator trên PC, nhưng file .rknn đã xuất xong.")

    rknn.release()

    # Dọn dẹp file tạm calibration
    if calib_dir.exists():
        shutil.rmtree(calib_dir)
    if calib_txt.exists():
        calib_txt.unlink()

    print(f"\n[HOÀN TẤT] File sẵn sàng triển khai lên RV1106: {RKNN_OUTPUT_PATH}")


if __name__ == "__main__":
    Convert_To_RKNN()