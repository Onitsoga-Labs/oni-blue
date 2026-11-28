# Oni Color Picker

Oni Blue's color picker, as a DMS plugin. Press **Super+Shift+C** and click anywhere
on the screen. The color goes to the clipboard, and a small card shows it.

## What it does

- **Picks from the screen** with hyprpicker (zoom lens). If hyprpicker is missing, it
  uses DMS's own picker (`dms color pick`). Press Esc to cancel; nothing is copied.
- **Copies in your format**: HEX, RGB, HSL, OKLCH, HSV, CMYK, or Hyprland's
  `rgb(rrggbb)`.
- **The card** shows the color, its nearest CSS name ("Near cornflower blue") and the
  text it copied. Hover a format chip to see that format; click it to copy it. Click a
  recent color to use it again. Press the pick button to pick again. It hides after a
  few seconds and stays while the mouse is on it. After a click on it, `1`–`7` copy a
  format, `P` picks again and Esc closes it.
- **The bar pill** (a dropper with a dot of the last color): click for the full view,
  right-click to pick at once.
- **The full view** (bar popout and the Control Center page): every format with a copy
  button, a row of shades (even steps in OKLCH lightness), how readable white and black
  text are on the color (WCAG ratio), a box to type or paste a color
  (`#4f8df5`, `rgb(79 141 245)`, `hsl(…)`, `oklch(…)`, `tomato`), and the recent colors.
  Right-click a recent color to remove it.

## Settings

DMS Settings → Plugins → Oni Color Picker.

| Key | Default | What |
|-----|---------|------|
| `format` | `hex` | Copy as: `hex`, `rgb`, `hsl`, `oklch`, `hsv`, `cmyk`, `hypr` |
| `lowercaseHex` | `false` | `#4f8df5` instead of `#4F8DF5` |
| `autoCopy` | `true` | Copy right after a pick |
| `showCard` | `true` | Show the card after a pick (off: a short note) |
| `cardPosition` | `top` | `top`, `center` or `bottom` |
| `cardSeconds` | `6` | Hide the card after this many seconds (2–20) |
| `historySize` | `12` | Recent colors to keep (0–30; 0 keeps none) |
| `backend` | `auto` | `auto`, `hyprpicker` or `dms` |

Recent colors are not settings. They live in DMS's plugin state,
`~/.local/state/dms/plugins/oniColorPicker_state.json`, and change only when you pick,
use or clear a color.

## IPC

```sh
dms ipc call oni-color-picker pick          # pick from the screen (toggle does the same)
dms ipc call oni-color-picker show          # show the card for the last color
dms ipc call oni-color-picker hide
dms ipc call oni-color-picker copy rgb      # copy the last color as rgb(...)
dms ipc call oni-color-picker value oklch   # print it, don't copy
dms ipc call oni-color-picker use tomato    # make a color current and copy it
dms ipc call oni-color-picker recent        # list recent colors
```

`color-picker` (no `oni-`) is DMS's own color dialog. This plugin doesn't touch it.

## Files

- `ColorDaemon.qml`: one instance. IPC, picking, clipboard, recent colors.
- `ColorCard.qml`: the card after a pick (layer `oni-color-picker`).
- `ColorWidget.qml`: bar pill, popout and Control Center tile.
- `ColorPanel.qml`: the full view.
- `ColorSettings.qml`: the settings page.
- `ColorMath.js`: conversions, OKLCH, names, shades and contrast.

Clipboard goes through `dms cl copy`, so it needs no wl-clipboard. Nothing here is
built for one CPU, so it runs the same on x86_64 and arm64.

## Credits

Inspired by [colorPickerDms](https://github.com/bernardopg/color-picker-dms) by
bernardopg (MIT), which Oni Blue shipped before. This plugin is written from scratch;
no code was copied from it. The OKLab conversion uses the matrices published by
[Björn Ottosson](https://bottosson.github.io/posts/oklab/). Color names are the CSS
named colors. Screen picking is [hyprpicker](https://github.com/hyprwm/hyprpicker) by
the Hyprland team, or DMS's own picker.
