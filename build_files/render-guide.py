#!/usr/bin/env python3
"""Turn docs/GUIDE.md into an offline web page for the "Welcome to Oni Blue" launcher entry.

Usage: render-guide.py <GUIDE.md> <out.html>
Runs in a throwaway builder stage (needs python3-markdown). Links to other repo
docs point at GitHub, since only the guide ships in the image.
"""
import re
import sys

import markdown

REPO = "https://github.com/Onitsoga-Labs/oni-blue/blob/main/docs/"

src, out = sys.argv[1], sys.argv[2]
text = open(src, encoding="utf-8").read()
# Relative links to other docs (FEATURES.md#x) go to GitHub.
text = re.sub(r"\]\((?!https?:|#)([^)]+\.md(?:#[^)]*)?)\)", lambda m: f"]({REPO}{m.group(1)})", text)
body = markdown.markdown(text, extensions=["tables", "fenced_code", "sane_lists"])

# Brand palette (branding/BRAND.md): Yoru night, Ai indigo, Washi cream, Onibi blue.
page = f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Welcome to Oni Blue</title>
<link rel="icon" href="/usr/share/oni-blue/branding/oni-blue-app-icon.svg">
<style>
  :root {{ --bg:#0A1020; --panel:#121D36; --text:#F3ECE0; --muted:#B9B2A6; --accent:#4F8DF5; --line:#25314F; }}
  @media (prefers-color-scheme: light) {{
    :root {{ --bg:#F3ECE0; --panel:#E8E0D2; --text:#0A1020; --muted:#4A5468; --accent:#2F5EA8; --line:#D2C8B8; }}
  }}
  * {{ box-sizing: border-box; }}
  body {{ margin:0; background:var(--bg); color:var(--text);
         font: 17px/1.6 "Plus Jakarta Sans", Inter, system-ui, sans-serif; }}
  main {{ max-width: 860px; margin: 0 auto; padding: 48px 28px 96px; }}
  header {{ display:flex; align-items:center; gap:18px; margin-bottom: 8px; }}
  header img {{ width:64px; height:64px; }}
  h1 {{ font-size: 2.2rem; margin: 0; letter-spacing: -0.01em; }}
  h2 {{ font-size: 1.45rem; margin-top: 2.6rem; padding-top: 1.2rem; border-top: 1px solid var(--line); }}
  h3 {{ font-size: 1.12rem; margin-top: 1.8rem; color: var(--accent); }}
  a {{ color: var(--accent); }}
  code {{ background: var(--panel); padding: 0.1em 0.4em; border-radius: 6px; font-size: 0.92em;
         font-family: "JetBrains Mono", "Fira Code", monospace; }}
  table {{ width:100%; border-collapse: collapse; margin: 1rem 0; font-size: 0.95rem; }}
  th, td {{ text-align:left; padding: 9px 12px; border-bottom: 1px solid var(--line); vertical-align: top; }}
  th {{ color: var(--muted); font-weight: 600; }}
  tr:hover td {{ background: var(--panel); }}
  hr {{ display:none; }}
  ul, ol {{ padding-left: 1.3rem; }}
  li {{ margin: 0.25rem 0; }}
  strong {{ color: var(--text); }}
</style>
</head>
<body>
<main>
<header><img src="/usr/share/oni-blue/branding/oni-blue-app-icon.svg" alt=""></header>
{body}
</main>
</body>
</html>
"""
with open(out, "w", encoding="utf-8") as f:
    f.write(page)
print("wrote", out)
