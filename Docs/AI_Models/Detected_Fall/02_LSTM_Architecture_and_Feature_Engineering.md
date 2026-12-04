# Kiến trúc Mạng LSTM & Kỹ thuật Trích xuất Đặc trưng Động học (Model 2)

## 1. Tổng quan bài toán phân loại chuỗi thời gian

Sau khi **Model 1 (`YOLOv8n-pose`)** trích xuất được tọa độ 17 điểm khớp xương (COCO Keypoints) trên từng khung hình, bài toán phát hiện té ngã chuyển về dạng **phân loại chuỗi thời gian đa biến (Multivariate Time-Series Classification)**.

Thay vì đánh giá từng khung hình độc lập, hệ thống duy trì một **cửa sổ trượt (Sliding Window)** gồm $T = 20$ khung hình liên tiếp (tương đương khoảng $1.3 - 1.5\text{ giây}$ ở tốc độ $15\text{ FPS}$). Tại mỗi bước thời gian $t$, một vector đặc trưng $F_t \in \mathbb{R}^{38}$ được xây dựng và đưa vào mạng **LSTM (Long Short-Term Memory)** để phân loại trạng thái thành 2 lớp: `Normal` (Bình thường) và `Fall` (Té ngã).

---

## 2. Kỹ thuật trích xuất đặc trưng (38 chiều / Frame)

Mỗi khung hình $t$ cung cấp tập 17 điểm khớp $K_i(t) = (x_i, y_i, c_i)$ với $i \in \{0, 1, \dots, 16\}$ gồm
- $(x_i, y_i)$: Tọa độ điểm, với 17 điểm mỗi tọa độ suy ra tổng 34 điểm
- $c_i$: Độ tự tin của mô hình rằng khớp đó thực sự có mặt và nhìn thấy được

Ngoài ra, khung hình còn cung cấp hộp bao đối tượng (Bounding Box) có chiều cao $H_{\text{bbox}}(t) = y_{\max}(t) - y_{\min}(t)$.

### 2.1. Chọn điểm mốc giải phẫu (Anatomical Reference Points)

Từ 17 khớp chuẩn COCO, xác định hai điểm tâm cốt lõi của trục thân người:
* **Tâm hông (Hip Center):** Trung điểm của khớp hông trái ($i = 11$) và khớp hông phải ($i = 12$):

$$x_{\text{hip}}(t) = \frac{x_{11}(t) + x_{12}(t)}{2}, \quad y_{\text{hip}}(t) = \frac{y_{11}(t) + y_{12}(t)}{2}$$

* **Tâm vai (Shoulder Center):** Trung điểm của khớp vai trái ($i = 5$) và khớp vai phải ($i = 6$):

$$x_{\text{sh}}(t) = \frac{x_{5}(t) + x_{6}(t)}{2}, \quad y_{\text{sh}}(t) = \frac{y_{5}(t) + y_{6}(t)}{2}$$

### 2.2. Nhóm 1: 34 đặc trưng hình học chuẩn hóa bất biến tỷ lệ

Để mô hình không bị sai lệch khi đối tượng đứng gần hay đứng xa camera, toàn bộ tọa độ pixel của 17 khớp được dời gốc tọa độ về **tâm hông** và chia chuẩn hóa cho chiều cao hộp bao $H_{\text{bbox}}(t)$:

$$\hat{x}_i(t) = \frac{x_i(t) - x_{\text{hip}}(t)}{H_{\text{bbox}}(t)}, \quad \hat{y}_i(t) = \frac{y_i(t) - y_{\text{hip}}(t)}{H_{\text{bbox}}(t)}$$

> **Xử lý khớp bị che khuất (Occlusion Masking):** Nếu điểm khớp thứ $i$ có độ tin cậy $c_i(t) < 0.3$, gán trực tiếp $\hat{x}_i(t) = 0$ và $\hat{y}_i(t) = 0$ nhằm ngăn chặn nhiễu tọa độ rác làm sai lệch trạng thái ẩn của LSTM.

### 2.3. Nhóm 2: 4 đặc trưng động học vật lý (Kinematic Features)

Đây là nhóm đặc trưng quyết định giúp mạng phân biệt hành vi **té ngã đột ngột** với các hành vi **nằm xuống chậm rãi hoặc cúi gập người**:

1. **Vận tốc rơi theo trục dọc của tâm hông ($\Delta y_{\text{HIP}}$):** Đo tốc độ hạ độ cao của trọng tâm cơ thể giữa hai khung hình liên tiếp (chuẩn hóa theo $H_{\text{bbox}}$):

