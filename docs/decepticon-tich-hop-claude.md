# Decepticon — Tích hợp & điều khiển bằng Claude

> Kèm theo [cơ chế vận hành](decepticon-co-che-van-hanh.md) và
> [hướng dẫn thực chiến](decepticon-huong-dan-thuc-chien.md).
> Tài liệu này: cách dùng Decepticon, cách tích hợp vào Claude Code, và điều khiển nó bằng Claude.

---

## 0. Ba cách dùng Decepticon

| Cách | Mô tả | Khi nào |
|---|---|---|
| **A. CLI trực tiếp** | `decepticon` mở giao diện terminal tương tác | Dùng thủ công, kiểm soát từng bước |
| **B. MCP trong Claude Code/Codex** | Claude gọi các tool `decepticon_*` để khởi chạy/quan sát engagement | Điều khiển bằng hội thoại, chạy nền |
| **C. Agent Skill** | Dạy Claude cách "bọc" CLI (chẩn đoán, chạy, đọc kết quả) | Để Claude tự biết quy trình chuẩn |

B và C thường dùng **chung**: Skill dạy quy trình, MCP cho tool điều khiển nền.

Dù dùng cách nào, **phần việc red-team thật vẫn chạy trong Docker stack** (agent server port 2024
+ sandbox Kali). MCP chỉ là lớp điều khiển mỏng (control plane):

```
Claude Code ──MCP stdio──▶ decepticon mcp serve ──container exec──▶ Decepticon server (port 2024)
```

---

## A. Dùng trực tiếp bằng CLI (nền tảng của mọi cách)

```powershell
decepticon            # mở UI terminal tương tác (tự start service)
decepticon --resume   # chọn phiên đã lưu
decepticon --continue # tiếp phiên gần nhất
decepticon status --json
decepticon doctor --json
decepticon stop       # dừng service, giữ data
```

Bên trong UI: `/help` `/status` `/model` `/mode red|plan|blue` `/sessions` `/resume` `/blue` `/export` `/quit`.
> Lưu ý: các lệnh `/...` là **input trong terminal**, KHÔNG phải lệnh shell.
> Không có `decepticon scan` hay `decepticon start --target` — đừng bịa.

---

## B. Tích hợp MCP vào Claude Code (điều khiển bằng hội thoại)

### B1. Điều kiện tiên quyết
1. Đã cài `decepticon` và `decepticon onboard` xong (có model + credential).
2. **Stack đang chạy**: `decepticon start` (MCP bridge nói chuyện với server port 2024, không tự dựng agent).
3. `decepticon` phải nằm trong `PATH` của Claude Code (nếu không, dùng đường dẫn tuyệt đối sau `--`).

### B2. Đăng ký MCP server

```bash
# Claude Code — scope user: dùng được ở mọi project
claude mcp add --scope user decepticon -- decepticon mcp serve

# Codex (nếu dùng)
codex mcp add decepticon -- decepticon mcp serve
```

Kiểm tra & khởi động lại:

```bash
claude mcp get decepticon        # xác nhận đã đăng ký
# → sau đó RESTART Claude Code để nạp tool
```

> `decepticon mcp serve` là server **stdio** cho coding agent — đừng chạy nó trong terminal
> thường để chờ prompt. stdout dành riêng cho JSON-RPC; lỗi runtime ra stderr.
> Stack chưa chạy → MCP báo lỗi khởi động → chạy `decepticon start`.

### B3. Cài Agent Skill (khuyến nghị, dạy Claude quy trình chuẩn)

```bash
decepticon skill install
# hoặc chọn client: --client claude | --client codex | --client opencode
```

Rồi **restart** Claude Code. Skill dùng chẩn đoán CLI + replay transcript + phiên tương tác trước,
MCP là tùy chọn cho điều khiển nền.

### B4. Bộ tool `decepticon_*` mà Claude gọi được

| Tool | Công dụng |
|---|---|
| `decepticon_list_graphs` | Liệt kê graph (decepticon, recon, soundwave…) |
| `decepticon_list_engagements` | Duyệt / resume engagement gần đây |
| `decepticon_start_engagement` | Khởi chạy engagement nền (targets + scope/RoE) |
| `decepticon_send_message` | Gửi lượt follow-up / đổi `/model` sau run đang chạy |
| `decepticon_transcript` | Đọc tường thuật orchestrator (tăng dần, watch) |
| `decepticon_watch` | Theo dõi stream sub-agent vài giây |
| `decepticon_engagement_state` | Soi OPPLAN / objectives / scope / phase |
| `decepticon_engagement_status` | Trạng thái run gần nhất + có finding chưa |
| `decepticon_engagement_findings` | Tóm tắt finding (`findings/*.md` hoặc SARIF) |
| `decepticon_cancel_engagement` | Dừng run đang chạy |
| `decepticon_blue_*` | Đọc sensor/monitor/incident của Blue Cell |
| `decepticon_plugin_bundles` / `_enable` / `_disable` | Xem/bật/tắt plugin bundle cho phiên server |

