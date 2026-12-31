# Lab Dashboard — theo dõi pentest thủ công

Giao diện **chạy hoàn toàn local, không gọi mạng ra ngoài** (không CDN, không telemetry).
Dùng để vừa gõ lệnh tay trong Kali vừa thấy tiến trình OPPLAN + findings cập nhật.

## Cách mở

Nhấp đúp **`index.html`** bằng trình duyệt trên máy (Chrome/Edge/Firefox).
Trang tự nạp `state.js` mỗi 3 giây — gõ `lab.py` xong là màn hình tự đổi, không cần F5.

> Không cần web server. Trang đọc dữ liệu qua thẻ `<script src="state.js">` nên chạy
> được cả khi mở bằng `file://`.

## Cập nhật dữ liệu — chạy `lab.py` trong Kali

Thư mục này được mount vào container tại `/workspace/dashboard`. Vào sandbox:

```
docker compose exec sandbox bash
cd /workspace/dashboard
```

Các lệnh:

| Lệnh | Tác dụng |
|---|---|
| `python3 lab.py target "golf-cms (cổng 4002)"` | đặt tên target |
| `python3 lab.py scope  "Chỉ host này"` | ghi phạm vi (RoE) |
| `python3 lab.py phase A2 in_progress` | đổi trạng thái giai đoạn (pending/in_progress/done) |
| `python3 lab.py phase A1 done` | đánh dấu xong |
| `python3 lab.py finding --phase A4 --type "SQLi" --endpoint "/login" --sev critical --note "..."` | thêm 1 finding |
| `python3 lab.py act "nmap -sV target"` | ghi 1 dòng hoạt động |
| `python3 lab.py show` | in state hiện tại |
| `python3 lab.py reset` | xóa findings/activity, phase về pending (bắt đầu target mới) |

Mức độ (`--sev`): `critical`, `high`, `medium`, `low`, `info`.

Giai đoạn OPPLAN mặc định: A1 Recon · A2 Enum · A3 Map API · A4 SQLi · A5 Auth/JWT ·
A6 IDOR · A7 XSS · A8 Dọn dẹp/báo cáo. (Sửa trong `lab.py` → `DEFAULT_PLAN` nếu muốn.)

## File

- `index.html` — trang dashboard (mở cái này)
- `state.json` — dữ liệu nguồn (có thể sửa tay)
- `state.js` — bản `lab.py` sinh ra cho trang đọc (đừng sửa tay)
- `lab.py` — công cụ cập nhật
