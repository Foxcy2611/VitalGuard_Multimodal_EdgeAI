import math
from pathlib import Path

# 1. Đường dẫn gốc của Fall Detectiong Training

BASE_DIR = Path(__file__).resolve().parent.parent

# 2. Các thư mục chứa dữ liệu và mô hình

RAW_FALL_DIR    = BASE_DIR / "Data" / "Raw_Videos" / "Fall"
RAW_NORMAL_DIR  = BASE_DIR / "Data" / "Raw_Videos" / "Normal"

PROCESSED_DIR   = BASE_DIR / "Data" / "Processed"

MODELS_DIR      = BASE_DIR / "Models"

RUNS_DIR        = BASE_DIR / "Runs"

POSE_WEIGHTS        = "yolov8n-pose.pt"
RKNN_OUTPUT_PATH    = BASE_DIR / "Models" / "fall_lstm_rv1106.rknn"

# 3. Thông số cắt cửa sổ và chia tập dữ liệu

# Theo 02_LSTM_Architecture_and_Feature_Engineering.md
# Thông số trích xuất đặc trưng 
SEQ_LEN         = 20    # Số frame trong 1 cửa sổ trượt
NUM_FEATURES    = 38    # 34 tọa độ chuẩn hóa + 4 đặc trưng động học
KP_CONF_THRESH  = 0.3   # Ngưỡng lọc khớp bị che khuất, khớp nào có conf < 0.3 sẽ bị ép về (0, 0)
DET_CONF_THRESH = 0.5   # Ngưỡng phát hiện người của YOLOv8n-pose

# Thông số cắt cửa sổ và chia tập dữ liệu
# Trượt dày giúp nhân bản thêm mẫu té ngã ở nhiều pha lệch thời gian khác nhau.
STRIDE_FALL     = 2     # Bước nhảy cửa sổ trượt cho video Fall

# Trượt thưa giúp giảm số lượng mẫu Normal, tránh mất cân bằng dữ liệu.
STRIDE_NORMAL   = 5    # Bước nhảy cửa sổ trượt cho video Normal

VAL_RATIO       = 0.2   # Tỷ lệ chia tập Validation
RANDOM_SEED     = 42    # Hạt giống ngẫu nhiên để tái lập kết quả

# 4. Thông số huấn luyện mô hình LSTM

# Số nút ẩn của cấu trúc 2 tầng LSTM (Cấu trúc hình phễu 38 -> 64 -> 32 -> 1)
LAYERS_HIDDEN_1 = 64
LAYERS_HIDDEN_2 = 32

# Tỷ lệ ngắt kết nỗi ngẫu nhiên chống học vẹt
DROPOUT_RATE    = 0.2

# Số lượng chuỗi cửa sổ trong 1 bước huấn luyện (batch size)
BATCH_SIZE      = 64

# Số vòng huấn luyện (epochs)
EPOCHS          = 100

# Tốc độ học (learning rate) ban đầu
LEARNING_RATE   = 1e-3

# Ngưỡng xác suất đầu ra để kết luận là 1 lần ngã (fall) hay không (normal)
FALL_PROB_THRESH = 0.80

# Ngưỡng Logit thô tương ứng (z >= ln(p / (1 - p)) ~ 1.386)
# Dùng để so sánh trực tiếp đầu ra Linear(32, 1) trên C++ Luckfox mà không cần tính hàm exp().
FALL_LOGIT_THRESH = math.log(FALL_PROB_THRESH / (1 - FALL_PROB_THRESH))