> Tool điều khiển run dùng `thread_id` (từ `decepticon_start_engagement` hoặc `_list_engagements`);
> tool finding dùng `engagement_name`. Service/sensor vẫn bật/tắt bằng CLI.

### B5. GOTCHA quan trọng với stack Docker đã cài

Launcher bind **đúng một engagement** vào `/workspace`. Vì vậy:
- `decepticon_start_engagement` với **tên engagement khác** → bị từ chối, không ghi gì.
- Dùng đúng **tên engagement đang bind** → RoE được ghi vào workspace đó và run được dispatch.
- Có thể quan sát thread của CLI qua `decepticon_list_engagements` + `decepticon_transcript`.

→ Quy trình gọn: tạo/chọn engagement bằng **CLI tương tác** trước (để chọn workspace),
rồi để Claude quan sát + gửi follow-up qua MCP.

---

## C. Điều khiển bằng Claude — ví dụ hội thoại

Sau khi đăng ký MCP + restart, chỉ cần nói chuyện với Claude Code:

> "Liệt kê các engagement Decepticon hiện có."
> → Claude gọi `decepticon_list_engagements`.

> "Khởi chạy engagement `juice-local` nhắm `http://juice-shop:3000`, scope chỉ host đó,
> rồi theo dõi và tóm tắt finding cho tôi."
> → `decepticon_start_engagement` → poll `decepticon_transcript` → `decepticon_engagement_findings`.

> "Soi OPPLAN và phase hiện tại của engagement đang chạy."
> → `decepticon_engagement_state`.

> "Dừng run hiện tại lại."
> → `decepticon_cancel_engagement`.

Claude đóng vai **người điều phối**: ra lệnh, theo dõi tiến trình, đọc và tổng hợp finding —
còn tấn công thật do các specialist chạy trong sandbox.

---

## D. Chạy qua Python / source checkout (nâng cao)

```bash
pip install 'decepticon[mcp]'          # hoặc: uv sync --extra mcp
# Dựng source Docker stack (quantum-server port 2024). Xem docs/getting-started.md
DECEPTICON_SKIP_BOOT=1 decepticon-mcp --transport stdio   # smoke-test bridge (Ctrl-C thoát)
```

- Luôn đặt `DECEPTICON_SKIP_BOOT=1` cho bridge (nó nói chuyện với server, không dựng agent in-process).
- Bridge nối `DECEPTICON_API_URL` (mặc định `http://localhost:2024`), đổi bằng `--langgraph-url`.
- Token: local Quantum dùng `DECEPTICON_QUANTUM_API_TOKEN` (gửi `x-api-key` chỉ tới loopback / `langgraph:2024`).
  API từ xa → đặt `DECEPTICON_QUANTUM_REMOTE_API_TOKEN` riêng. Các client không theo redirect — trỏ thẳng URL cuối.

---

## E. MCP theo chiều ngược lại — gắn tool ngoài VÀO Decepticon (tùy chọn)

Decepticon cũng có thể **tiêu thụ** server MCP ngoài (Kali MCP, HexStrike) để thêm tool cho agent:

```bash
pip install langchain-mcp-adapters
export DECEPTICON_MCP__SERVERS='{
  "kali": {"url": "http://localhost:8000/mcp", "transport": "streamable_http"},
  "hex":  {"command": "uvx", "args": ["hexstrike"], "transport": "stdio"}
}'
```

Opt-in và additive: JSON hỏng / transport lạ / server không với tới → log rồi bỏ qua, không crash.
(Việc tự động đấu các tool này vào graph đang là follow-up; hiện mới có loader.)

---

## F. Xử lý sự cố nhanh

| Triệu chứng | Xử lý |
|---|---|
| Claude không thấy tool `decepticon_*` | Chưa restart Claude Code sau khi `mcp add`; kiểm tra `claude mcp get decepticon` |
| MCP báo lỗi khởi động | Stack chưa chạy → `decepticon start`; hoặc chưa onboard → `decepticon onboard` |
| `decepticon` not found sau `--` | Dùng đường dẫn tuyệt đối tới launcher trong lệnh `mcp add` |
| `start_engagement` bị từ chối | Stack đã cài bind 1 engagement — dùng đúng tên đang bind, hoặc tạo qua CLI trước |
| Claude "báo xong" nhưng chưa chạy gì | Container đang chạy ≠ engagement hoàn tất — soi `decepticon_transcript` / `findings/` thật |

---

## G. Tóm tắt luồng tích hợp (dán nhanh)

```
decepticon onboard → decepticon start (stack chạy)
   → claude mcp add --scope user decepticon -- decepticon mcp serve
   → decepticon skill install → RESTART Claude Code
   → (tạo/chọn engagement bằng CLI) 
   → nói với Claude: "chạy & theo dõi engagement X, tóm tắt finding"
   → Claude gọi decepticon_* → đọc report
```
