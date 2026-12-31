# Decepticon — Cơ chế vận hành

> Tài liệu nghiên cứu nội bộ. Nguồn: repo `BitterSecurity/Decepticon` (Apache-2.0),
> đọc trên nhánh `main` ngày 2026-12-29. Bản cài được (`v2.2.2`) dùng LangGraph;
> `main` đang chuyển sang runtime Rust "Quantum Agent" (mục tiêu v3.0.0).
> Chỉ dùng trên hệ thống mình sở hữu hoặc có văn bản ủy quyền kiểm thử.

---

## 1. Tổng quan một câu

Decepticon là **AI agent tự động cho Red Team**: nó biến một chiến dịch (engagement)
thành một **đồ thị mục tiêu (OPPLAN)**, rồi một **orchestrator** điều phối chạy qua
từng mục tiêu — giao việc cho các **specialist** thực thi trong **sandbox Kali cô lập**,
ghi bằng chứng ra đĩa + **knowledge graph**, tất cả dưới ràng buộc liên tục của **RoE**
(Rules of Engagement). Đây là agent mục-tiêu-định-hướng theo kill-chain, không phải scanner.

---

## 2. Vòng đời một engagement (6 bước)

```
1. Onboard            → chọn model, credential, profile
        │
2. Tạo engagement     → khai báo scope + loại trừ, ghi plan/roe.json  (CẤP QUYỀN)
        │
3. Plan (tùy chọn)    → Soundwave thảo luận + soạn 7 tài liệu kế hoạch
        │
4. Dựng OPPLAN        → orchestrator tạo đồ thị mục tiêu + phụ thuộc
        │
5. Vòng lặp thực thi  → chọn mục tiêu sẵn sàng → giao specialist → sandbox → PASSED/BLOCKED ─┐
        │                                                                                    │ lặp
        │<───────────────────────────────────────────────────────────────────────────────── ┘
6. Verify + báo cáo   → thẩm định độc lập → report/ (SARIF, HackerOne/Bugcrowd)

[ Chạy suốt mọi bước: RoE enforcement · time-window · sandbox cô lập ·
  prompt-injection shield · budget · HITL (tùy chọn) ]
```

Phiên bản Mermaid (nếu trình xem hỗ trợ):

```mermaid
flowchart TD
    A[1. Onboard<br/>model + credential] --> B[2. Engagement + RoE<br/>plan/roe.json]
    B --> C[3. Plan tùy chọn<br/>Soundwave · 7 tài liệu]
    C --> D[4. Orchestrator dựng OPPLAN<br/>đồ thị mục tiêu]
    B -.bỏ qua Plan.-> D
    D --> E[5. Vòng lặp thực thi<br/>giao specialist → sandbox]
    E -->|lặp| E
    E --> F[6. Verify + báo cáo<br/>findings/ → report/]
    S[[RoE · time-window · sandbox · injection-shield · budget]] -.ràng buộc.- E
```

---

## 3. Chi tiết từng bước

### Bước 1 — Onboard (`decepticon onboard`)
Wizard cấu hình: xác thực (API key / **Subscription OAuth** Claude Max-Pro-Team, ChatGPT,
Gemini, Copilot, SuperGrok, Perplexity / Ollama local), nhà cung cấp, credential, và
**model profile**:

| Profile | Tier mỗi agent | Dùng khi |
|---|---|---|
| `eco` (mặc định) | HIGH cho orchestrator/exploiter/patcher/analyst, MID cho execution, LOW cho recon/soundwave | Production |
| `max` | mọi agent HIGH | Mục tiêu giá trị cao |
| `test` | mọi agent LOW | Dev / CI |

Cấu hình lưu ở `~/.decepticon/.env`. Chuỗi fallback model dựng theo tier từ các credential khai báo.

### Bước 2 — Tạo engagement + RoE (phần cốt lõi về ủy quyền)
- Khai báo **in-scope targets** và loại trừ; launcher chuẩn hóa về mức host, hiển thị
  phạm vi kết quả để duyệt. Gợi ý từ passive discovery chỉ được thêm khi người vận hành chọn.
- Ghi **`plan/roe.json`** — RoE máy-đọc-được + cửa sổ ủy quyền 7 ngày.
- **Chính việc tạo engagement là hành vi cấp quyền.** Không có lệnh `/mode red approve`,
  không có marker `.red-approved`. Đổi scope là tác vụ riêng của operator; đổi mode không mở rộng scope.
