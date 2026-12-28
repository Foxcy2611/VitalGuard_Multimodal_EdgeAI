# VitalGuard · Giao diện trạm giám sát ngoại tuyến

Frontend HTML5, CSS3, JavaScript ES Modules và Canvas cho máy trạm điều dưỡng. Có thể phục vụ trực tiếp từ CivetWeb hoặc máy chủ HTTP cục bộ; không cần CDN, bộ đóng gói hay Internet. Dữ liệu hiện tại do `js/simulator.js` tạo ra và luôn mang nhãn **DỮ LIỆU GIẢ LẬP**. Không có video camera; hình tư thế chỉ gồm 17 tọa độ COCO-17.

## Chạy bản demo

Từ thư mục gốc dự án:

```bash
python3 -m http.server 8765 --directory Web_Dashboard/Frontend
```

Mở `http://127.0.0.1:8765/`. ES Modules cần HTTP cục bộ, không mở bằng `file://`. Tệp vào là `index.html`; module chính nằm ở `js/app.js`, đúng với đường dẫn trong HTML.

## Vai trò và nguồn dữ liệu

- Mặc định vào ngay màn **Người nhà**. Màn này chỉ có BPM, nhãn FSM S0–S4 và lời giải thích đơn giản; cập nhật mỗi giây. Không có ECG, khung xương, xu hướng dài hạn, Poincaré, replay hay điều khiển.
- Nút **Đăng nhập Admin** mở hộp đăng nhập. Admin có bảy phân hệ, ECG 250 Hz, COCO-17, biểu đồ BPM, Poincaré, FSM, ghi chú, ACK, PRIVACY, kịch bản cảm biến và MIT-BIH Demo Injection. Nút **Đăng xuất** quay về Người nhà.
- Admin có thể lưu phiên trong `sessionStorage` hoặc `localStorage`. Đăng xuất chỉ xóa khóa xác thực; hồ sơ, ghi chú, sự kiện, ngưỡng và theme vẫn còn. Vai trò phía trình duyệt chỉ phục vụ demo, máy chủ phải tự xác thực `/ws/admin` khi có dữ liệu thật.
- Giao diện thử mở `/ws/viewer` hoặc `/ws/admin` trên cùng máy chủ và hiển thị trạng thái kênh. Bản này chưa diễn giải gói WebSocket, chưa gửi ACK/PRIVACY thật. Kênh mở không đổi nhãn dữ liệu giả lập.

## Mô phỏng lâm sàng

FSM minh họa S0_NORMAL → S1_PRE_ALARM → S2_WARNING → S3_GRACE → S4_EMERGENCY. Grace mặc định: Camera/ECG 10 giây, KWS 3 giây; hai luồng đồng thuận trong 5 giây đi thẳng tới S4. Cấu hình ngưỡng và Grace chỉ đổi bộ mô phỏng cục bộ. SQI Gate ngăn cảnh báo nhịp khi ECG nhiễu hoặc mất tiếp xúc điện cực. PRIVACY tạm dừng nguồn khung xương trong demo; KWS và ECG tiếp tục chạy.

Mẫu AFib/PVC/VT-VF/Asystole trong **MIT-BIH Demo Injection** là dạng sóng tự tổng hợp để thử giao diện, không phải bản ghi hoặc mô hình MIT-BIH thật. Replay chỉ dùng tọa độ từng sự cố đã lưu; sự cố bắt đầu khi PRIVACY bật không có frame camera. Hồ sơ đã kết thúc được lưu vào `archivedPatients`; biểu đồ BPM cũ của bệnh nhân mẫu được làm mới khi mẫu thời gian đã lỗi thời.

## Tệp

- `index.html`, `styles.css`: bố cục, token sáng/tối và giao diện hai vai trò.
- `js/app.js`: điều hướng, cập nhật UI, kênh WebSocket, modal và xuất dữ liệu.
- `js/auth.js`: xác thực demo phía trình duyệt.
- `js/simulator.js`: mô phỏng tín hiệu và FSM.
- `js/canvas.js`: ECG, COCO-17, xu hướng BPM và Poincaré.
- `js/store.js`: hồ sơ, sự kiện, replay, cấu hình và lịch sử trong `localStorage`.
- `manifest.json`, `icon.svg`: metadata PWA và biểu tượng cục bộ. Không đăng ký service worker; nội dung chỉ khả dụng ngoại tuyến khi máy chủ nội bộ vẫn phục vụ tệp.

CSV có UTF-8 BOM và chặn chuỗi công thức bắt đầu bằng `=`, `+`, `-`, `@`. Bản demo không dùng để chẩn đoán.
