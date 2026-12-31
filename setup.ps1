<#
  setup.ps1 — Cài decepticon-lab trên Windows bằng 1 lần chạy.
  Gồm: build sandbox Kali + target bia tập + dashboard, và (tuỳ chọn) cài CLI Decepticon
  với telemetry TẮT sẵn. KHÔNG bật AI stack, KHÔNG chạy onboard, KHÔNG nhập API key.

  Dùng:
    powershell -ExecutionPolicy Bypass -File .\setup.ps1
  Tham số:
    -SkipCli      bỏ qua cài CLI Decepticon
    -SkipBuild    bỏ qua build (dùng image đã có)
    -Target <img> đổi image target (vd: bkimminich/juice-shop)
    -NoVerify     bỏ qua bước kiểm tra sau cài

  ⚠️ Chỉ test hệ thống anh sở hữu hoặc có văn bản uỷ quyền.
#>
param(
  [switch]$SkipCli,
  [switch]$SkipBuild,
  [string]$Target = "",
  [switch]$NoVerify
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $root

function Say($m, $c = "Cyan") { Write-Host $m -ForegroundColor $c }
function Ok($m)   { Write-Host "  [OK]  $m" -ForegroundColor Green }
function Warn($m) { Write-Host "  [!]   $m" -ForegroundColor Yellow }

Say "=================================================================="
Say " decepticon-lab — setup (Windows)"
Say " Chi test he thong ban so huu / co uy quyen. Khong lam gi ngoai pham vi."
Say "=================================================================="

# --- 1. Kiem tra Docker ---
Say "`n[1/6] Kiem tra Docker..."
try { docker version --format '{{.Server.Version}}' | Out-Null; Ok "Docker dang chay" }
catch { Warn "Khong thay Docker dang chay. Cai/khoi dong Docker Desktop (co WSL2) roi chay lai."; exit 1 }
try { docker compose version | Out-Null; Ok "docker compose san sang" }
catch { Warn "Thieu 'docker compose' v2."; exit 1 }

# --- 2. File .env ---
Say "`n[2/6] Cau hinh .env..."
if (-not (Test-Path ".env")) { Copy-Item ".env.example" ".env"; Ok "Tao .env tu .env.example" }
else { Ok ".env da co" }
if ($Target -ne "") {
  (Get-Content ".env") -replace '^TARGET_IMAGE=.*', "TARGET_IMAGE=$Target" | Set-Content -Encoding utf8 ".env"
  Ok "Dat TARGET_IMAGE=$Target"
}

# --- 3. CLI Decepticon (tuy chon) — telemetry TAT san, KHONG onboard ---
if (-not $SkipCli) {
  Say "`n[3/6] CLI Decepticon (telemetry off, khong bat AI stack)..."
  $dec = Join-Path $env:USERPROFILE ".decepticon"
  New-Item -ItemType Directory -Force -Path $dec | Out-Null
  $denv = Join-Path $dec ".env"
  if (-not (Test-Path $denv)) {
    "# Pre-set by setup: tat telemetry truoc khi onboard`nDECEPTICON_TELEMETRY=off`nDO_NOT_TRACK=1" |
      Set-Content -Encoding utf8 $denv
    Ok "Ghi $denv (telemetry OFF)"
  } else { Ok "~/.decepticon/.env da co (giu nguyen)" }

  $already = (Get-Command decepticon -ErrorAction SilentlyContinue) -or (Test-Path (Join-Path $dec "bin\decepticon.exe"))
  if ($already) { Ok "CLI Decepticon da cai — bo qua" }
  else {
    Warn "Sap tai va chay installer chinh thuc tu https://decepticon.red/install.ps1"
    try { Invoke-RestMethod https://decepticon.red/install.ps1 | Invoke-Expression; Ok "Da cai CLI Decepticon" }
    catch { Warn "Cai CLI that bai ($($_.Exception.Message)). Cai tay sau bang: irm https://decepticon.red/install.ps1 | iex" }
  }
  Warn "LUU Y: KHONG chay 'decepticon onboard' trong script nay. Khi nao can AI stack thi tu lam — se nhap API key va mo luong gui du lieu len cloud."
} else { Say "`n[3/6] Bo qua cai CLI (-SkipCli)." }

# --- 4. Build sandbox ---
if (-not $SkipBuild) {
  Say "`n[4/6] Build image sandbox (lan dau mat vai phut)..."
  docker compose build sandbox
  Ok "Build xong"
} else { Say "`n[4/6] Bo qua build (-SkipBuild)." }

# --- 5. Keo target + khoi dong lab ---
Say "`n[5/6] Keo target va khoi dong lab..."
try { docker compose pull target 2>$null } catch {}
docker compose up -d
Ok "Lab dang chay (lab-sandbox + lab-target)"

# --- 6. Kiem tra ---
if (-not $NoVerify) {
  Say "`n[6/6] Kiem tra nhanh..."
  Start-Sleep -Seconds 3
  try {
    docker compose exec -T sandbox which nmap sqlmap gobuster whatweb curl | Out-Null
    Ok "Bo cong cu pentest co mat"
  } catch { Warn "Chua thay du cong cu — doi container khoi dong roi thu lai." }
  $code = (docker compose exec -T sandbox sh -lc 'curl -s -o /dev/null -w "%{http_code}" http://target:3000/ 2>/dev/null') 2>$null
  if ($code -match '^(2|3)\d\d') { Ok "Sandbox goi duoc target (HTTP $code)" } else { Warn "Chua goi duoc target (HTTP $code) — co the app chua san sang." }
  $eg = (docker compose exec -T sandbox sh -lc 'curl -s -o /dev/null -w "%{http_code}" --max-time 5 https://example.com/ 2>/dev/null') 2>$null
  if ($eg -eq "000") { Ok "Egress bi chan (khong ra Internet) — dung thiet ke" } else { Warn "Egress KHONG bi chan (HTTP $eg) — kiem tra lab-net internal." }
} else { Say "`n[6/6] Bo qua verify (-NoVerify)." }

# --- Dashboard ---
$dash = Join-Path $root "workspace\dashboard\index.html"
Say "`n=================================================================="
Ok "XONG. Lab da san sang."
Say " Dashboard : $dash"
Say "   -> nhap dup mo bang trinh duyet (tu refresh 3s, khong goi mang ra ngoai)."
Say " Vao sandbox: docker compose exec sandbox bash"
Say " Cap nhat dashboard trong Kali: cd /workspace/dashboard; python3 lab.py ..."
Say " Danh target tren HOST (vd cong 4002):"
Say "   docker compose -f docker-compose.yml -f compose.host-target.yml up -d"
Say "   -> trong Kali target la: host.docker.internal:4002"
Say " Doc docs/00-tong-ket-du-an.md de nam toan bo + tu dien thuat ngu."
Say " Xoa sach khi xong: docker compose down -v"
Say "=================================================================="
try { Start-Process $dash } catch {}
