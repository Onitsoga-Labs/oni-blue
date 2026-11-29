#!/usr/bin/env python3
"""Render the Oni Blue boot menu theme (GRUB gfxmenu).

Usage: render-grub-theme.py <mark-on-dark.svg> <wordmark-text-centered-on-dark.svg> <fonts dir> <out dir>

Writes into <out dir> (installed as /usr/share/oni-blue/grub):
  theme.txt          the layout: mark, words, menu, countdown line, key hint
  theme.cfg          GRUB script that loads the fonts and turns the theme on;
                     sourced with $oni_theme set to this folder
  background.png     night, with the soft circle of the installer wizard
  mark.png, words.png
  select_*.png       the chosen entry: an Onibi-blue rounded box (9 pieces)
  *.pf2              Inter, cut down to the characters the menu uses
The USB stick's menu (installer/theme-iso.sh) and installed systems' menu
(menu.cfg, beside these files) both use it. Needs rsvg-convert and grub2-mkfont.
"""
import os
import struct
import subprocess
import sys

mark_svg, words_svg, fonts, out = sys.argv[1:5]
os.makedirs(out, exist_ok=True)

NIGHT, CREAM, BLUE = "#0A1020", "#F3ECE0", "#4F8DF5"   # branding/BRAND.md
MUTED, GLOW, TRACK = "#8B93A7", "#101A33", "#1A2440"

MENU_W = 520      # menu width, px
ITEM_H = 40       # an entry's text row; the box adds PAD on every side
PAD = 12          # = the box's corner radius
SPACING = PAD + 2
ROWS = 3          # entries visible before it scrolls (USB: 2, installed: 2-3)


def svg_png(name, w, h, body):
    path = os.path.join(out, name + ".svg")
    with open(path, "w") as f:
        f.write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}">{body}</svg>')
    subprocess.run(["rsvg-convert", "-w", str(w), "-h", str(h), "-o", os.path.join(out, name + ".png"), path], check=True)
    os.remove(path)


def png_size(path):
    with open(path, "rb") as f:
        head = f.read(24)
    return struct.unpack(">II", head[16:24])


# --- Pictures ---------------------------------------------------------------------
svg_png("background", 1920, 1080,
        f'<rect width="1920" height="1080" fill="{NIGHT}"/><circle cx="1830" cy="-60" r="760" fill="{GLOW}"/>')
MARK = 112
subprocess.run(["rsvg-convert", "-w", str(MARK), "-h", str(MARK), "-o", os.path.join(out, "mark.png"), mark_svg], check=True)
subprocess.run(["rsvg-convert", "-h", "40", "-o", os.path.join(out, "words.png"), words_svg], check=True)
words_w, words_h = png_size(os.path.join(out, "words.png"))

# The chosen entry's box, in nine pieces: corners (rounded), edges and middle
r = PAD
quarter = {  # the corner's circle centre, inside a PAD x PAD piece
    "nw": (r, r), "ne": (0, r), "sw": (r, 0), "se": (0, 0),
}
for k, (cx, cy) in quarter.items():
    svg_png(f"select_{k}", r, r, f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="{BLUE}"/>')
for k, (w, h) in {"n": (8, r), "s": (8, r), "w": (r, 8), "e": (r, 8), "c": (8, 8)}.items():
    svg_png(f"select_{k}", w, h, f'<rect width="{w}" height="{h}" fill="{BLUE}"/>')

# --- Fonts: only the characters the menu shows, so each file stays small ------------
RANGES = ["0x20-0x7E", "0xA0-0x17F", "0x2010-0x2027", "0x2190-0x2193"]
font_names = {}
for key, ttf, size in [("item", "Inter-Medium.ttf", 22), ("chosen", "Inter-SemiBold.ttf", 22),
                       ("hint", "Inter-Regular.ttf", 16)]:
    dest = os.path.join(out, f"{key}.pf2")
    # Its own family name: GRUB calls every Inter file "Inter Regular", so two
    # weights at one size would clash
    cmd = ["grub2-mkfont", "-n", f"Oni {key}", "-s", str(size), "-o", dest]
    for rg in RANGES:
        cmd += ["-r", rg]
    subprocess.run(cmd + [os.path.join(fonts, ttf)], check=True, stderr=subprocess.DEVNULL)
    # The name the theme asks for is stored in the file's NAME section
    data = open(dest, "rb").read()
    i = data.index(b"NAME") + 8
    font_names[key] = data[i:data.index(b"\0", i)].decode()

# --- Layout -------------------------------------------------------------------------
top = "24%"
menu_y = MARK + 100   # GRUB takes one offset after a percentage: fold the sums
menu_top = f"{top}+{menu_y}"
menu_h = ROWS * (ITEM_H + SPACING)
theme = f"""# Oni Blue boot menu. Made by build_files/render-grub-theme.py; edit that, not this.
title-text: ""
desktop-color: "{NIGHT}"
desktop-image: "background.png"
desktop-image-scale-method: "stretch"
terminal-font: "{font_names['hint']}"

+ image {{
  left = 50%-{MARK // 2}
  top = {top}
  width = {MARK}
  height = {MARK}
  file = "mark.png"
}}
+ image {{
  left = 50%-{words_w // 2}
  top = {top}+{MARK + 20}
  width = {words_w}
  height = {words_h}
  file = "words.png"
}}
+ boot_menu {{
  left = 50%-{MENU_W // 2}
  top = {menu_top}
  width = {MENU_W}
  height = {menu_h}
  item_font = "{font_names['item']}"
  selected_item_font = "{font_names['chosen']}"
  item_color = "{CREAM}"
  selected_item_color = "{NIGHT}"
  item_height = {ITEM_H}
  item_padding = {PAD + 20}
  item_spacing = {SPACING}
  icon_width = 0
  icon_height = 0
  item_icon_space = 0
  selected_item_pixmap_style = "select_*.png"
  scrollbar = false
}}
+ progress_bar {{
  id = "__timeout__"
  left = 50%-{MENU_W // 2 - PAD}
  top = {top}+{menu_y + menu_h + 8}
  width = {MENU_W - 2 * PAD}
  height = 3
  show_text = false
  fg_color = "{BLUE}"
  bg_color = "{TRACK}"
  border_color = "{TRACK}"
}}
+ label {{
  left = 0
  top = 100%-64
  width = 100%
  height = 24
  align = "center"
  font = "{font_names['hint']}"
  color = "{MUTED}"
  text = "↑ ↓  choose      ·      Enter  start"
}}
"""
open(os.path.join(out, "theme.txt"), "w").write(theme)

cfg = """# Turn on the Oni Blue boot menu theme. Set $oni_theme to this folder first.
# Made by build_files/render-grub-theme.py.
insmod gfxterm
insmod gfxmenu
insmod png
loadfont $oni_theme/item.pf2
loadfont $oni_theme/chosen.pf2
loadfont $oni_theme/hint.pf2
set gfxmode=auto
terminal_output gfxterm
# GRUB's own text window: night, not black
background_color "#0A1020"
set theme=$oni_theme/theme.txt
export theme
"""
open(os.path.join(out, "theme.cfg"), "w").write(cfg)

total = sum(os.path.getsize(os.path.join(out, f)) for f in os.listdir(out))
print(f"boot menu theme: {len(os.listdir(out))} files, {total // 1024} KB, fonts {font_names}")