- Runtime **từ chối** (`ROE_CONFIG_MISSING`) nếu RoE thiếu/hỏng/rỗng `in_scope`.

### Bước 3 — Plan tùy chọn (Soundwave)
`/mode plan` để thảo luận giả định, scope, threat profile, mục tiêu, liên hệ, deconfliction,
xử lý dữ liệu, điều kiện dừng/dọn dẹp. Soundwave là graph **độc lập** (không phải sub-agent),
soạn 7 tài liệu kèm RoE read-only:

| Tài liệu | Nội dung |
|---|---|
| `threat-profile.json` | Mô hình đối thủ + kỹ thuật liên quan |
| `conops.json` | Khái niệm tác chiến trong scope |
| `deconfliction.json` | Định danh operator + phối hợp |
| `contact.json` | Liên hệ + leo thang |
| `data-handling.json` | Xử lý & lưu trữ bằng chứng |
| `abort.json` | Điều kiện dừng + phản ứng |
| `cleanup.json` | Hiện vật dự kiến + cách dọn |

Soundwave **không** chạy tấn công hay ghi đè `plan/roe.json`. Publish không đổi scope,
không bắt đầu thực thi. Red có thể chạy thẳng không cần bộ tài liệu này.

### Bước 4 — Dựng OPPLAN (đồ thị tác chiến có phiên bản)
Orchestrator biến scope + **execution workflow** (`red-team` / `pentest` / `bug-bounty`
/ `vulnerability-research`, được pin source/version/hash vào thread) thành một **DAG**:
- **Node** = mục tiêu có giới hạn, **cạnh** = điều kiện tiên quyết thật sự.
- Ba dạng tiên quyết:
  - `blocked_by`: mọi node tiền nhiệm phải hoàn thành.
  - `any_of`: mỗi nhóm cần ≥1 tiền nhiệm hoàn thành.
  - `required_fact_ids`: mỗi fact cần nhà sản xuất đã hoàn thành + đường dẫn bằng chứng đã ghi.
- `commit_opplan` nộp cả đồ thị với ID ổn định + `expected_revision`; từ chối ID trùng/thiếu,
  self-edge, chu trình, thiếu nguồn fact, thứ tự hoàn thành bất khả thi.
- Ghi `plan/opplan.json`; replan chỉ sửa được việc `pending`/`blocked`, không ghi đè ngầm
  việc `active`/`completed`/`cancelled`.

### Bước 5 — Vòng lặp thực thi
```
          ┌──────────────── update_objective (lưu revision mới) ────────────────┐
          │                                                                      │
   [OPPLAN đồ thị] ──frontier sẵn sàng──► [Orchestrator] ──task(id, revision)──► [Specialist]
                                              check RoE,          context MỚI mỗi mục tiêu   │
                                              ủy quyền mục tiêu    (mục tiêu + RoE + finding) │
                                              ◄──── PASSED / BLOCKED ──────────────           │
                                                                                     chạy công cụ
                                                                                              │
                                                                             [Sandbox Kali: bash/tmux,
                                                                              nmap, sqlmap, sliver, C2…]
                                                                                              │
                                                                             [KG (Neo4j) + workspace/findings]
                                                                                              │
                                                                             [finding_verifier → finding_reporter]
```
- **Ready frontier** = các mục tiêu lá đã thỏa cả ba dạng tiên quyết. Orchestrator còn kiểm
  RoE hiện hành, ủy quyền mục tiêu, và chất lượng bằng chứng trước khi giao.
- `task(task_id, plan_revision)`: dispatcher từ chối revision cũ, node không-lá/không-thực-thi-được,
  tiên quyết chưa thỏa. Dispatcher **nối tiếp** từng specialist cho mỗi engagement (dù nhiều node sẵn sàng).
- **Fresh context model**: mỗi specialist có **context window mới** cho từng mục tiêu — chỉ nhận
  mục tiêu + rào RoE + finding liên quan → chống phình context trong engagement dài.
- Specialist chạy công cụ trong **sandbox Kali**, bash chạy trong **tmux bền vững** (tự nhận prompt
  tương tác của `msfconsole`/`sliver-client`/`evil-winrm`…), ghi `workspace/` + KG.
