# Sandbox Kali tự cấu hình — tương đương posture bảo mật của Decepticon sandbox.
# Pin base theo digest (đừng dùng tag trôi). Cập nhật digest mới bằng:
#   docker pull kalilinux/kali-rolling:latest
#   docker inspect --format='{{index .RepoDigests 0}}' kalilinux/kali-rolling:latest
FROM kalilinux/kali-rolling@sha256:ab7f9873e9d976d62f59e172350604dd980339f567bfb2eaa5c2bdfaa2dc42b7

# Một RUN layer: cài bộ công cụ pentest web (cơ bản + "web nâng cao") + init (tini).
# Thêm/bớt theo nhu cầu; càng ít tool, bề mặt tấn công nội bộ càng nhỏ.
RUN apt-get update && \
    apt-get install -y --no-install-recommends --no-install-suggests \
        ca-certificates curl wget \
        tini tmux \
        # ── Recon cơ bản ──
        nmap dnsutils whois netcat-openbsd iputils-ping whatweb \
        # ── Recon nâng cao (ProjectDiscovery): liệt kê subdomain + crawl bề mặt ──
        #    subfinder: tìm subdomain · httpx-toolkit (lệnh: httpx-toolkit): probe host sống
        #    katana: crawler, chạy -headless để render SPA (dùng chromium bên dưới)
        subfinder httpx-toolkit katana \
        # ── Khai thác web ──
        sqlmap nikto dirb gobuster \
        # ── Quét lỗ theo template (CVE + misconfig), độ phủ "nhiều case" ──
        nuclei \
        # ── XSS động: dalfox (dùng kèm headless chromium để verify) ──
        dalfox \
        # ── Headless browser: render SPA/DOM cho katana -headless + dalfox ──
        chromium \
        # ── tiện ích ──
        python3 python3-pip jq git && \
    update-ca-certificates && \
    rm -rf /var/lib/apt/lists/*

# jwt_tool KHÔNG có trong apt Kali -> cài từ git chính chủ (ticarpi) + deps bằng pip.
# Tạo wrapper /usr/local/bin/jwt_tool để gọi như một lệnh bình thường.
# (--break-system-packages: Kali theo PEP 668; trong container cô lập là an toàn.)
RUN git clone --depth 1 https://github.com/ticarpi/jwt_tool /opt/jwt_tool && \
    pip3 install --no-cache-dir --break-system-packages -r /opt/jwt_tool/requirements.txt && \
    printf '#!/bin/sh\nexec python3 /opt/jwt_tool/jwt_tool.py "$@"\n' > /usr/local/bin/jwt_tool && \
    chmod +x /usr/local/bin/jwt_tool

# jwt_tool v2.3.0 để dấu ':' trong các khoá comment của file config; Python 3.14
# (configparser mới) từ chối GHI khoá chứa ':' -> lần đầu chạy nó crash khi tạo config.
# Seed sẵn ~/.jwt_tool NGAY TẠI BUILD: tắt tạm bước kiểm tra delimiter rồi gọi đúng
# createConfig của jwt_tool (tự sinh config + cặp khoá), để runtime khỏi phải tạo
# (và không cần mạng). Chạy as root nên HOME=/root = user lúc exec vào sandbox.
RUN printf '%s\n' \
    'import configparser, runpy, sys' \
    'configparser.ConfigParser._validate_key_contents = lambda self, key: None' \
    'sys.argv = ["jwt_tool.py", "seed"]' \
    'try:' \
    '    runpy.run_path("/opt/jwt_tool/jwt_tool.py", run_name="__main__")' \
    'except SystemExit:' \
    '    pass' \
    > /tmp/_seed_jwt.py && \
    python3 /tmp/_seed_jwt.py; rm -f /tmp/_seed_jwt.py && \
    test -f /root/.jwt_tool/jwtconf.ini

# Nạp sẵn kho template nuclei NGAY TẠI BUILD vào /opt — runtime mạng 'lab-net' internal
# chặn egress nên nuclei KHÔNG tự tải template được. Clone shallow rồi bỏ .git cho nhẹ.
# Lúc chạy trỏ nuclei vào đây: nuclei -u <target> -t /opt/nuclei-templates -duc
RUN git clone --depth 1 https://github.com/projectdiscovery/nuclei-templates /opt/nuclei-templates && \
    rm -rf /opt/nuclei-templates/.git

# Người dùng không-root có sẵn (giảm rủi ro nếu muốn chạy tool dưới user thường).
# Mặc định shell exec vào là root; chỉ tool cần raw socket (nmap -sS) mới cần cap NET_RAW.
RUN useradd -m -s /bin/bash pentester

WORKDIR /workspace

# Chromium headless (katana -headless / dalfox cần). Trong container chạy non-root
# thường phải thêm cờ --no-sandbox khi gọi chromium trực tiếp.
ENV CHROMIUM_PATH=/usr/bin/chromium

# tini làm PID 1: reap zombie khi tmux/bash con mồ côi (giống Decepticon dùng init:true).
ENTRYPOINT ["/usr/bin/tini", "--"]
# Mặc định giữ container sống để exec vào làm việc thủ công.
CMD ["sleep", "infinity"]
