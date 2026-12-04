"""
Kiến trúc mạng Stacked LSTM 2 tầng (38 -> 64 -> 32 -> 1)
Khớp với tài liệu 02_LSTM_Architecture_and_Feature_Engineering.md
"""

import torch
import torch.nn as nn
from Fall_Detection_Training.Config.Config import (
    DROPOUT_RATE,
    LAYERS_HIDDEN_1,
    LAYERS_HIDDEN_2,
    NUM_FEATURES,
    SEQ_LEN,
)


class FallLSTM(nn.Module):
    def __init__(
        self,
        input_size=NUM_FEATURES,
        hidden_1=LAYERS_HIDDEN_1,
        hidden_2=LAYERS_HIDDEN_2,
        dropout=DROPOUT_RATE,
    ):
        super().__init__()

        # Tầng LSTM 1: học biến thiên cục bộ giữa các frame kề nhau (38 -> 64)
        self.lstm1 = nn.LSTM(input_size, hidden_1, batch_first=True)
        self.drop1 = nn.Dropout(p=dropout)

        # Tầng LSTM 2: tổng hợp diễn biến cả chuỗi 20 frame (64 -> 32)
        self.lstm2 = nn.LSTM(hidden_1, hidden_2, batch_first=True)
        self.drop2 = nn.Dropout(p=dropout)

        # Tầng tuyến tính cuối: nén 32 đặc trưng thành 1 giá trị Logit thô (chưa qua Sigmoid)
        self.fc = nn.Linear(hidden_2, 1)

    def forward(self, x):
        # x: mảng đầu vào shape (Batch, 20, 38)
        # Dấu "_" để bỏ qua bộ nhớ nháp (h_n, c_n), chỉ giữ lại mảng kết quả out1
        out1, _ = self.lstm1(x)         # out1 shape: (Batch, 20, 64)
        out1 = self.drop1(out1)

        out2, _ = self.lstm2(out1)      # out2 shape: (Batch, 20, 32)
        last_step = out2[:, -1, :]      # Cắt lấy kết quả của frame cuối cùng (thứ 20) -> (Batch, 32)
        last_step = self.drop2(last_step)

        logits = self.fc(last_step)     # logits shape: (Batch, 1)
        return logits


def Count_Parameters(model):
    """Đếm tổng số tham số huấn luyện được của mạng."""
    return sum(p.numel() for p in model.parameters() if p.requires_grad)


if __name__ == "__main__":
    model = FallLSTM()
    dummy_input = torch.randn(4, SEQ_LEN, NUM_FEATURES)  # Giả lập 4 đoạn video (20 frame x 38)
    output = model(dummy_input)

    print(f"Input shape : {tuple(dummy_input.shape)}")
    print(f"Output shape: {tuple(output.shape)}")
    print(f"Total params: {Count_Parameters(model):,}")