- Trả **PASSED/BLOCKED** kèm outcome: `finding` / `no-finding` / `objective-met`.
  Lỗi hạ tầng, việc không kết luận được, từ chối vì ngoài scope → **BLOCKED có lý do**,
  KHÔNG thành finding.
- `record_plan_fact` kiểm nhà sản xuất đã hoàn thành + có đường dẫn bằng chứng (không xác nhận
  nội dung đúng — orchestrator phải tự soi). `revoke_plan_fact` làm vô hiệu fact bị bác bỏ và
  chặn **transitively** mọi dependent (trừ node còn route `any_of` khác).

### Bước 6 — Verify & báo cáo
- `finding_verifier`: thẩm định **độc lập** bằng tái hiện + đối chứng âm; CRITICAL/HIGH cần ≥2 phương pháp.
- `finding_reporter`: viết báo cáo chuẩn sau khi verify — **không có công cụ shell**.
- Xuất `report/` dạng SARIF, HackerOne, Bugcrowd. Nếu không có finding: báo cáo bề mặt đã test,
  kết quả âm, phần chưa phủ, và giới hạn.

---

## 4. Các agent (16+ specialist)

Mỗi agent có context window sạch mỗi mục tiêu; finding lưu đĩa + KG, không nằm trong trí nhớ agent.

- **Orchestrators**: `decepticon` (chính), `vulnresearch` (pipeline 5 bước:
  scanner→detector→verifier→exploiter→patcher), `soundwave` (lập kế hoạch), `autohunt` (bootstrap planner).
- **Recon / Exploit / Post-Exploit**.
- **Chuyên gia lĩnh vực**: `ad_operator` (Active Directory), `cloud_hunter`, `contract_auditor`
  (Solidity/EVM), `reverser` (Ghidra/REA), `analyst`, `phisher`, `mobile_operator`,
  `wireless_operator`, `osint_operator`, `iot_operator`, `ics_operator` (OT/SCADA),
  `forensicator` (DFIR/purple), `supply_chain_operator`.
- **Thẩm định/báo cáo**: `finding_verifier`, `finding_reporter`.

Graph đăng ký trong `langgraph.json` (Python `v2.2.2`) / `runtime/quantum-agent/src/bin/server.rs` (Rust).

---

## 5. Middleware & cơ chế an toàn

Mỗi agent lắp stack middleware từ các **slot** có tên cố định. Nhóm an toàn ("safety-critical")
gồm: `engagement-context`, `time-window`, `untrusted-output`, `prompt-injection-shield`,
`sandbox-notification`, `opscontrol-notification`, `hitl-approval`.

| Middleware | Vai trò |
|---|---|
| `TimeWindowMiddleware` | Tạm dừng run ngoài `authorized_windows` / trong `blackout_windows` |
| `UntrustedOutputMiddleware` | Bọc output công cụ (stdout, file, KG) trong `<UNTRUSTED_TOOL_OUTPUT>` chống tái-chỉ-đạo |
| `PromptInjectionShieldMiddleware` | Deny-list bọc output do kẻ tấn công kiểm soát |
| `EngagementContextMiddleware` | Bơm metadata engagement + mang RoE vào tool call (safety-critical) |
| `BudgetEnforcementMiddleware` | Trần chi phí mỗi engagement |
| `HITLApprovalMiddleware` | Cổng duyệt người cho hành động rủi ro cao (opt-in, tắt mặc định) |
| `OPPLANMiddleware` | Bơm bảng tiến độ OPPLAN + CRUD mục tiêu |
| `SubAgentMiddleware` | Cho orchestrator giao việc qua `task()` |

Plugin chỉ thay/tắt được slot safety-critical khi bật cờ `DECEPTICON_ALLOW_SAFETY_OVERRIDES=1`
(nếu không → `SafetyOverrideViolation`).

### RoE machine-enforcement
- **OpenShell sandbox** là *cơ quan ranh giới mạng duy nhất*: biên dịch `machine_enforcement`
  thành `SandboxPolicy`, gắn lúc tạo sandbox nên "sandbox sinh ra đã bị giới hạn"; áp cho mọi
  kết nối (kể cả redirect, subresource). RoE đổi → thu hồi binding, kiểm lại trước mỗi lần chạy.
