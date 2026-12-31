# decepticon-lab

Gói lab pentest **portable, cài 1 lần, chạy trên nhiều máy**. Đóng gói chung:

- **Sandbox Kali thủ công** (hardened, mạng cô lập không ra Internet) — "máy tấn công".
  Bộ tool web: recon cơ bản (`nmap, whatweb, dnsutils`), recon nâng cao
  (`subfinder, httpx-toolkit, katana`), khai thác (`sqlmap, nikto, dirb, gobuster`),
  quét template CVE (`nuclei`, template nạp sẵn lúc build), XSS động (`dalfox` + headless
  `chromium`), JWT (`jwt_tool`).
- **Target bia tập** (mặc định OWASP Juice Shop) — "máy mục tiêu".
- **Dashboard** theo dõi tiến trình + findings (local, không gọi mạng ra ngoài).
- **Playbook thủ công** — "bộ não trên giấy" thay cho AI brain.
- **CLI Decepticon** (tuỳ chọn) — cài sẵn, **telemetry TẮT**, **KHÔNG** bật AI stack.

> ⚠️ **Chỉ dùng trên hệ thống bạn sở hữu hoặc có văn bản uỷ quyền kiểm thử.**

---

## Yêu cầu mỗi máy

- **Docker Desktop** (Windows cần WSL2) + `docker compose` v2, đang chạy.
- ~5 GB đĩa cho image (sandbox nay gồm chromium + template nuclei). Có Internet cho lần
  cài đầu (build sandbox kéo tool + template, kéo target, cài CLI).
- Trình duyệt bất kỳ để mở dashboard.

## Cài 1 lần

**Windows (PowerShell):**
```powershell
powershell -ExecutionPolicy Bypass -File .\setup.ps1
```

**Linux / macOS:**
```bash
chmod +x setup.sh && ./setup.sh
```

Script sẽ: kiểm tra Docker → tạo `.env` → (tuỳ chọn) cài CLI Decepticon với telemetry tắt →
build sandbox → kéo target → chạy lab → kiểm tra (tool, gọi được target, egress bị chặn) → mở dashboard.

**Cờ hữu ích:** `-SkipCli`/`--skip-cli` (không cài CLI), `-SkipBuild`/`--skip-build`,
`-Target <image>`/`--target <image>` (đổi target), `-NoVerify`/`--no-verify`.

---

## Dùng hằng ngày

**Mở dashboard:** nhấp đúp `workspace/dashboard/index.html`. Tự refresh 3s, không cần server.

**Vào sandbox tấn công:**
```powershell
docker compose exec sandbox bash
```
Trong Kali, target của lab cô lập là `target:3000`. Cập nhật dashboard:
```bash
cd /workspace/dashboard
python3 lab.py target "Juice Shop"
python3 lab.py phase A1 done
python3 lab.py finding --phase A4 --type "SQLi" --endpoint "/rest/user/login" --sev critical --note "..."
```
(Chi tiết lệnh: `workspace/dashboard/README.md`. Quy trình đánh: `playbook/playbook-thu-cong.md`.)

**Đánh target chạy trên HOST (vd web cổng 4002, ngoài docker):**
```powershell
docker compose -f docker-compose.yml -f compose.host-target.yml up -d
```
→ trong Kali target là `host.docker.internal:4002`.
⚠️ Chế độ này mở egress cho sandbox (có Internet trở lại) — chỉ bật khi cần.

**Đổi target bia tập:** sửa `TARGET_IMAGE` trong `.env` rồi `docker compose up -d`.

**Dọn sạch khi xong:**
```powershell
docker compose down -v
```

---

## Về CLI Decepticon trong gói này

- Cài sẵn chỉ để **có công cụ khi cần**; file `~/.decepticon/.env` đặt `DECEPTICON_TELEMETRY=off` + `DO_NOT_TRACK=1`.
- Script **KHÔNG** chạy `decepticon onboard`, **KHÔNG** nhập API key, **KHÔNG** kéo/bật AI stack (langgraph/litellm/neo4j/web...).
- Vì sao: bật AI stack = mỗi lượt gửi kế hoạch/suy luận/output lên LLM provider qua LiteLLM → **rò rỉ dữ liệu lên cloud**. Đó là lý do lab này đi hướng **thủ công**. Chi tiết: `docs/00-tong-ket-du-an.md`, `docs/danh-gia-an-toan-decepticon.md`.
- Không muốn có CLI: cài bằng `-SkipCli` / `--skip-cli`.

## Mang sang máy khác

Copy nguyên thư mục `decepticon-lab/` (hoặc `git clone`) rồi chạy `setup` như trên. Không cần
chép `.env` (script tự tạo), không cần chép image (tự build/kéo). Base image Kali pin theo digest
nên dựng lại y hệt trên mọi máy.

---

## Cấu trúc

```
decepticon-lab/
├── setup.ps1 / setup.sh          # cài 1 lần (Windows / Linux-macOS)
├── docker-compose.yml            # sandbox + target (mạng cô lập)
├── compose.host-target.yml       # override: đánh target trên host
├── .env.example                  # mẫu cấu hình
├── sandbox/Dockerfile            # image Kali hardened
├── workspace/                    # mount vào /workspace trong Kali
│   ├── demo.sh, decode.py        # script mẫu
│   └── dashboard/                # index.html + lab.py + state.* + README
├── playbook/playbook-thu-cong.md # quy trình đánh thủ công
└── docs/                         # tổng kết + tài liệu + từ điển thuật ngữ
```
