# Thư viện dùng chung cho cả 2 node S3
- CMakeLists.txt
- kws_model_data.cc / .h      # Mảng C mô hình KWS 7 lớp INT8 xuất từ TFLite
- mfcc_dsp.cpp / .h           # Trích xuất MFCC/Mel khớp số học với Python
- fa_filter.cpp / .h          # Bộ lọc báo động giả 3 lớp (P>=0.90, Vote 2/3, 3s)