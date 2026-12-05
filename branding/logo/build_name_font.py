#!/usr/bin/env python3
"""The name's font: Outfit at ExtraBold (800), the wordmark's face, as a fixed font.

Qt's rich text (the installer's sentences) can't pick a weight of a variable font, so
this cuts one out under its own family name, "Outfit Name". The installer and the
website both use it for ONI BLUE. Needs fontTools; Outfit is OFL.
Usage: python3 branding/logo/build_name_font.py
"""
import os

from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, '../../system_files/usr/share/fonts/oni-blue-brand')

font = instantiateVariableFont(TTFont(os.path.join(FONTS, 'Outfit.ttf')), {'wght': 800})
names = {1: 'Outfit Name', 2: 'Regular', 3: 'Outfit Name 800', 4: 'Outfit Name', 6: 'OutfitName-Regular', 16: 'Outfit Name', 17: 'Regular'}
table = font['name']
table.names = [n for n in table.names if n.nameID not in names]
for key, value in names.items():
    table.setName(value, key, 3, 1, 0x409)
font['OS/2'].usWeightClass = 400
font['head'].macStyle = 0
font['OS/2'].fsSelection = (font['OS/2'].fsSelection & ~0x21) | 0x40
font.recalcTimestamp = False
font.save(os.path.join(FONTS, 'OutfitName.ttf'))
print('OutfitName.ttf')
