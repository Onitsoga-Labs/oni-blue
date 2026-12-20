#!/usr/bin/env python3
"""Check that everything ONI BLUE makes speaks every DMS language (.claude/rules/i18n.md).

Runs before every image build (scripts/build.sh, and CI next to check-credits.sh) and alone:
    python3 scripts/check-translations.py [repo root]
It reads the repo, not the image: the image build's context holds only build_files/.

1. Every folder named `translations` under system_files/ and installer/files/ has one
   <lang>.json per language in LANGS. Each is valid JSON in DMS's format,
   {"<context>": {"<English>": "<translation>"}}, with no empty translation, and every
   file has exactly the same keys. The context is the English itself (our apps look a
   word up as data[term][term]), and a translation keeps the English's %1, %2...
2. Every literal string the code next to it translates is a key there. The code is
   each .qml and .js file under the folder that holds `translations/`. A translated
   string is a call t("..."), tr("..."), i18n.tr("...") (our apps' OniI18n.qml),
   words.tr("...") (OniWindowButtons.qml) or trFor("<id>", "..."), where <id> is the
   plugin's id from plugin.json, or else the folder's name. Helpers' oni-tr and Python
   tr() calls aren't checked: keep their keys by hand.
   Strings the code translates from a data file at run time (i18n.tr(a.name)) are
   listed in DATA_TERMS: every value of that field must be a key too.
3. Every .desktop file we ship has Name and Comment, and every Name, GenericName,
   Comment and Keywords it has is translated into every language: Name[xx]=...
Exits 1 and lists every problem when something is missing.

    python3 scripts/check-translations.py --dms DIR
first fills in DMS's own words: a string the code translates that is in no file yet,
but that DMS translates into every language, is added with DMS's translations. DIR is
DMS's source (output/dms-src/quickshell) or the shell DMS unpacked (on a running desktop, the folder
named in $XDG_RUNTIME_DIR/dms.path).
Everything else stays yours to translate.
"""
import json
import re
import sys
from pathlib import Path

# The languages DMS ships besides English (translations/poexports/*.json in its source).
# When DMS adds or drops one, change this list (oni-update-dms skill).
LANGS = ["ar", "bg", "de", "eo", "es", "fa", "fr", "he", "hu", "id", "it", "ja", "ko", "nl",
         "pl", "pt", "ru", "sv", "tr", "uk", "vi", "zh_CN", "zh_TW"]
ROOTS = ["system_files", "installer/files"]
DESKTOP_KEYS = ["Name", "GenericName", "Comment", "Keywords"]
# Translated from data at run time: {code folder: [(JSON list in the repo, field)]}
DATA_TERMS = {
    "installer/files/usr/share/oni-blue/installer": [("branding/avatars/avatars.json", "name")],  # the account pictures
    "system_files/usr/share/oni-blue/ai-tools-app": [  # what each tool does and needs
        ("system_files/usr/share/oni-blue/ai-tools-app/facts.json", "about"),
        ("system_files/usr/share/oni-blue/ai-tools-app/facts.json", "needs")],
    "system_files/usr/share/oni-blue/security-app": [  # the firewall's default rules
        ("system_files/usr/share/oni-blue/firewall/default-rules.json", "name"),
        ("system_files/usr/share/oni-blue/firewall/default-rules.json", "about")],
}

LIT = r'"((?:[^"\\\n]|\\.)*)"'
T_CALL = re.compile(r'(?<![\w$])t\(\s*' + LIT + r'\s*\)')
# Our apps outside DMS: i18n.tr("...") (OniI18n.qml), words.tr("...") (OniWindowButtons.qml,
# linked into each app) or a plain tr("..."); never DMS's I18n.tr
APP_CALL = re.compile(r'(?:(?<![\w$.])tr|(?<![\w$])(?:i18n|words)\.tr)\(\s*' + LIT)
PLACEHOLDER = re.compile(r'%\d+')


def unquote(lit):
    # QML/JS string literal body -> the string (same escapes as JSON for what we use)
    return json.loads('"' + lit.replace("\\'", "'") + '"')


def keys_of(path, problems):
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as e:
        problems.append(f"{path}: not valid JSON ({e})")
        return None
    if not isinstance(data, dict):
        problems.append(f"{path}: must be an object of contexts")
        return None
    keys = set()
    for ctx, bucket in data.items():
        if not isinstance(bucket, dict):
            problems.append(f"{path}: context {ctx!r} must be an object")
            continue
        for term, text in bucket.items():
            if not isinstance(text, str) or not text.strip():
                problems.append(f"{path}: empty translation for {term!r}")
            elif set(PLACEHOLDER.findall(term)) != set(PLACEHOLDER.findall(text)):  # .arg() fills only what's there
                problems.append(f"{path}: the translation of {term!r} doesn't have the same %1, %2...: {text!r}")
            # Our apps, oni-tr, Python's tr() and the guide look a word up as data[term][term]
            if ctx != term:
                problems.append(f"{path}: {term!r} is under {ctx!r}; its context must be the term itself")
            keys.add((ctx, term))
    return keys


def dms_words(dms):
    """{term: {lang: text}} for every term DMS translates into all LANGS."""
    per = {}
    for lang in LANGS:
        idx = {}
        for sub in ("DCommon/translations/poexports", "translations/poexports"):
            f = Path(dms) / sub / f"{lang}.json"
            if f.is_file():
                for bucket in json.loads(f.read_text(encoding="utf-8")).values():
                    for term, text in bucket.items():
                        if text and term not in idx:
                            idx[term] = text
        per[lang] = idx
    return {t: {lang: per[lang][t] for lang in LANGS} for t in per[LANGS[0]] if all(t in per[lang] for lang in LANGS)}


