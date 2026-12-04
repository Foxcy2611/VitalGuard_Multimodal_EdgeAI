"""
Chặng 1: Chuyển đổi trọng số PyTorch (fall_lstm_best.pt) sang định dạng trung gian ONNX (fall_lstm.onnx)
Chạy trên môi trường .venv-py311 (có PyTorch).
"""

import torch
from Fall_Detection_Training.Config.Config import MODELS_DIR, NUM_FEATURES, SEQ_LEN
from Fall_Detection_Training.Src.Model import FallLSTM


def Export_To_ONNX():
    pt_path = MODELS_DIR / "fall_lstm_best.pt"
    onnx_path = MODELS_DIR / "fall_lstm.onnx"

    if not pt_path.exists():
        print(f"[LỖI] Không tìm thấy file trọng số: {pt_path}")
        print("Hãy chạy Src/Train.py trước để tạo file fall_lstm_best.pt.")
        return

    # 1. Nạp kiến trúc mạng và trọng số tốt nhất lên CPU để export sạch
    device = torch.device("cpu")
    model = FallLSTM().to(device)
    model.load_state_dict(torch.load(pt_path, map_location=device))
    model.eval()

    # 2. Tạo đầu vào mẫu tĩnh (Batch = 1, Seq_Len = 20, Features = 38)
    # NPU RV1106 bắt buộc kích thước đầu vào cố định để trải phẳng (unroll) 20 bước LSTM
    dummy_input = torch.randn(1, SEQ_LEN, NUM_FEATURES, device=device)

    # 3. Xuất sang ONNX (opset_version=12 tương thích ổn định nhất với rknn-toolkit2 1.6.0)
    torch.onnx.export(
        model,
        dummy_input,
        str(onnx_path),
        export_params=True,
        opset_version=12,
        do_constant_folding=True,
        input_names=["pose_sequence"],
        output_names=["fall_logit"],
        dynamo=False,  # Ép gộp chung sơ đồ + trọng số vào 1 file .onnx duy nhất cho rknn-toolkit2
    )
    print(f"[DONE] Đã xuất mô hình ONNX tại: {onnx_path}")

    # 4. Kiểm tra cấu trúc đồ thị ONNX (nếu môi trường có cài sẵn gói onnx)
    try:
        import onnx

        onnx_model = onnx.load(str(onnx_path))
        onnx.checker.check_model(onnx_model)
        print("[OK] Đã kiểm tra đồ thị ONNX hợp lệ (không lỗi node/shape).")
    except ImportError:
        print("[INFO] Bỏ qua bước check đồ thị vì chưa cài gói 'onnx' trong .venv-py311.")


if __name__ == "__main__":
    Export_To_ONNX()