$$\Delta y_{\text{HIP}}(t) = \frac{y_{\text{hip}}(t) - y_{\text{hip}}(t-1)}{H_{\text{bbox}}(t)}$$

2. **Vận tốc dịch chuyển ngang của tâm hông ($\Delta x_{\text{HIP}}$):** Hỗ trợ nhận diện các cú ngã trượt ngang hoặc ngã sang hai bên:

$$\Delta x_{\text{HIP}}(t) = \frac{x_{\text{hip}}(t) - x_{\text{hip}}(t-1)}{H_{\text{bbox}}(t)}$$

3. **Góc nghiêng trục thân người ($\theta$):** Góc hợp bởi vector trục vai–hông với phương thẳng đứng (chuẩn hóa về đoạn $[0, 1]$ bằng cách chia cho $\frac{\pi}{2}$):

$$\theta(t) = \frac{2}{\pi} \arctan2\Big(\vert{}x_{\text{sh}}(t) - x_{\text{hip}}(t)\vert{},\; \vert{}y_{\text{hip}}(t) - y_{\text{sh}}(t)\vert{} + \epsilon\Big)$$

*(Với $\epsilon = 10^{-6}$ để tránh chia cho $0$; $\theta \approx 0$ khi đứng thẳng và $\theta \approx 1$ khi nằm ngang).*

4. **Tốc độ biến thiên góc nghiêng ($\Delta \theta$):** Đo gia tốc góc khi cơ thể mất thăng bằng và đổ sập xuống sàn:

$$\Delta \theta(t) = \theta(t) - \theta(t-1)$$

---

## 3. Kiến trúc mạng LSTM (Sequence Classifier)

Mạng được thiết kế theo cấu trúc **Stacked LSTM 2 tầng hình phễu (`38 -> 64 -> 32 -> 1`)**, tối ưu đồng thời khả năng trích xuất động học chuỗi thời gian và hiệu năng suy luận sau khi trải phẳng đồ thị (Graph Unrolling) trên NPU RV1106.

### 3.1. Sơ đồ luồng dữ liệu (Tensor Flow)

```text
Input Tensor: (B, 20, 38)
       │
       ▼
┌────────────────────────────────────────────────────────┐
│  LSTM Layer 1                                          │
│  • input_size = 38, hidden_size = 64                   │
│  • Xuất toàn bộ chuỗi bước thời gian -> (B, 20, 64)    │
└────────────────────────────────────────────────────────┘
       │
       ▼
  Dropout (p = 0.2)   [Chỉ kích hoạt khi Train]
       │
       ▼
┌────────────────────────────────────────────────────────┐
│  LSTM Layer 2                                          │
│  • input_size = 64, hidden_size = 32                   │
│  • Lấy trạng thái ẩn cuối h_20 -> (B, 32)              │
└────────────────────────────────────────────────────────┘
       │
       ▼
  Dropout (p = 0.2)   [Chỉ kích hoạt khi Train]
       │
       ▼
┌────────────────────────────────────────────────────────┐
│  Fully Connected (Linear)                              │
│  • in_features = 32 -> out_features = 1 (Raw Logit z)  │
└────────────────────────────────────────────────────────┘
       │
       ▼
  Sigmoid: P(Fall) = 1 / (1 + exp(-z))
```

### 3.2. Chi tiết các tầng mạng & Số lượng tham số

Số lượng tham số của mỗi tầng LSTM (theo chuẩn PyTorch gồm hai vector bias $b_{ih}$ và $b_{hh}$ cho 4 cổng `Input`, `Forget`, `Cell`, `Output`) được xác định bởi công thức:

$$
N_{\text{params}} = 4 \times \left( d_{\text{in}} \cdot d_{\text{out}} + d_{\text{out}}^2 + 2 d_{\text{out}} \right)
$$

| Tầng (Layer) | Kích thước vào | Kích thước ra | Số tham số | Chức năng xử lý |
| :--- | :---: | :---: | :---: | :--- |
| **Input Window** | `(B, 20, 38)` | `(B, 20, 38)` | `0` | Chuỗi 20 vector đặc trưng hình học & động học liên tiếp (~1.3–1.5s). |
| **LSTM Layer 1** | `(B, 20, 38)` | `(B, 20, 64)` | `26,624` | Tổ hợp chéo 38 tọa độ/vận tốc để bắt các vi chuyển động cục bộ giữa các frame kề nhau. |
| **Dropout (0.2)** | `(B, 20, 64)` | `(B, 20, 64)` | `0` | Ngắt ngẫu nhiên 20% kết nối lúc huấn luyện để chống học vẹt nhiễu tọa độ. |
| **LSTM Layer 2** | `(B, 20, 64)` | `(B, 32)` | `12,544` | Tổng hợp toàn bộ diễn biến 20 bước thành vector ngữ cảnh cuối $h_{20} \in \mathbb{R}^{32}$. |
| **Dropout (0.2)** | `(B, 32)` | `(B, 32)` | `0` | Regularization trước lớp phân loại tuyến tính cuối cùng. |
| **Linear Head** | `(B, 32)` | `(B, 1)` | `33` | Ánh xạ $h_{20}$ sang giá trị **Logit** thô $z \in \mathbb{R}$. |
| **Tổng cộng** | — | — | **`39,201`** | **~153 KB (FP32)** / **~39 KB (INT8)** |

