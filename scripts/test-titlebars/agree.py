import json, sys
tab = json.load(open(sys.argv[1])); eff = json.load(open(sys.argv[2]))["effective"]
clients = json.load(open(sys.argv[3]))
bad = 0
for w in clients:
    c, t = w["class"], w["title"]
    key = c + "\t" + t if c == "org.quickshell" else c
    r = next((x["result"] for x in tab["windows"] if x["key"] == key), None)
    e = eff[c + " | " + t]
    if r != e:
        print(f"    mismatch: {c} | {t}: tab says {r}, rules give {e}"); bad = 1
sys.exit(bad)
