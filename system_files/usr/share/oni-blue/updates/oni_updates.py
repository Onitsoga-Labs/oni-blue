#!/usr/bin/python3 -I
"""Fedora's updates in What's new: which packages a new version of ONI BLUE updates, and
which of those updates Fedora marks as security fixes.

Every image carries /usr/share/oni-blue/packages.json, written at the end of its build:

    python3 -I /usr/share/oni-blue/updates/oni_updates.py write

  packages   each source package in the image and its version ({"openssl": "1:3.5.4-2.fc45"})
  security   Fedora's security advisories whose fix the image has: id, severity, day, the
             source packages and versions that fix it, CVE numbers. From Fedora's update
             metadata (dnf advisory), the same data Fedora's update system (Bodhi)
             publishes. null when it couldn't be read; the build still goes on.

On a PC, whats-new compares two of these files (the version you had and the new one, both
on disk), so it covers every build in between, and nothing is downloaded.
docs/RELEASES.md → Release notes.
"""
import json
import re
import shutil
import subprocess
import sys
import tempfile
import time

PACKAGES = "/usr/share/oni-blue/packages.json"

# Packages people know by name: shown with their versions. The rest are counted.
NAMED = {
    "kernel": "Linux kernel",
    "mesa": "Graphics drivers (Mesa)",
    "nvidia-driver": "NVIDIA driver",
    "linux-firmware": "Hardware firmware",
    "pipewire": "Sound (PipeWire)",
    "hyprland": "Hyprland",
    "dms": "DMS",
    "quickshell": "Quickshell",
    "systemd": "systemd",
}
SEVERITY = {"critical": 4, "important": 3, "moderate": 2, "low": 1}
CVE = re.compile(r"CVE-\d{4}-\d{4,}")


# --- Versions, the way rpm compares them ------------------------------------------------

def _ch(s, i):
    return s[i] if i < len(s) else ""


def rpmvercmp(a, b):
    """-1, 0 or 1, like rpm's rpmvercmp: digits and letters by segment, a number beats
    letters, ~ sorts before anything (1.0~rc1 < 1.0), ^ after the version (1.0^git1 > 1.0)."""
    if a == b:
        return 0
    i = j = 0
    alnum = lambda c: c.isascii() and c.isalnum()  # noqa: E731
    while i < len(a) or j < len(b):
        while i < len(a) and not alnum(a[i]) and a[i] not in "~^":
            i += 1
        while j < len(b) and not alnum(b[j]) and b[j] not in "~^":
            j += 1
        ca, cb = _ch(a, i), _ch(b, j)
        if ca == "~" or cb == "~":
            if ca != "~":
                return 1
            if cb != "~":
                return -1
            i, j = i + 1, j + 1
            continue
        if ca == "^" or cb == "^":
            if not ca:
                return -1
            if not cb:
                return 1
            if ca != "^":
                return 1
            if cb != "^":
                return -1
            i, j = i + 1, j + 1
            continue
        if not ca or not cb:
            break
        if ca.isdigit():
            sa = re.match(r"\d+", a[i:]).group()
            mb = re.match(r"\d+", b[j:])
            if not mb:
                return 1  # a number is newer than letters
            sb = mb.group()
            na, nb = sa.lstrip("0"), sb.lstrip("0")
            c = (len(na) > len(nb)) - (len(na) < len(nb)) or (na > nb) - (na < nb)
        else:
            sa = re.match(r"[A-Za-z]+", a[i:]).group()
            mb = re.match(r"[A-Za-z]+", b[j:])
            if not mb:
                return -1
            sb = mb.group()
            c = (sa > sb) - (sa < sb)
        if c:
            return c
        i, j = i + len(sa), j + len(sb)
    if i >= len(a) and j >= len(b):
        return 0
    return -1 if i >= len(a) else 1


def split_evr(evr):
    epoch, _, vr = evr.rpartition(":") if ":" in evr else ("0", "", evr)
    version, _, release = vr.rpartition("-") if "-" in vr else (vr, "", "")
    return int(epoch or 0), version, release


def evrcmp(a, b):
    ea, va, ra = split_evr(a)
    eb, vb, rb = split_evr(b)
    if ea != eb:
        return (ea > eb) - (ea < eb)
    return rpmvercmp(va, vb) or rpmvercmp(ra, rb)


