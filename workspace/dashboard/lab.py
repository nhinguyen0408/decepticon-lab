#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
lab.py — cập nhật dashboard pentest thủ công (local, không gọi mạng).

Đọc/ghi state.json (nguồn sự thật) rồi sinh lại state.js cho trang index.html.
Chạy trong container Kali (thư mục này mount tại /workspace/dashboard) hoặc trên host.

Ví dụ:
  python3 lab.py target "golf-cms (cổng 4002)"
  python3 lab.py scope  "Chỉ host này, không đụng ngoài phạm vi"
  python3 lab.py phase A2 in_progress
  python3 lab.py phase A1 done
  python3 lab.py finding --phase A4 --type "SQLi login bypass" \
          --endpoint "/rest/user/login" --sev critical --note "' OR 1=1-- trả JWT admin"
  python3 lab.py act "nmap -sV target -p4002"
  python3 lab.py show        # in state hiện tại
  python3 lab.py reset       # xóa findings/activity, phase về pending
"""
import argparse, json, os, sys, datetime

HERE = os.path.dirname(os.path.abspath(__file__))
JSON_PATH = os.path.join(HERE, "state.json")
JS_PATH   = os.path.join(HERE, "state.js")

DEFAULT_PLAN = [
    {"id": "A1", "name": "Recon / fingerprint",        "status": "pending"},
    {"id": "A2", "name": "Liệt kê bề mặt (enum)",       "status": "pending"},
    {"id": "A3", "name": "Map API / endpoint",          "status": "pending"},
    {"id": "A4", "name": "Khai thác SQLi",              "status": "pending"},
    {"id": "A5", "name": "Auth / JWT",                  "status": "pending"},
    {"id": "A6", "name": "IDOR",                        "status": "pending"},
    {"id": "A7", "name": "XSS",                         "status": "pending"},
    {"id": "A8", "name": "Dọn dẹp / báo cáo",           "status": "pending"},
]
VALID_STATUS = {"pending", "in_progress", "done"}
VALID_SEV    = {"critical", "high", "medium", "low", "info"}


def now():
    return datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S")


def load():
    if os.path.exists(JSON_PATH):
        try:
            with open(JSON_PATH, "r", encoding="utf-8") as f:
                st = json.load(f)
        except Exception:
            st = {}
    else:
        st = {}
    st.setdefault("target", "")
    st.setdefault("scope", "")
    st.setdefault("opplan", [dict(p) for p in DEFAULT_PLAN])
    st.setdefault("findings", [])
    st.setdefault("activity", [])
    return st


def save(st):
    st["updated"] = now()
    with open(JSON_PATH, "w", encoding="utf-8") as f:
        json.dump(st, f, ensure_ascii=False, indent=2)
    with open(JS_PATH, "w", encoding="utf-8") as f:
        f.write("window.APPLY(" + json.dumps(st, ensure_ascii=False) + ");\n")


def main():
    ap = argparse.ArgumentParser(add_help=True)
    sub = ap.add_subparsers(dest="cmd")

    p = sub.add_parser("target"); p.add_argument("text")
    p = sub.add_parser("scope");  p.add_argument("text")

    p = sub.add_parser("phase")
    p.add_argument("id"); p.add_argument("status", choices=sorted(VALID_STATUS))

    p = sub.add_parser("finding")
    p.add_argument("--phase", default="")
    p.add_argument("--type", required=True)
    p.add_argument("--endpoint", default="")
    p.add_argument("--sev", required=True, choices=sorted(VALID_SEV))
    p.add_argument("--note", default="")

    p = sub.add_parser("act"); p.add_argument("text")
    sub.add_parser("show")
    sub.add_parser("reset")

    args = ap.parse_args()
    if not args.cmd:
        ap.print_help(); return

    st = load()

    if args.cmd == "target":
        st["target"] = args.text
    elif args.cmd == "scope":
        st["scope"] = args.text
    elif args.cmd == "phase":
        hit = [x for x in st["opplan"] if x["id"].lower() == args.id.lower()]
        if not hit:
            print("Không có giai đoạn id=%s. Hiện có: %s"
                  % (args.id, ", ".join(x["id"] for x in st["opplan"])), file=sys.stderr)
            sys.exit(1)
        hit[0]["status"] = args.status
        st["activity"].append({"t": now(), "text": "Giai đoạn %s -> %s" % (hit[0]["id"], args.status)})
    elif args.cmd == "finding":
        st["findings"].append({
            "t": now(), "phase": args.phase, "type": args.type,
            "endpoint": args.endpoint, "sev": args.sev, "note": args.note,
        })
        st["activity"].append({"t": now(), "text": "Finding [%s] %s %s" % (args.sev, args.type, args.endpoint)})
    elif args.cmd == "act":
        st["activity"].append({"t": now(), "text": args.text})
    elif args.cmd == "show":
        print(json.dumps(st, ensure_ascii=False, indent=2)); return
    elif args.cmd == "reset":
        st["findings"] = []
        st["activity"] = []
        for x in st["opplan"]:
            x["status"] = "pending"

    save(st)
    print("OK — đã cập nhật. Mở index.html để xem (tự refresh 3s).")


if __name__ == "__main__":
    main()
