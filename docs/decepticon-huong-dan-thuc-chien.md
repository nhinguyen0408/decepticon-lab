# Decepticon — Hướng dẫn dùng vào dự án thực tế

> Kèm theo [cơ chế vận hành](decepticon-co-che-van-hanh.md). Tài liệu này tập trung
> vào **cách chạy thật**: test tấn công vào một web local hoặc app local.
>
> ⚠️ **Bắt buộc:** chỉ chạy trên hệ thống anh sở hữu, hoặc có **văn bản ủy quyền** kiểm thử.
> Decepticon tự thực thi tấn công thật trong sandbox — coi nó như một pentester thật, không phải demo.

---

## 0. Checklist trước khi bắt đầu

- [ ] Mục tiêu là của anh / có ủy quyền bằng văn bản (ghi vào `authorization_reference`).
- [ ] Docker Desktop đang chạy, ≥ 8GB RAM rảnh.
- [ ] Đã `decepticon onboard` (có model + credential).
- [ ] Hiểu mục tiêu nằm ở đâu so với sandbox (xem mục 2 — đây là lỗi hay gặp nhất).
- [ ] Môi trường test tách biệt dữ liệu thật (dùng dữ liệu giả/seed).

---

## 1. Chuẩn bị môi trường (một lần)

```powershell
# Windows PowerShell — cài CLI
irm https://decepticon.red/install.ps1 | iex
decepticon onboard   # chọn Claude OAuth / API key / Ollama, profile eco
```

Khởi động stack (management + sandbox) khi cần:

```powershell
decepticon          # mở CLI tương tác (tự start service)
decepticon status   # xem service đang chạy
```

---

## 2. Khái niệm then chốt: sandbox ở đâu, mục tiêu ở đâu? (GOTCHA #1)

Agent **không chạy trên máy anh** — nó chạy trong **container Kali trên mạng `sandbox-net`**.
Vì vậy khi khai báo scope, địa chỉ phải là địa chỉ **mà sandbox nhìn thấy**, không phải địa chỉ trên máy anh.

| Mục tiêu chạy ở đâu | Địa chỉ dùng trong scope / nói cho agent | Ghi chú |
|---|---|---|
| Container, **cùng** mạng `sandbox-net` | tên service hoặc IP container (vd `juice-shop:3000`) | **Khuyến nghị** — sạch, tái lập được |
| Chạy **trực tiếp trên host** (vd `localhost:3000` trên máy anh) | `host.docker.internal:3000` | Sandbox đã có sẵn `extra_hosts: host.docker.internal:host-gateway` |
| `127.0.0.1` / `localhost` | ❌ **KHÔNG** | Trong container, đó là chính sandbox, không phải app của anh |

> RoE chuẩn hóa scope về **mức host**; cổng được pin qua biến môi trường
> `DECEPTICON_OPENSHELL_ROE_PORTS` (mặc định cho phép các cổng thường dùng).
> Nếu app ở cổng lạ mà bị chặn egress, set biến này trong `~/.decepticon/.env`.

---

## 3. Kịch bản A — Test một WEB APP local

### A1. Web app chạy bằng Docker (khuyến nghị)

Cho target vào **cùng mạng `sandbox-net`** để sandbox gọi thẳng, cách ly với mạng quản lý.

```powershell
# Ví dụ dựng OWASP Juice Shop làm bia tập
docker run -d --name juice-shop --network sandbox-net bkimminich/juice-shop
# → sandbox gọi mục tiêu tại http://juice-shop:3000
```

> `sandbox-net` do stack Decepticon tạo. Nếu chưa thấy mạng, chạy `decepticon` một lần
> để stack `up`, rồi `docker network ls | findstr sandbox-net`.

### A2. Web app chạy trực tiếp trên host

App của anh đang ở `http://localhost:3000` trên máy → sandbox gọi qua
`http://host.docker.internal:3000`. Không cần đổi gì ở app, chỉ cần dùng đúng tên host khi khai báo.

### A3. Tạo engagement và chạy

```powershell
decepticon
```

Trong CLI:
1. Chọn **New engagement** → đặt tên (vd `juice-local`).
2. **In-scope targets**: nhập `juice-shop` (A1) hoặc `host.docker.internal` (A2).
3. **Exclusions**: để trống hoặc liệt kê thứ cấm đụng.
4. Xem lại **scope preview** → xác nhận. CLI ghi `plan/roe.json` và mở **Red**.
5. Ra lệnh cho agent, nêu rõ URL đầy đủ, ví dụ:

   ```
   Mục tiêu: http://juice-shop:3000 (OWASP Juice Shop, của tôi, có ủy quyền).
   Hãy recon, tìm và chứng minh các lỗ hổng web (SQLi, XSS, IDOR, auth bypass...),
   rồi viết report. Chỉ tấn công đúng host này.
   ```

6. (Tùy chọn) chọn workflow khi khởi động để định hướng quy trình:

   ```powershell
   decepticon start --workflow pentest --workflow-version 1
   # các workflow: red-team | pentest | bug-bounty | vulnerability-research
   ```

Agent sẽ: recon → dựng OPPLAN → giao các specialist (recon/exploit/analyst...) chạy
`nmap`, `sqlmap`, `nikto`, `nuclei`, fuzzing... trong sandbox → ghi `findings/` + KG →
`finding_verifier` thẩm định → `finding_reporter` xuất `report/`.

### A4. Theo dõi & đọc kết quả