def shown(evr, other=None):
    """A version for people: no epoch, and the release (minus .fc45) only when the
    version alone doesn't tell the two apart."""
    _, v, r = split_evr(evr)
    if other is not None and split_evr(other)[1] == v and r:
        return f"{v}-{re.sub(r'\.fc\d+.*$', '', r)}"
    return v


# --- At build time ----------------------------------------------------------------------

def _nevra(s):
    """name and epoch:version-release of "bind-32:9.18-12.fc45.src" (the arch dropped)."""
    s = s.rsplit(".", 1)[0]
    name, v, r = s.rsplit("-", 2)
    return name, f"{v}-{r}"


def installed():
    """{source package: its version} and {binary package: source package}."""
    out = subprocess.run(["rpm", "-qa", "--qf", "%{NAME}\t%{SOURCERPM}\t%{EPOCHNUM}\n"],
                         check=True, capture_output=True, text=True).stdout
    sources, binaries = {}, {}
    for line in out.splitlines():
        name, src, epoch = line.split("\t")
        if not src.endswith(".src.rpm"):  # gpg-pubkey
            continue
        sname, v, r = src[:-len(".src.rpm")].rsplit("-", 2)
        evr = (f"{epoch}:" if epoch != "0" else "") + f"{v}-{r}"
        binaries[name] = sname
        if sname not in sources or evrcmp(evr, sources[sname]) > 0:
            sources[sname] = evr
    return sources, binaries


def advisories(sources, binaries):
    """Fedora's security advisories this image has the fix for, or None when dnf couldn't
    read Fedora's update metadata."""
    # Fedora's metadata goes to a folder of its own, removed after: not into the image
    cache = tempfile.mkdtemp(prefix="oni-advisories-")
    try:
        p = subprocess.run(["dnf5", "-q", f"--setopt=cachedir={cache}", f"--setopt=system_cachedir={cache}",
                            "advisory", "info", "--installed", "--security", "--json"],
                           capture_output=True, text=True, timeout=600)
        data = json.loads(p.stdout) if p.returncode == 0 else None
        if data is None:
            print(p.stderr[-2000:], file=sys.stderr)
    except (OSError, ValueError, subprocess.TimeoutExpired):
        data = None
    finally:
        shutil.rmtree(cache, ignore_errors=True)
    if not isinstance(data, list):
        return None
    out = []
    for a in data:
        pkgs = [p for p in (a.get("collections") or {}).get("packages") or [] if isinstance(p, str)]
        srcs = [p for p in pkgs if p.endswith(".src")]
        fixes = {}
        # By source package; an advisory that lists none, by its binaries' source
        for p in srcs or pkgs:
            try:
                name, evr = _nevra(p)
            except ValueError:
                continue
            if srcs:
                if name in sources:
                    fixes[name] = evr
            elif name in binaries:
                fixes.setdefault(binaries[name], evr)
        if not fixes:
            continue
        cves = sorted({c for ref in a.get("references") or [] for c in CVE.findall(
            f"{ref.get('Id', '')} {ref.get('Title', '')}")})
        issued = a.get("Issued")
        out.append({
            "id": str(a.get("Name", "")),
            "severity": str(a.get("Severity") or "").lower(),
            "day": time.strftime("%Y-%m-%d", time.gmtime(issued)) if isinstance(issued, int) else "",
            "fixes": fixes,
            "cves": cves,
        })
    return sorted(out, key=lambda a: a["id"])


def write(path=PACKAGES):
    sources, binaries = installed()
    security = advisories(sources, binaries)
    if security is None:
        # GitHub shows this line as a warning on the build
        print("::warning::packages.json: Fedora's security advisories didn't load; "
              "What's new lists this build's updates without security fixes")
    with open(path, "w", encoding="utf-8") as f:
        json.dump({"version": 1, "packages": sources, "security": security}, f,
                  ensure_ascii=False, separators=(",", ":"), sort_keys=True)
    print(f"packages.json: {len(sources)} source packages, "
          f"{'no' if security is None else len(security)} security advisories")


# --- On the PC --------------------------------------------------------------------------

def read(path):
    """The file's packages and advisories, or None (an image from before it existed)."""
    try:
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
    except (OSError, ValueError):
        return None
    if not isinstance(data, dict) or not isinstance(data.get("packages"), dict) or not data["packages"]:
        return None
    sec = data.get("security")
    return {"packages": {k: v for k, v in data["packages"].items() if isinstance(v, str)},
            "security": [a for a in sec if isinstance(a, dict) and isinstance(a.get("fixes"), dict)]
            if isinstance(sec, list) else None}


