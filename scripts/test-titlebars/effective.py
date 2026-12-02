# Which windows get a bar from the rules general.lua made (in order, last wins)
import json, re, sys
rules = [l.rstrip("\n").split("\t") for l in open(sys.argv[1]) if l.strip()]
clients = json.load(open(sys.argv[2]))
bad = []
for r in rules:
    for rx in r[1:3]:
        # RE2 rejects "\" before a word character it doesn't know (\_ and the like)
        for m in re.finditer(r"\\(.)", rx):
            if re.match(r"[A-Za-z0-9_]", m.group(1)):
                bad.append(rx)
out = {}
for w in clients:
    c, t = w["class"], w.get("title", "")
    eff = "auto"
    for name, crx, trx, nobar in rules:
        if re.fullmatch(crx, c) and (trx == "" or re.fullmatch(trx, t)):
            eff = "nobar" if nobar == "true" else "bar"
    out[c + " | " + t] = eff
print(json.dumps({"effective": out, "bad_regex": bad}, ensure_ascii=False))
