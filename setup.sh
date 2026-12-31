#!/usr/bin/env bash
# setup.sh — Cài decepticon-lab trên Linux/macOS bằng 1 lần chạy.
# Gồm: build sandbox Kali + target bia tập + dashboard, và (tuỳ chọn) cài CLI Decepticon
# với telemetry TẮT sẵn. KHÔNG bật AI stack, KHÔNG chạy onboard, KHÔNG nhập API key.
#
# Dùng:   chmod +x setup.sh && ./setup.sh
# Cờ:     --skip-cli   --skip-build   --target <image>   --no-verify
#
# ⚠️ Chỉ test hệ thống bạn sở hữu hoặc có văn bản uỷ quyền.
set -euo pipefail

SKIP_CLI=0; SKIP_BUILD=0; NO_VERIFY=0; TARGET=""
while [ $# -gt 0 ]; do
  case "$1" in
    --skip-cli) SKIP_CLI=1 ;;
    --skip-build) SKIP_BUILD=1 ;;
    --no-verify) NO_VERIFY=1 ;;
    --target) TARGET="${2:-}"; shift ;;
    *) echo "Tham so la: $1"; exit 1 ;;
  esac
  shift
done

cd "$(dirname "$0")"
say(){ printf '\033[36m%s\033[0m\n' "$*"; }
ok(){  printf '  \033[32m[OK]\033[0m %s\n' "$*"; }
warn(){ printf '  \033[33m[!]\033[0m %s\n' "$*"; }

say "=================================================================="
say " decepticon-lab — setup (Linux/macOS)"
say " Chi test he thong ban so huu / co uy quyen. Khong lam gi ngoai pham vi."
say "=================================================================="

# --- 1. Docker ---
say ""; say "[1/6] Kiem tra Docker..."
if docker version >/dev/null 2>&1; then ok "Docker dang chay"; else warn "Docker chua chay. Cai/khoi dong Docker roi chay lai."; exit 1; fi
if docker compose version >/dev/null 2>&1; then ok "docker compose san sang"; else warn "Thieu 'docker compose' v2."; exit 1; fi

# --- 2. .env ---
say ""; say "[2/6] Cau hinh .env..."
if [ ! -f .env ]; then cp .env.example .env; ok "Tao .env tu .env.example"; else ok ".env da co"; fi
if [ -n "$TARGET" ]; then
  if grep -q '^TARGET_IMAGE=' .env; then
    sed -i.bak "s#^TARGET_IMAGE=.*#TARGET_IMAGE=$TARGET#" .env && rm -f .env.bak
  else echo "TARGET_IMAGE=$TARGET" >> .env; fi
  ok "Dat TARGET_IMAGE=$TARGET"
fi

# --- 3. CLI Decepticon (tuy chon) — telemetry TAT san, KHONG onboard ---
if [ "$SKIP_CLI" -eq 0 ]; then
  say ""; say "[3/6] CLI Decepticon (telemetry off, khong bat AI stack)..."
  DEC="$HOME/.decepticon"; mkdir -p "$DEC"
  if [ ! -f "$DEC/.env" ]; then
    printf '# Pre-set by setup: tat telemetry truoc khi onboard\nDECEPTICON_TELEMETRY=off\nDO_NOT_TRACK=1\n' > "$DEC/.env"
    ok "Ghi $DEC/.env (telemetry OFF)"
  else ok "~/.decepticon/.env da co (giu nguyen)"; fi

  if command -v decepticon >/dev/null 2>&1 || [ -x "$DEC/bin/decepticon" ]; then
    ok "CLI Decepticon da cai — bo qua"
  else
    warn "Sap tai & chay installer chinh thuc tu https://decepticon.red/install.sh"
    if curl -fsSL https://decepticon.red/install.sh | sh; then ok "Da cai CLI Decepticon"
    else warn "Cai CLI that bai. Xem huong dan tai https://decepticon.red (hoac bo qua bang --skip-cli)."; fi
  fi
  warn "LUU Y: KHONG chay 'decepticon onboard' trong script nay. Khi nao can AI stack thi tu lam — se nhap API key va mo luong gui du lieu len cloud."
else say ""; say "[3/6] Bo qua cai CLI (--skip-cli)."; fi

# --- 4. Build ---
if [ "$SKIP_BUILD" -eq 0 ]; then
  say ""; say "[4/6] Build image sandbox (lan dau mat vai phut)..."
  docker compose build sandbox; ok "Build xong"
else say ""; say "[4/6] Bo qua build (--skip-build)."; fi

# --- 5. Keo target + up ---
say ""; say "[5/6] Keo target & khoi dong lab..."
docker compose pull target >/dev/null 2>&1 || true
docker compose up -d
ok "Lab dang chay (lab-sandbox + lab-target)"

# --- 6. Verify ---
if [ "$NO_VERIFY" -eq 0 ]; then
  say ""; say "[6/6] Kiem tra nhanh..."; sleep 3
  if docker compose exec -T sandbox which nmap sqlmap gobuster whatweb curl >/dev/null 2>&1; then ok "Bo cong cu pentest co mat"; else warn "Chua thay du cong cu."; fi
  CODE=$(docker compose exec -T sandbox sh -lc 'curl -s -o /dev/null -w "%{http_code}" http://target:3000/ 2>/dev/null' || echo "err")
  case "$CODE" in 2*|3*) ok "Sandbox goi duoc target (HTTP $CODE)";; *) warn "Chua goi duoc target (HTTP $CODE).";; esac
  EG=$(docker compose exec -T sandbox sh -lc 'curl -s -o /dev/null -w "%{http_code}" --max-time 5 https://example.com/ 2>/dev/null' || echo "000")
  if [ "$EG" = "000" ]; then ok "Egress bi chan (khong ra Internet) — dung thiet ke"; else warn "Egress KHONG bi chan (HTTP $EG) — kiem tra lab-net internal."; fi
else say ""; say "[6/6] Bo qua verify (--no-verify)."; fi

DASH="$(pwd)/workspace/dashboard/index.html"
say ""; say "=================================================================="
ok "XONG. Lab da san sang."
say " Dashboard : $DASH"
say "   -> mo bang trinh duyet (tu refresh 3s, khong goi mang ra ngoai)."
say " Vao sandbox: docker compose exec sandbox bash"
say " Cap nhat dashboard trong Kali: cd /workspace/dashboard; python3 lab.py ..."
say " Danh target tren HOST (vd cong 4002):"
say "   docker compose -f docker-compose.yml -f compose.host-target.yml up -d"
say "   -> trong Kali target la: host.docker.internal:4002"
say " Doc docs/00-tong-ket-du-an.md de nam toan bo + tu dien thuat ngu."
say " Xoa sach khi xong: docker compose down -v"
say "=================================================================="