def changes(old, new):
    """What `new` updates over `old` (both from read()): the security fixes it brings,
    by package, worst first, and every updated or added package. Downgrades and removed
    packages aren't updates and stay out."""
    if not old or not new:
        return None
    po, pn = old["packages"], new["packages"]
    updated, added = {}, {}
    for name, evr in pn.items():
        if name not in po:
            added[name] = evr
        elif evrcmp(evr, po[name]) > 0:
            updated[name] = evr
    fixes = {}
    for a in new["security"] or []:
        for name, evr in a["fixes"].items():
            # A fix this update brings: newer than what the PC had, not newer than what it gets
            if name in updated and evrcmp(evr, po[name]) > 0 and evrcmp(evr, pn[name]) <= 0:
                f = fixes.setdefault(name, {"name": name, "advisories": [], "severity": "", "cves": set()})
                f["advisories"].append(a.get("id", ""))
                if SEVERITY.get(a.get("severity", ""), 0) > SEVERITY.get(f["severity"], 0):
                    f["severity"] = a.get("severity", "")
                f["cves"].update(c for c in a.get("cves") or [] if isinstance(c, str))
    security = sorted(fixes.values(), key=lambda f: (-SEVERITY.get(f["severity"], 0), f["name"]))
    for f in security:
        f["cves"] = sorted(f["cves"])
    return {
        "security": security,
        "security_known": new["security"] is not None,
        "updated": [{"name": n, "from": po[n], "to": pn[n]} for n in sorted(updated)],
        "added": [{"name": n, "to": pn[n]} for n in sorted(added)],
    }


def label(name, tr):
    return tr(NAMED[name]) if name in NAMED else name


def render(ch, tr):
    """The lines What's new shows for changes(): security fixes, then the packages people
    know by name, then how many others. [] when nothing changed."""
    if not ch:
        return []
    lines = []
    # Packages one fix covers together (CUPS and its filters) share a line
    groups = {}
    for f in ch["security"]:
        groups.setdefault(tuple(sorted(f["advisories"])), []).append(f)
    for fs in groups.values():
        f = fs[0]
        names = ", ".join(label(g["name"], tr) for g in fs)
        n = len(f["advisories"])
        sev = tr(f["severity"]) if f["severity"] in SEVERITY else ""
        if n == 1:
            text = tr("%1: a security fix (%2)", names, sev) if sev else tr("%1: a security fix", names)
        else:
            text = tr("%1: %2 security fixes (%3)", names, n, sev) if sev else tr("%1: %2 security fixes", names, n)
        if f["cves"]:
            more = len(f["cves"]) - 3
            text += " · " + ", ".join(f["cves"][:3]) + (f" +{more}" if more > 0 else "")
        lines.append({"text": text, "kind": "security"})
    told = {f["name"] for f in ch["security"]}
    for u in ch["updated"]:
        if u["name"] in NAMED:
            lines.append({"text": f"{label(u['name'], tr)} {shown(u['from'], u['to'])} → {shown(u['to'], u['from'])}",
                          "kind": "package"})
            told.add(u["name"])
    for a in ch["added"]:
        if a["name"] in NAMED:
            lines.append({"text": tr("%1 %2 added", label(a["name"], tr), shown(a["to"])), "kind": "package"})
            told.add(a["name"])
    rest = len([u for u in ch["updated"] + ch["added"] if u["name"] not in told])
    if rest:
        if lines:
            text = tr("1 other package updated") if rest == 1 else tr("%1 other packages updated", rest)
        else:
            text = tr("1 package updated") if rest == 1 else tr("%1 packages updated", rest)
        lines.append({"text": text, "kind": "count"})
    return lines


def security_line(ch, tr):
    """One line for a notification: which packages got security fixes, or ""."""
    if not ch or not ch["security"]:
        return ""
    names = [label(f["name"], tr) for f in ch["security"]]
    text = ", ".join(names[:3])
    if len(names) > 3:
        text += " " + tr("and %1 more", len(names) - 3)
    return tr("Security fixes: %1", text)


if __name__ == "__main__":
    if sys.argv[1:2] == ["write"]:
        write(sys.argv[2] if len(sys.argv) > 2 else PACKAGES)
    else:
        print(__doc__)
        sys.exit(2)