- Trường: `in_scope`, `out_of_scope`, `forbidden_destinations`, `allow_cloud_metadata`,
  `allow_sensitive_tlds`, `authorized_windows`, `blackout_windows`. `*` khớp đúng 1 nhãn DNS.
- Permission flag phải là boolean JSON thật; chuỗi/số/null bị từ chối, không ép thành ủy quyền.
- Blackout windows ưu tiên hơn authorized windows; clock không có timezone bị từ chối.

### Cô lập hạ tầng (two-network)
- Quản lý (`decepticon-net`): LiteLLM, PostgreSQL, Neo4j, service agent (LangGraph/Quantum).
- Tác chiến (`sandbox-net`): sandbox Kali, C2 server, targets.
- Neo4j dual-homed (agent trên mgmt ghi finding từ trong sandbox). Lưu ý: service agent và Neo4j
  cũng join `sandbox-net` → đánh giá reachability theo Compose thực tế, không mặc định an toàn.
- Workload chuyên biệt (BloodHound, Sliver C2, REA/Ghidra) chỉ spawn khi orchestrator gọi
  `ops_start(...)` (ADR-0006).

---

## 6. Knowledge Graph (Neo4j)

Lưu host/service/lỗ hổng/finding/đường tấn công. Công cụ tiêu biểu (phụ thuộc role + plugin):
`kg_add_node`, `kg_add_edge`, `kg_query`, `kg_neighbors`, `kg_stats`, `plan_attack_chains`,
`suggest_objectives_from_chains`, `kg_ingest_sarif` / `kg_ingest_nmap_xml` / `kg_ingest_nuclei_jsonl`.
Middleware KG thêm `kg_record` / `kg_ingest` cho Analyst, AD Operator, Contract Auditor.
Skillogy dùng chung Neo4j này cho catalog SKILL.md; BloodHound có `bhce-neo4j` riêng.
Chẩn đoán: `decepticon kg-health`.

---

## 7. Hướng sản phẩm — Offensive Vaccine (đang quy hoạch)

Vòng khép kín **attack → defend → verify**: mỗi finding → brief khắc phục → áp mitigation →
tái tấn công (BLOCKED = phòng thủ giữ vững ✓ / PASSED = thất bại, lặp tiếp) → ghi KG.
Mục tiêu dài hạn: tích hợp Decepticon + AutoBot (Blue Cell) thành hệ thống an ninh AI-native.
*Đây là định hướng, chưa phải hiện thực trong code hiện tại.*

---

## 8. Yêu cầu & cách dùng nhanh

- **Phụ thuộc cứng duy nhất: Docker** (Compose v2) — hoặc Podman 4.4+/nerdctl. Mọi thứ khác chạy trong container.
- RAM ≥ 8GB (khuyến nghị 16GB), đĩa ≥ 10–20GB. Windows: native (Docker Desktop) hoặc WSL2.
- Luồng tối thiểu: cài Docker → script cài → `decepticon onboard` → `decepticon` → tạo engagement + scope → chạy.
- Tích hợp coding agent: `claude mcp add --scope user decepticon -- decepticon mcp serve` (vẫn cần Docker nền).
- Thư viện: `pip install decepticon` (client SDK; cần runtime service qua `DECEPTICON_LLM__PROXY_URL`, `SANDBOX_URL`).

### Lệnh CLI hay dùng
`/model` `/status` `/plan` `/mode red|blue|plan` `/new` `/sessions` `/resume` `/queue` `/version` `/quit`
· `decepticon status|logs|kg-health|stop` · `decepticon start --workflow pentest`.

---

## 9. Tham chiếu tài liệu gốc (trong repo)

| Chủ đề | File |
|---|---|
| Kiến trúc & mạng | `docs/architecture.md` |
| Roster agent + middleware | `docs/agents.md` |
| Luồng engagement | `docs/engagement-workflow.md` |
| OPPLAN DAG | `docs/red-team/opplan-dag.md` |
| RoE enforcement | `docs/security/roe-machine-enforcement.md` |
| Threat model (Decepticon là mục tiêu) | `docs/security/decepticon-threat-model.md` |
| Knowledge graph | `docs/knowledge-graph.md` |
| Skillogy | `docs/skillogy.md` |
| Offensive Vaccine | `docs/offensive-vaccine.md` |
| Benchmark so sánh | `docs/benchmark-comparison.md` |