### 3.3. Cơ sở lựa chọn kiến trúc & Hàm đầu ra

1. **Cấu trúc hình phễu (`38 -> 64 -> 32`):**
   * Mặc dù vector đầu vào có 38 chiều, khung xương người 2D thực tế chỉ có khoảng **12–16 bậc tự do vật lý** do bị ràng buộc bởi chiều dài xương. Mở rộng lên **64** ở tầng 1 tạo không gian đủ rộng để tách bạch các tổ hợp khớp đặc trưng (ví dụ: *hông hạ thấp + thân đổ ngang* khi ngã khác với *hông hạ thấp + gối gập sâu* khi ngồi).
   * Thu hẹp về **32** ở tầng 2 đóng vai trò nút thắt thông tin (Information Bottleneck), ép mạng loại bỏ rung lắc nhỏ từ Model 1 và chỉ giữ lại đặc trưng động học cốt lõi trước khi phân loại.
2. **Độ sâu 2 tầng (Stacked 2-Layer):**
   * Cửa sổ 1.3–1.5 giây chỉ tồn tại hai cấp độ biến thiên thời gian: **cấp vi mô** (gia tốc rơi $\Delta y_{\text{HIP}}$, tốc độ xoay $\Delta \theta$ giữa 2–3 frame) do Tầng 1 đảm nhiệm, và **cấp vĩ mô** (trình tự pha *đứng $\rightarrow$ mất thăng bằng $\rightarrow$ nằm sàn*) do Tầng 2 tổng hợp. Chồng thêm tầng 3–4 không cải thiện biểu diễn mà làm tăng sai số lượng tử hóa tích lũy qua các cổng `Sigmoid`/`Tanh` khi trải phẳng 20 bước trên NPU RV1106.
   * Kích thước các lớp (`64`, `32`) là bội số của 32, khớp với kích thước khối nhân ma trận (MAC array) của phần cứng NPU, tránh đệm thừa bộ nhớ.
3. **Đầu ra 1 nút `Linear(32, 1)` + `Sigmoid` thay vì `Softmax` 2 nút:**
   * Với bài toán nhị phân (`Normal` vs `Fall`), 1 đầu ra duy nhất loại bỏ bậc tự do dư thừa ($P(\text{Normal}) = 1 - P(\text{Fall})$) và cho phép dùng trực tiếp hàm mất mát **`BCEWithLogitsLoss(pos_weight=...)`** để cân bằng trọng số khi số mẫu `Normal` áp đảo số mẫu `Fall`.
   * Khi triển khai C++ trên Luckfox, chương trình không cần tính hàm mũ `exp()` của `Sigmoid` mà chỉ cần so sánh trực tiếp giá trị Logit $z$ với ngưỡng nghịch đảo:

$$
P(\text{Fall}) \ge \tau \iff z \ge \ln\left(\frac{\tau}{1 - \tau}\right)
$$

*(Ví dụ: với ngưỡng xác suất $\tau = 0.80$, điều kiện kích hoạt rút gọn thành $z \ge 1.3863$).*

---

## 4. Cơ chế ra quyết định & Chống báo giả (Post-Processing)

Để đảm bảo độ tin cậy trong môi trường thực tế, đầu ra xác suất $P(\text{Fall})$ từ mạng LSTM được kết hợp với bộ lọc trễ thời gian (Temporal Smoothing):
* **Ngưỡng kích hoạt (Confidence Threshold):** Chỉ ghi nhận frame dương tính khi $P(\text{Fall}) \ge 0.80$.
* **Bộ đếm xác nhận liên tiếp (Persistence Filter):** Cảnh báo té ngã chỉ được phát đi khi có ít nhất **3 cửa sổ trượt liên tiếp** vượt ngưỡng kích hoạt, giúp loại bỏ hoàn toàn các nhiễu nhất thời do lỗi bắt điểm khớp xương của Model 1.