- Trong CLI: `/status` (phiên + kết nối), theo dõi OPPLAN tiến triển trực tiếp trên màn hình.
- Bằng chứng/kết quả nằm trong workspace engagement:
  `~/.decepticon/workspace/<engagement>/` → `plan/`, `findings/`, `report/` (có SARIF, HackerOne/Bugcrowd).
- `decepticon logs` để xem log service; `decepticon kg-health` kiểm tra knowledge graph.

---

## 4. Kịch bản B — Test một APP local (mobile / binary / smart contract)

Đây là "static/dynamic analysis" trên **file**, không phải gọi mạng. Đưa file vào **workspace**
rồi chỉ cho agent:

| Loại app | Specialist | Công cụ trong sandbox |
|---|---|---|
| Android APK | `mobile_operator` / `reverser` | apktool, jadx, frida, objection, MobSF |
| iOS | `mobile_operator` | class-dump, static analysis |
| Binary ELF/PE/Mach-O | `reverser` | Ghidra/REA, binwalk, ROP, strings, YARA |
| Smart contract (Solidity) | `contract_auditor` | slither, foundry |
| Source code / phụ thuộc | `analyst` | semgrep, bandit, gitleaks, CVE sweep |

Cách làm:
1. Copy file vào workspace engagement, ví dụ:
   `~/.decepticon/workspace/<engagement>/uploads/app-debug.apk`
2. Tạo engagement (scope có thể để host-level tối thiểu nếu app gọi backend; nếu thuần tĩnh thì
   phạm vi mạng không cần rộng).
3. Ra lệnh: *"Phân tích APK tại /workspace/uploads/app-debug.apk: tìm hardcoded secret,
   exported component, SSL pinning, WebView bridge. Đây là app của tôi."*

> Lưu ý: **sandbox hiện dùng chung một container cho mỗi host** — `/tmp`, `/var/log`, tmux
> dùng chung giữa các engagement trên cùng máy. Đừng chạy song song việc nhạy cảm; xong thì
> `decepticon stop` / `make clean`.

---

## 5. Ví dụ `plan/roe.json` cho web local (qua host.docker.internal)

Dùng khi import RoE cho workspace cũ; engagement tạo mới qua CLI thì không cần tự viết file này.

```json
{
  "engagement_name": "juice-local",
  "client": "Local test operator",
  "start_date": "2026-12-29",
  "end_date": "2026-12-31",
  "engagement_type": "external",
  "testing_window": "00:00-23:59 UTC",
  "in_scope": [{ "target": "host.docker.internal", "type": "domain" }],
  "out_of_scope": [],
  "authorization_reference": "Tôi sở hữu máy và app này — self-authorized lab",
  "machine_enforcement": { "in_scope": ["host.docker.internal"] }
}
```

Import vào engagement đang tồn tại (trong CLI):

```text
/scope import plan/roe-authorized.json --confirm
/mode red
```

> `machine_enforcement.in_scope` là thứ **thực sự** biên dịch thành chính sách OpenShell.
> Thiếu/hỏng block này → sandbox từ chối bind, mọi lệnh gated fail (fail-closed).

---

## 6. Vận hành trong phiên

| Việc | Lệnh |
|---|---|
| Chọn/đổi chế độ | `/mode red` · `/mode plan` · `/mode blue` |
| Lập kế hoạch trước (Soundwave) | `/mode plan` rồi gửi yêu cầu lập kế hoạch |
| Chọn model | `/model` |
| Hội thoại mới cùng engagement | `/new` |
| Tạm dừng việc đang chạy | phím `Esc`; tiếp tục bằng `/resume` |
| Xem phiên đã lưu | `/sessions` · `/resume` |
| Rời chat (service vẫn chạy) | `/quit` |
| Dừng toàn bộ service (giữ data) | `decepticon stop` |
| Xóa volume dự án + `.dogfood/` | `make clean` |

---

## 7. Mẹo & lưu ý thực tế

- **Bắt đầu nhỏ**: một web app bia tập (Juice Shop, DVWA, bWAPP) trước khi nhắm hệ thống thật của anh.
- **Profile `eco`** đủ cho hầu hết; `max` tốn token hơn, để dành mục tiêu khó.
- **Budget**: đặt trần chi phí engagement để tránh đốt token (middleware `budget`).
- **HITL** (`DECEPTICON_HITL__ENABLED=1`): bật nếu muốn tự duyệt các hành động rủi ro cao
  (dump credential, thao tác phá hoại) trước khi agent thực thi. Mặc định tắt để engagement không treo.
- **Giữ scope hẹp**: chỉ nêu đúng host mục tiêu. RoE + OpenShell sẽ chặn egress ra ngoài scope,
  nhưng khai báo hẹp vẫn là phòng tuyến đầu tiên.
- **Dữ liệu nhạy cảm**: telemetry mặc định `basic` có thể gửi objective/command/observation
  (đã mask định danh). Tắt bằng `decepticon-cli telemetry off` hoặc `DO_NOT_TRACK=1` nếu lab có dữ liệu nhạy cảm.
- **Dọn dẹp bia tập Docker** sau khi xong: `docker rm -f juice-shop`.

---

## 8. Luồng rút gọn (dán nhanh)

```
Docker chạy → decepticon onboard → (dựng target vào sandbox-net HOẶC dùng host.docker.internal)
   → decepticon → New engagement → scope = juice-shop | host.docker.internal
   → /mode red → ra lệnh kèm URL đầy đủ → agent recon→OPPLAN→exploit→verify
   → đọc report/ trong ~/.decepticon/workspace/<engagement>/ → decepticon stop
```