def code_terms(tdir, problems):
    """[(term, file, line)] for every literal string the code next to tdir translates."""
    owner = tdir.parent
    pid = owner.name
    manifest = owner / "plugin.json"
    if manifest.is_file():
        try:
            pid = json.loads(manifest.read_text(encoding="utf-8")).get("id", pid)
        except ValueError:
            problems.append(f"{manifest}: not valid JSON")
    tr_for = re.compile(r'trFor\(\s*"' + re.escape(pid) + r'"\s*,\s*' + LIT)
    out = []
    for src in sorted(list(owner.rglob("*.qml")) + list(owner.rglob("*.js"))):
        if tdir in src.parents or src.name == "OniI18n.qml":  # the helper's own usage example
            continue
        if not src.is_file():  # a link that resolves only in the image (the installer's OniMark.qml)
            continue
        text = src.read_text(encoding="utf-8")
        for m in list(T_CALL.finditer(text)) + list(tr_for.finditer(text)) + list(APP_CALL.finditer(text)):
            out.append((unquote(m.group(1)), src, text.count("\n", 0, m.start()) + 1))
    return out


def fill_from_dms(tdir, words):
    terms = {t for t, _, _ in code_terms(tdir, [])}
    for lang in LANGS:
        f = tdir / f"{lang}.json"
        if not f.is_file():
            continue
        data = json.loads(f.read_text(encoding="utf-8"))
        have = {t for b in data.values() for t in b}
        add = sorted(t for t in terms - have if t in words)
        for t in add:
            data[t] = {t: words[t][lang]}
        if add:
            f.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
            print(f"check-translations: {f}: added DMS's words for {len(add)} string(s)")


def check_folder(tdir, problems, repo):
    owner = tdir.parent
    found = {}
    for lang in LANGS:
        f = tdir / f"{lang}.json"
        if not f.is_file():
            problems.append(f"{f}: missing")
            continue
        k = keys_of(f, problems)
        if k is not None:
            found[lang] = k
    for f in tdir.glob("*.json"):
        if f.stem not in LANGS:
            problems.append(f"{f}: not a DMS language (LANGS in {Path(__file__).name})")
    if not found:
        return
    first = next(iter(found))
    for lang, k in found.items():
        for ctx, term in sorted(found[first] - k):
            problems.append(f"{tdir}/{lang}.json: missing {term!r} (context {ctx!r})")
        for ctx, term in sorted(k - found[first]):
            problems.append(f"{tdir}/{lang}.json: extra {term!r} (context {ctx!r}), not in {first}.json")

    # Strings the code asks for must be terms in every file (any context)
    terms = {term for k in found.values() for _, term in k}
    for term, src, line in code_terms(tdir, problems):
        if term not in terms:
            problems.append(f"{src}:{line}: {term!r} is not in {tdir}/*.json")
    for data, field in DATA_TERMS.get(owner.relative_to(repo).as_posix(), []):
        try:
            items = json.loads((repo / data).read_text(encoding="utf-8"))
        except (OSError, ValueError) as e:
            problems.append(f"{data}: not readable JSON ({e})")
            continue
        for item in items:
            if item.get(field) not in terms:
                problems.append(f"{data}: {field} {item.get(field)!r} is not in {tdir}/*.json")


def check_desktop(path, problems):
    groups, group = {}, None   # {"[Desktop Entry]": {key: {lang: text}}}, actions too
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith("["):
            group = groups.setdefault(line.strip(), {})
            continue
        m = re.match(r"^([A-Za-z]+)(?:\[([^\]]+)\])?=(.*)$", line)
        if group is not None and m and m.group(1) in DESKTOP_KEYS:
            group.setdefault(m.group(1), {})[m.group(2) or ""] = m.group(3).strip()
    for name, have in groups.items():
        where = path if name == "[Desktop Entry]" else f"{path} {name}"
        for key in ("Name", "Comment") if name == "[Desktop Entry]" else ("Name",):
            if key not in have:
                problems.append(f"{where}: no {key}=")
        for key, by_lang in have.items():
            if "" not in by_lang:
                problems.append(f"{where}: {key}[..] without the English {key}=")
            for lang in LANGS:
                if not by_lang.get(lang):
                    problems.append(f"{where}: missing {key}[{lang}]=")


def main():
    args = sys.argv[1:]
    dms = None
    if "--dms" in args:
        i = args.index("--dms")
        dms = args[i + 1]
        del args[i:i + 2]
    repo = Path(args[0] if args else Path(__file__).resolve().parent.parent)
    if not (repo / "system_files").is_dir():  # a wrong path would check nothing and say OK
        print(__doc__.strip())
        return 2
    words = dms_words(dms) if dms else None
    if dms and not words:
        print(f"check-translations: no DMS translations under {dms}")
        return 1
    problems = []
    folders = desktops = 0
    for root in ROOTS:
        base = repo / root
        if not base.is_dir():
            continue
        for tdir in sorted(p for p in base.rglob("translations") if p.is_dir()):
            if words:
                fill_from_dms(tdir, words)
            check_folder(tdir, problems, repo)
            folders += 1
        for d in sorted(base.rglob("*.desktop")):
            check_desktop(d, problems)
            desktops += 1
    if problems:
        print("check-translations: every language, in the same change (.claude/rules/i18n.md):")
        for p in problems:
            print("  " + p)
        print(f"check-translations: {len(problems)} problem(s). How to fix: docs/MAINTAINING.md → Translations")
        return 1
    print(f"check-translations: OK ({folders} translation folders, {desktops} .desktop files, {len(LANGS)} languages)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
