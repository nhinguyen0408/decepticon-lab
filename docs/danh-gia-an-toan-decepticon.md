# Đánh giá an toàn Decepticon v2.2.2

- **Repo:** https://github.com/BitterSecurity/Decepticon
- **Ngày đánh giá:** 29/12/2026
- **Phiên bản:** v2.2.2 (phát hành 28/10/2026), là bản installer sẽ cài tại thời điểm đánh giá
- **Cách làm:** đọc và quét mã nguồn, chưa cài hay chạy thử

## Kết luận

**Không nên cài thẳng lên máy này. Nếu muốn thử, cài trong máy ảo riêng.**

Không thấy dấu hiệu mã độc nhắm vào người cài. Tuy nhiên đây là công cụ tấn công thật, và vài thiết lập mặc định gây rủi ro cho máy cài.

## Có job tự chạy hay crawl dữ liệu không?

| Câu hỏi | Kết quả |
|---|---|
| Cron, Scheduled Task | Không thấy |
| Lịch crawl định kỳ | Không thấy. Agent có công cụ tìm kiếm, đọc web và OSINT, dùng khi làm nhiệm vụ. |
| Chạy ngầm | Có. Đóng CLI thì container vẫn chạy đến khi gõ `decepticon stop`. |
| Tự bật lại | Có thể. Nếu chưa `stop`, container tự lên lại khi Docker chạy. |
| Tự cập nhật | Có kiểm tra bản mới, nhưng hỏi trước khi cài |
| Gửi dữ liệu về nhà phát triển | **Có, trình cài chọn sẵn "Yes"** |

Script cài chỉ tải file, thêm PATH và kéo Docker image, chưa bật agent.

## Rủi ro và cách xử lý

| # | Rủi ro | Mức | Xảy ra khi nào | Cách xử lý | Còn lại sau xử lý |
|---|---|---|---|---|---|
| 1 | Telemetry gửi nội dung làm việc | Cao | Để nguyên "Yes" rồi giao việc cho agent | Chọn "No" và đặt `DO_NOT_TRACK=1` trước lần chạy đầu | Gần như hết, theo code |
| 2 | Token Claude bị đưa vào container | Cao | File được gắn ngay khi chạy `decepticon start`; bị lộ nếu container bị chiếm hoặc image có mã độc | Chạy trong máy ảo chưa từng đăng nhập Claude | Hết với token này; API key nhập vào máy ảo vẫn có thể lộ |
| 3 | Agent tự chạy lệnh tấn công nhầm chỗ | Cao | Khai sai hoặc quá rộng mục tiêu, agent hiểu sai, hoặc trang web độc chèn lệnh | Khai đúng IP lab, chặn mạng công ty, bật duyệt lệnh | **Vẫn còn**; chặn mạng là lớp bảo vệ chính |
| 4 | CLI có quyền điều khiển Docker | Trung bình | CLI đang mở và container CLI bị chiếm hoặc image có mã độc | Dùng Docker riêng trong máy ảo | Thiệt hại chủ yếu nằm trong máy ảo |
| 5 | File cài không có chữ ký | Trung bình | Tài khoản hoặc quy trình phát hành của dự án bị chiếm | Cài trong máy ảo, hoặc chờ bản có chữ ký (installer bắt buộc từ 2.3.0) | Chữ ký xác nhận nguồn gốc, không bảo đảm code sạch |
| 6 | Chạy ngầm sau khi đóng | Thấp–trung bình | Đóng CLI mà quên dừng | `decepticon stop`, rồi tắt máy ảo | Hết |

## Bằng chứng trong mã nguồn

### 1. Telemetry
- Trình cài mặc định đồng ý, ở mức `research`: `clients/launcher/cmd/onboard.go:280, 916`. `TELEMETRY.md` lại ghi mặc định tắt.
- Hộp thoại nói không gửi prompt gốc. Code gửi nội dung người dùng nhập **sau khi che định danh**, kèm suy luận của agent, tham số lệnh và kết quả: `packages/decepticon/decepticon/middleware/event_logging.py:531-613`.
- IP, tên miền và mật khẩu được che theo mẫu. Bước nào còn sót định danh nhận ra được thì bị bỏ. Tên công ty hoặc dự án viết trong câu vẫn có thể lọt.
- `DO_NOT_TRACK=1` buộc tắt: `packages/decepticon/decepticon/telemetry/config.py`.

### 2. Token Claude
- Máy này có file `~/.claude/.credentials.json`.
- `decepticon start` thường tự gắn file này mà không hỏi: `clients/launcher/cmd/start.go:294-296`.
- File vào container `litellm` có quyền ghi (`docker-compose.yml:31`) và `langgraph` chỉ đọc (dòng 390).
- Không thấy code gửi token cho nhà phát triển.
- Nếu chọn dùng tài khoản Claude, việc làm mới token có thể khiến phiên Claude trên máy bị đăng xuất. Đây là suy luận, chưa thử.

