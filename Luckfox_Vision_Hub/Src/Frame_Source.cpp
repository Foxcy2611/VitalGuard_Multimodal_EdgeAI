#include "Frame_Source.h"
#include <algorithm>
#include <cctype>
#include <cstdio>
#include <dirent.h>
#include <opencv2/highgui.hpp>
#include <opencv2/imgproc.hpp>

using namespace std;

namespace {

bool HasImageExtension(const string& filename) {
    const size_t dot = filename.find_last_of('.');
    if (dot == string::npos) {
        return false;
    }
    string ext = filename.substr(dot);
    for (char& c : ext) {
        c = static_cast<char>(tolower(static_cast<unsigned char>(c)));
    }
    return (ext == ".jpg" || ext == ".jpeg" || ext == ".png" || ext == ".bmp");
}

bool CollectImageFiles(const string& dir_path, vector<string>& out_files) {
    DIR* dir = opendir(dir_path.c_str());
    if (!dir) {
        return false;
    }

    const string prefix = (!dir_path.empty() && dir_path.back() == '/')
                              ? dir_path
                              : (dir_path + "/");

    struct dirent* entry = nullptr;
    while ((entry = readdir(dir)) != nullptr) {
        const string name(entry->d_name);
        if (name == "." || name == "..") {
            continue;
        }
        if (HasImageExtension(name)) {
            out_files.push_back(prefix + name);
        }
    }
    closedir(dir);

    sort(out_files.begin(), out_files.end());
    return !out_files.empty();
}

} // namespace

bool FrameSource_Init(FrameSource* src, SourceMode mode, const string& uri, bool loop) {
    if (!src) {
        return false;
    }

    FrameSource_Deinit(src);
    src->mode       = mode;
    src->uri        = uri;
    src->loop       = loop;
    src->frame_idx  = 0;
    src->seq_cursor = 0;

    switch (mode) {
        case SourceMode::DUMMY: {
            src->canvas = cv::Mat(480, 640, CV_8UC3, cv::Scalar(30, 30, 30));
            printf("[FrameSource] Khoi tao nguon DUMMY (640x480 BGR)\n");
            return true;
        }

        case SourceMode::IMAGE: {
            src->static_img = cv::imread(uri, cv::IMREAD_COLOR);
            if (src->static_img.empty()) {
                fprintf(stderr, "[FrameSource] Loi: Khong doc duoc file anh: %s\n", uri.c_str());
                return false;
            }
            printf("[FrameSource] Da nap anh tinh: %s (%dx%d)\n",
                   uri.c_str(), src->static_img.cols, src->static_img.rows);
            return true;
        }

        case SourceMode::SEQUENCE: {
            if (!CollectImageFiles(uri, src->seq_files)) {
                fprintf(stderr, "[FrameSource] Loi: Khong tim thay anh trong thu muc: %s\n", uri.c_str());
                return false;
            }
            printf("[FrameSource] Da nap chuoi %zu frame tu: %s (loop=%s)\n",
                   src->seq_files.size(), uri.c_str(), loop ? "true" : "false");
            return true;
        }

        case SourceMode::CAMERA: {
            const char* dev_name = uri.empty() ? "sc3336" : uri.c_str();
            fprintf(stderr,
                    "[FrameSource] Che do CAMERA (%s) can lien ket RKMPI (RK_MPI_VI).\n"
                    "              Hay dung --dummy / --image / --seq de test AI truoc.\n",
                    dev_name);
            return false;
        }
    }

    return false;
}

bool FrameSource_Read(FrameSource* src, cv::Mat& out_bgr) {
    if (!src) {
        return false;
    }

    switch (src->mode) {
        case SourceMode::DUMMY: {
            if (src->canvas.empty()) {
                return false;
            }
            src->canvas.setTo(cv::Scalar(30, 30, 30));
            const int x = 220 + static_cast<int>((src->frame_idx * 4) % 160);
            cv::rectangle(src->canvas, cv::Point(x, 100), cv::Point(x + 120, 400), cv::Scalar(80, 180, 80), -1);
            out_bgr = src->canvas;
            ++src->frame_idx;
            return true;
        }

        case SourceMode::IMAGE: {
            if (src->static_img.empty()) {
                return false;
            }
            out_bgr = src->static_img.clone();
            ++src->frame_idx;
            return true;
        }

        case SourceMode::SEQUENCE: {
            if (src->seq_files.empty()) {
                return false;
            }
            if (src->seq_cursor >= src->seq_files.size()) {
                if (!src->loop) {
                    return false;
                }
                src->seq_cursor = 0;
            }
            out_bgr = cv::imread(src->seq_files[src->seq_cursor], cv::IMREAD_COLOR);
            if (out_bgr.empty()) {
                fprintf(stderr, "[FrameSource] Loi doc frame: %s\n",
                        src->seq_files[src->seq_cursor].c_str());
                return false;
            }
            ++src->seq_cursor;
            ++src->frame_idx;
            return true;
        }

        case SourceMode::CAMERA:
            return false;
    }

    return false;
}


void FrameSource_Deinit(FrameSource* src) {
    if (!src) {
        return;
    }
    src->canvas.release();
    src->static_img.release();
    src->seq_files.clear();
    src->seq_cursor = 0;
}