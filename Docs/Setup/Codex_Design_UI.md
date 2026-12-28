# Quy trình cài đặt AI Skills & cấu hình Codex cho VitalGuard

Tài liệu này hướng dẫn cách cài đặt 2 bộ skill UI/UX gốc (`ui-ux-pro-max` và `frontend-design`) cùng file quy tắc `AGENTS.md` để Codex trong VS Code thiết kế giao diện **VitalGuard Web Dashboard** chuẩn phong cách *Medical Telemetry*, chạy **Offline 100%** (Zero-Router).

---

## 1. Cài môi trường Node JS và NPM

Trong terminal, cài Node Js và NPM phục vụ giao diện

```bash
sudo apt remove -y nodejs npm
curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
sudo apt install -y nodejs
node -v && npx -v
```

## 2. Cài đặt 2 bộ Skill vào dự án

Mở Terminal ngay tại thư mục gốc của repo `VitalGuard_Multimodal_EdgeAI/` và chạy lần lượt 2 lệnh:

```bash
npx skills add https://github.com/nextlevelbuilder/ui-ux-pro-max-skill --skill ui-ux-pro-max

npx skills add https://github.com/anthropics/skills --skill frontend-design
```

> **Lưu ý:**
> - Nếu muốn dùng chung cho mọi repo khác trên máy, thêm cờ `-g` vào cuối lệnh.
> - Cài xong sẽ xuất hiện thư mục `.agents/skills/` (hoặc `.codex/skills/`) chứa các file `SKILL.md`.

---

## 3. Đặt file `AGENTS.md` đúng vị trí

Codex **tự động đọc file `AGENTS.md` nằm ở thư mục gốc** (`VitalGuard_Multimodal_EdgeAI/AGENTS.md`) trước mỗi lần sinh hoặc sửa code.

- **Không nên** chỉ để `AGENTS.md` sâu trong `Docs/Setup/` vì Codex sẽ không tự nạp làm quy tắc mặc định.
- **Cách chuẩn:** Giữ file hướng dẫn cài đặt này ở `Docs/Setup/Codex_Skills_Setup.md`, và đặt file `AGENTS.md` trực tiếp ở root dự án.

---

## 4. Kích hoạt & Kiểm tra trong VS Code

1. Reload lại cửa sổ VS Code (`Ctrl + Shift + P` → `Developer: Reload Window`) hoặc mở một phiên chat Codex mới.
2. Trong khung chat Codex, gõ `/skills` để xác nhận đã thấy cả `ui-ux-pro-max` và `frontend-design`.
3. Kiểm tra Codex đã nhận diện `AGENTS.md` bằng cách hỏi nhanh: *"Tóm tắt các quy tắc offline và công nghệ frontend trong AGENTS.md."*