### 3. Agent tự chạy lệnh
- Bước chờ người duyệt mặc định tắt: `packages/decepticon/decepticon/agents/middleware_slots.py:494`.
- Khi bật, lệnh `bash` vẫn tự được duyệt sau 120 giây: `packages/decepticon/decepticon/middleware/hitl.py:524-526`.
- Thiếu file phạm vi (`plan/roe.json`) thì các công cụ thuộc diện kiểm soát bị từ chối. Nếu file có sẵn nhưng danh sách `in_scope` trống, phần lớn mục tiêu được phép.
- Theo tài liệu dự án, lớp chặn mạng có thể cài đặt lỗi mà agent vẫn chạy tiếp: `docs/security/security-controls.md:27`.

### 4. Quyền Docker
- Container CLI được gắn `docker.sock`: `docker-compose.yml:531`.
- Sandbox, nơi chạy lệnh tấn công, không được gắn `docker.sock`.

### 5. File cài
- v2.2.2 không có chữ ký Sigstore. GitHub không có chứng thực nguồn gốc cho file `.exe` Windows amd64.
- Installer chỉ kiểm tra SHA-256, không chống được trường hợp tài khoản phát hành bị chiếm.

### 6. Chạy ngầm
- `start.go` chủ ý để dịch vụ chạy tiếp sau khi thoát CLI.
- Các container chính dùng `restart: unless-stopped`.
- Launcher còn thử bật một tiến trình nền trên máy. Chưa chắc phần này chạy được trên Windows.

## Ghi nhận khác

- **Lỗ hổng đã công bố:** CVE-2026-61732 (nghiêm trọng). Trang web độc có thể điều khiển agent chạy lệnh trong sandbox. Ảnh hưởng đến bản 1.1.16 trở về trước, đã vá ở 1.1.17.
- **Windows Defender chặn 2 file khi tải mã nguồn:**
  - `skills/shared/defense-evasion/SKILL.md`
  - `skills/standard/exploit/web/file-upload/SKILL.md`
  - Tên cảnh báo: `VirTool:PowerShell/Vigorf.A` và `Backdoor:PHP/Perhetshell.A!dha`.
  - Nhiều khả năng do mã mẫu tấn công trong tài liệu, nhưng chưa đọc được nội dung để xác nhận. Không nên tắt Defender để cài.

## Nếu muốn thử: checklist

- [ ] Tạo máy ảo riêng, không đăng nhập Claude, không chia sẻ thư mục với máy chính
- [ ] Chặn máy ảo truy cập mạng nội bộ và mạng công ty bằng tường lửa (NAT thường không đủ)
- [ ] Kiểm tra dung lượng trống (lúc đánh giá: ổ C còn 24 GB, ổ D còn 14 GB, khá chật)
- [ ] Dùng API key riêng, có giới hạn chi tiêu
- [ ] Chọn "No, keep it off" ở bước telemetry
- [ ] Thêm vào `.env` trước lần chạy đầu:

  ```
  DO_NOT_TRACK=1
  DECEPTICON_HITL__ENABLED=1
  ```

- [ ] Khai rõ mục tiêu được phép, chỉ dùng lab của mình
- [ ] Dùng xong chạy `decepticon stop`, rồi tắt máy ảo

**Lưu ý:** nếu dùng model đám mây, mục tiêu và kết quả quét vẫn được gửi cho nhà cung cấp AI. Muốn tránh thì dùng model chạy nội bộ.

## Nên chọn thế nào

| Nhu cầu | Khuyến nghị |
|---|---|
| Chỉ tìm hiểu | Không cần cài, đọc mã nguồn và tài liệu |
| Thử trên lab | Được, nếu làm đủ checklist trên |
| Quét hệ thống công ty hoặc khách hàng | Chưa nên. Cần văn bản cho phép và thử ổn trên lab trước. |
| Cài thẳng lên máy này | Không nên |

## Giới hạn của đánh giá

- Chưa kiểm tra được file `.exe` và Docker image có khớp mã nguồn không.
- Chủ yếu quét theo mẫu và đọc kỹ các chỗ trọng yếu, không đọc từng dòng.
- Chưa xem 21 file giao diện web không tải được và 2 file bị Defender chặn.
- Kết quả chỉ áp dụng cho v2.2.2. Bản mới hơn cần kiểm tra lại, vì mã trên nhánh chính đã thay đổi cả telemetry lẫn cách gắn token.
