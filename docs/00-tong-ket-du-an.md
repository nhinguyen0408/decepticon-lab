# Tổng kết dự án — Decepticon research

> Doc chung của dự án. Đọc file này trước để nắm bối cảnh, quyết định đã chốt, trạng thái
> hiện tại và **từ điển thuật ngữ** (mục 6) — để lần sau nhắc tới từ khóa nào là hiểu ngay.
> Cập nhật: 2026-12-29.

---

## 1. Dự án này là gì

Nghiên cứu repo **[BitterSecurity/Decepticon](https://github.com/BitterSecurity/Decepticon)** — một
**AI agent tự động Red Team** (tự lên kế hoạch và thực thi tấn công kiểm thử bảo mật), Apache-2.0.
Mục đích: hiểu cơ chế, đánh giá an toàn khi cài, và dựng một môi trường để **test tấn công web/app
local của chính mình** một cách hợp pháp.

Nguyên tắc xuyên suốt: **chỉ tấn công hệ thống mình sở hữu hoặc có văn bản ủy quyền.**

---

## 2. Quyết định đã chốt (quan trọng nhất)

**Dùng sandbox Kali THỦ CÔNG tự build — KHÔNG dùng bộ não AI của Decepticon.**

- **Lý do:** lo rò rỉ dữ liệu. Bộ não AI buộc gửi kế hoạch + suy luận + output công cụ (gồm dữ liệu
  moi từ target) lên LLM provider (qua LiteLLM) mỗi lượt. Không tránh được nếu dùng cloud model.
- **Hệ quả:** anh tự lái (tự phân tích, tự gõ lệnh), dùng file playbook làm "bộ não trên giấy",
  chỉ gọi Claude thủ công khi cần — dữ liệu chỉ đi khi anh tự tay paste, đúng đoạn anh chọn.
- **Khi nào cân nhắc lại:** nếu muốn AI tự lái mà vẫn kín dữ liệu → Decepticon stack + sandbox tùy
  biến + **model local Ollama** (không gửi gì lên cloud). Chưa làm, để dành.

Điều kiện an toàn khi test (đã thống nhất): ưu tiên **staging chỉ chứa dữ liệu test**, không phải
bản sao production; không có secret/khóa thật trong config; scope khóa đúng 1 host; không nối sang
hệ thống thật. Khi đó mức rò rỉ ≈ dùng Claude Code bình thường.

---

## 3. Trạng thái hiện tại

| Thứ | Trạng thái |
|---|---|
| CLI `decepticon` v2.2.2 | Đã cài (`C:\Users\ADMIN\.decepticon\bin\`) — **không dùng tới** |
| Ảnh Docker stack AI của Decepticon | **Chưa pull** (không cần cho hướng thủ công) |
| Telemetry | **Đã tắt** (`DECEPTICON_TELEMETRY=off` + `DO_NOT_TRACK=1` trong `~/.decepticon/.env`) |
| Sandbox thủ công | **Đã build + chạy thử OK**, cô lập mạng đúng |
| Image `sandbox-tu-cau-hinh-sandbox` | 741MB — máy tấn công (Kali + tool) |
| Image `bkimminich/juice-shop` | 526MB — target bia tập |
| Lượt tấn công mẫu | Đã chạy: SQLi login bypass → chiếm JWT admin juice-shop |

---

## 4. Các file trong dự án

**Tài liệu lý thuyết (thư mục gốc):**
- `decepticon-co-che-van-hanh.md` — cơ chế vận hành đầy đủ (vòng đời 6 bước, agents, middleware, KG).
- `decepticon-huong-dan-thuc-chien.md` — hướng dẫn test web/app local (dùng `host.docker.internal`...).
- `decepticon-tich-hop-claude.md` — tích hợp & điều khiển qua Claude (MCP, `decepticon mcp serve`).
- `danh-gia-an-toan-decepticon.md` — đánh giá an toàn source code (kết luận: nên cài trong VM riêng).
- `00-tong-ket-du-an.md` — **file này**.

**Môi trường thủ công (`sandbox-tu-cau-hinh/`):**
- `Dockerfile` — image Kali hardened tự build (pin digest, non-root user, tini).
- `docker-compose.yml` — 2 service (sandbox + target), mạng `lab-net` internal, các biện pháp hardening.
- `README.md` — giải thích dựng được tới đâu + cách dùng.
- `playbook-thu-cong.md` — **"bộ não trên giấy"**: kế hoạch + công thức lệnh + sổ ghi + mẫu prompt.
- `workspace/demo.sh`, `workspace/decode.py` — script lượt tấn công mẫu.

---

## 5. Cách dùng nhanh

```powershell
cd "D:\project\Decepticon research\sandbox-tu-cau-hinh"
docker compose up -d                  # bật sandbox + target
docker compose exec sandbox bash      # vào làm việc; target = http://target:3000
# ... làm theo playbook-thu-cong.md ...
docker compose down -v                # xong: xóa cả volume (tránh rò dữ liệu lần sau)
```

Muốn đổi target sang app của anh: sửa service `target` trong `docker-compose.yml`, hoặc đặt
`internal: false` + dùng `host.docker.internal` để test app chạy trên host (xem README).

---

## 6. Từ điển thuật ngữ (anh hỏi nhiều lần)

### Về kiến trúc Decepticon

- **Bộ não AI** — tầng quyết định tự động của Decepticon (gồm orchestrator + OPPLAN + specialist + KG).
  Chạy ở container riêng (`langgraph`), **không nằm trong image sandbox**. Nó điều khiển sandbox qua
  HTTP. Đây là phần gửi dữ liệu lên LLM → lý do ta bỏ qua nó.
- **OPPLAN** — bản kế hoạch tấn công dạng đồ thị (DAG) gồm các mục tiêu có phụ thuộc nhau; được cập
  nhật liên tục. Thủ công: chính là **checklist ở mục 1 của playbook**.
- **Orchestrator** (agent `decepticon`) — bộ điều phối: chọn mục tiêu kế tiếp đã đủ điều kiện, giao
  cho specialist phù hợp. Thủ công: **chính anh**.
- **Specialist** — các agent chuyên môn (recon, exploit, postexploit, ad_operator, cloud_hunter...),
  mỗi agent 1 cửa sổ ngữ cảnh mới, tự quyết chạy lệnh gì. Thủ công: **công thức lệnh ở mục 2 playbook**.
- **KG (Knowledge Graph)** — đồ thị tri thức (Neo4j) lưu host, cred, phát hiện... để nạp ngược vào kế
  hoạch. Thủ công: **bảng findings ở mục 3 playbook**.
- **langgraph** — container chạy bộ não (runtime điều phối agent). `main` đang chuyển sang runtime Rust
  "Quantum Agent".
- **Sandbox** — container Kali "tay chân", **chỉ thực thi** lệnh shell mà bộ não ra; chạy daemon FastAPI
  cổng 9999 để bộ não gọi vào. Ta tự build image này nhưng KHÔNG cắm bộ não.
- **RoE (Rules of Engagement)** — luật phạm vi: host/cổng được phép. Decepticon ép bằng máy (OpenShell,
  `roe.json`, fail-closed). Thủ công: **mục 0 playbook**.
- **Middleware / safety slots** — các lớp an toàn (prompt-injection-shield, hitl-approval, sandbox-
  notification...) chèn vào luồng agent.
- **LiteLLM** — lớp trung gian định tuyến tới LLM provider (Anthropic/OpenAI/Ollama...). Đây là nơi dữ
  liệu rời máy nếu dùng cloud model.
- **Telemetry** — Decepticon gửi thống kê sử dụng về nhà. Mặc định mức `basic`; ta đã **tắt hẳn**.
- **MCP (`decepticon mcp serve`)** — cách để Claude điều khiển Decepticon qua các tool `decepticon_*`.

### Về môi trường thủ công

- **Image 1 = `sandbox-tu-cau-hinh-sandbox`** — máy tấn công (Kali + tool). Vai "tay chân".
- **Image 2 = `bkimminich/juice-shop`** — target, app web cố tình đầy lỗ để luyện. Vai "nạn nhân".
- **OWASP Juice Shop** — app bia tập pentest nổi tiếng (Node.js/Angular).
- **`lab-net` internal** — mạng Docker nội bộ **không ra Internet**; sandbox chỉ thấy `target`.
- **`host.docker.internal`** — tên DNS để container gọi về app chạy trên máy host (dùng khi test app
  thật của anh thay vì juice-shop).
- **Hardening** — các biện pháp siết container: `cap_drop ALL`, `no-new-privileges`, giới hạn RAM/PID,
  pin image theo digest, non-root user.
- **Playbook ("bộ não trên giấy")** — file `playbook-thu-cong.md`, thay vai bộ não AI bằng quy trình
  thủ công có kỷ luật.

### Về kỹ thuật tấn công (đã dùng trong lượt mẫu)

- **Recon / Fingerprint** — dò công nghệ, cổng, dịch vụ (`nmap`, `whatweb`).
- **Enumeration** — liệt kê thư mục/endpoint ẩn (`gobuster`).
- **SQLi (SQL Injection)** — chèn SQL vào input để đổi truy vấn. **Login bypass**: `email = ' OR 1=1--`
  → đăng nhập admin không cần mật khẩu (lỗ ta khai thác thành công).
- **JWT** — token xác thực. Giải mã phần giữa (base64url) để xem role/email. Ta lấy được token admin.
- **IDOR** — đổi id tài nguyên để truy cập dữ liệu người khác.
- **XSS** — chèn script chạy trên trình duyệt nạn nhân.
- **sqlmap / nikto / gobuster / whatweb** — công cụ: tự động SQLi / quét lỗ web / dò thư mục / fingerprint.

---

## 7. Việc còn để ngỏ (khi nào cần thì làm)

- Bổ sung công thức nâng cao vào playbook (UNION SQLi, JWT forgery, thêm target khác).
- Nếu sau này muốn AI tự lái mà kín dữ liệu: dựng Decepticon stack + sandbox tùy biến + Ollama local.
- Gỡ hẳn CLI Decepticon nếu không dùng: `decepticon remove` hoặc xóa `~/.decepticon`.
