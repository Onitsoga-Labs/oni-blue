# Oni Blue brand guide

This is the single reference for the Oni Blue mark, its versions, colors, type and voice. If you only need a file, start with [Which file do I use?](#which-file-do-i-use). Every image here is built from the real logo files in [`logo/`](logo/).

> **Burns cool. Never goes out.**

---

## Which file do I use?

| You're making… | Use | Why |
| --- | --- | --- |
| A README header, website hero or slide on a dark background | [`oni-blue-mark-on-dark.svg`](logo/oni-blue-mark-on-dark.svg) | The main version. Full color, cream ring. |
| Something on a light background (docs, print, light-mode web) | [`oni-blue-mark-on-light.svg`](logo/oni-blue-mark-on-light.svg) | Same mark with a navy ring. |
| A site that follows the visitor's dark or light mode | Both of the above in a `<picture>` | See [Dark and light mode on the web](#dark-and-light-mode-on-the-web). |
| App launcher, dock, installer window, GitHub avatar | [`oni-blue-app-icon.svg`](logo/oni-blue-app-icon.svg) | Brings its own night tile, so it works on any ground. 48 px and up. |
| Favicon, 16–32 px app icon sizes | [`oni-blue-app-icon-small.svg`](logo/oni-blue-app-icon-small.svg) | Simplified so it survives at tiny sizes. |
| Tray, panel, launcher button or other small icon that the theme recolors | [`oni-blue-comets-white.svg`](logo/oni-blue-comets-white.svg) or [`-black`](logo/oni-blue-comets-black.svg) | The knockout's comets and open center, no ring or dots, so the fire keeps its detail at bar size. One color, so the theme can tint it. Made by `build_comets.py`. The Oni Blue desktop uses these, not the small marks (owner's call, 2026-11-27). |
| One-color print, sticker, stamp, laser engraving | [`oni-blue-mark-black.svg`](logo/oni-blue-mark-black.svg) or [`-white`](logo/oni-blue-mark-white.svg) | The knockouts. The fire's middle band is cut out, so the background shows through. |
| Over a photo or video | [`oni-blue-mark-white.svg`](logo/oni-blue-mark-white.svg) | Only on a dark, calm area of the image. See [Grounds](#grounds). |
| On a solid Onibi blue background | [`oni-blue-mark-black.svg`](logo/oni-blue-mark-black.svg) | Full color sinks into blue. Black or navy only. |
| Embroidery, or anything under 20 mm wide | The `oni-blue-small-*` files | The fire's thin bands can't be stitched or printed that small. |

When in doubt, use **mark on dark** on a Yoru night background. That's the version the brand is built around.

---

## The idea

**Onibi** (鬼火, "oni fire") are blue spirit flames from Japanese folklore. They float over the hills at night, they're cold to the touch, and they never go out. Oni Blue borrows that light and leaves the demon out of it. "Oni" is simply the first word of Onitsoga, so the name means "the Onitsoga one". Blue is the flame, the cleanest kind of fire, and a nod to the Universal Blue family the OS grew from.

The line, *Burns cool. Never goes out.*, carries the whole ethos:

- **Burns cool:** fast and light, low memory, a quiet machine.
- **Never goes out:** updates can't break your computer, there's always a version to roll back to, and problems fix themselves.

### The mark is the Onitsoga badge set in motion

The Onitsoga Labs badge is a ring with four points around an atom. Oni Blue keeps the ring and the four points so people recognize the family at a glance. It replaces the atom with what makes this OS different: three comets of blue fire circling an open center.

![Anatomy of the mark](logo/guide/anatomy.svg)

| Part | What it is | What it means (loosely) |
| --- | --- | --- |
| **Ring** | The Onitsoga ring, broken into four even arcs with round ends. The gaps sit on the diagonals, so it doesn't read as a life ring | The family. This is the part people know before they can read anything. |
| **Four dots** | Round dots in the ring's four gaps, on the diagonals | Four of the promises: easy, stable, fast, secure. |
| **Three comets** | Banded blue fireballs moving clockwise | The three versions an atomic system keeps: **now** (the one you're running, at the top), **next** (trailing behind: the update that's waiting) and **before** (ahead: the one you can roll back to). Motion also stands for modern and AI-forward. |
| **Banded fire** | Each comet has three flat bands: deep, blue and a pale core | Onibi. A cool flame drawn with solid shapes only. |
| **Open center** | A double ring with nothing inside | Your files. Updates move around them and never touch them. |

The meanings are a story to tell, not a promise printed on the box. Use them when they help explain the OS, and don't force them.

---

## The versions

![Every version of the mark](logo/guide/versions.svg)

| File | What it is | Use it when | Don't use it |
| --- | --- | --- | --- |
| `oni-blue-mark-on-dark.svg` | Full color: cream ring, blue fire. Transparent background | Dark grounds, 48 px and up. The default | On light or blue grounds |
| `oni-blue-mark-on-light.svg` | Full color: navy ring, blue fire. Transparent background | Light grounds, 48 px and up | On dark grounds |
| `oni-blue-mark-white.svg` | One color, white, middle fire band cut out | Black or dark grounds, dark photos, one-color print on dark stock | Below 48 px or 20 mm. On mid-tone or light grounds |
| `oni-blue-mark-black.svg` | One color, black, middle fire band cut out | White, light or Onibi blue grounds, one-color print, engraving, stamps | Below 48 px or 20 mm. On dark grounds |
| `oni-blue-app-icon.svg` | The full mark on a rounded Ai indigo tile | App launchers, docks, installers, avatars. 48 px and up | Inline in text, where the tile looks like a button |
| `oni-blue-small-on-dark.svg` | **Small mark**: solid comets, single center ring, no dots | Dark grounds, 16–40 px | Above 48 px (use the full mark) |
| `oni-blue-small-on-light.svg` | Small mark with a navy ring | Light grounds, 16–40 px | Above 48 px |
| `oni-blue-small-white.svg` / `-black.svg` | Small mark in one color | Tray and panel icons, favicons in one color, embroidery, tiny print | Anywhere the full mark fits |
| `oni-blue-app-icon-small.svg` | Small mark on the tile | Favicon, 16–32 px app icon sizes | 48 px and up |

### Why there's a small mark

At small sizes, detail turns into noise. The full mark has three bands in each comet, a double ring in the middle and small dots. Below about 40 px those blur into gray. The small mark keeps the silhouette and drops the detail: each comet is one solid shape, the center is one ring, and the dots are left out, so the gaps are plain. It's the same logo, drawn for the size it's seen at.

The renders below are real pixels at 16, 24, 32, 48 and 64 px, enlarged four times so you can see them.

**Full mark.** Top to bottom: app icon, on dark, on light, white knockout, black knockout.

![Full mark at 16 to 64 px](logo/guide/sizes-full.png)

**Small mark**, in the same order.

![Small mark at 16 to 64 px](logo/guide/sizes-small.png)

---

## Sizes

| Version | Smallest on screen | Smallest in print | Notes |
| --- | --- | --- | --- |
| Full color mark and app icon | 48 px (32 px if nothing else fits) | 15 mm wide | At 32 px it still reads as a blue ring, but the center blurs |
| Knockouts (white and black) | 48 px | 20 mm wide | The cut-out band is the thinnest part, so it goes first |
| Small mark | 16 px | 6 mm wide | Built for this |
| Embroidery and engraving | — | Knockout from 60 mm, small mark below | Stitches can't hold a line thinner than about 1 mm |

**Switch to the small mark below 48 px.** Pick the smaller one rather than squeezing in the bigger one.

### Linux app icon sizes

Ship the icon into the hicolor theme like this:

| Size | Source |
| --- | --- |
| `scalable/apps/` | `oni-blue-app-icon.svg` |
| 16, 22, 24, 32 | `oni-blue-app-icon-small.svg` rendered at that size |
| 48, 64, 96, 128, 256, 512 | `oni-blue-app-icon.svg` rendered at that size |
| `symbolic/apps/…-symbolic.svg` | `oni-blue-small-black.svg` (the theme recolors it) |

---

## Clear space

![Clear space around the mark](logo/guide/clear-space.svg)

**X** is one eighth of the mark's width, about one and a half times the ring's thickness. Leave at least X of empty space on every side: no text, no edges and no other logos. Next to the wordmark, the gap between mark and words is also X. More space is always fine.

---

## Grounds

![Which version goes on which background](logo/guide/grounds.svg)

| Background | Use | Contrast of the ring |
| --- | --- | --- |
| **Yoru night** `#0A1020` | Mark on dark. **The best pairing** | 16.1 : 1 |
| **Ai indigo** `#121D36` | Mark on dark | 14.3 : 1 |
| **Washi cream** `#F3ECE0` | Mark on light | 14.6 : 1 |
| **White** | Mark on light | 17.2 : 1 |
| **Onibi blue** `#4F8DF5` | Black knockout only. Navy (`#0A1020`) also works | 5.8 : 1. Cream on blue is only 2.8 : 1, so never use white or full color here |
| **Black** | White knockout, or mark on dark | 21 : 1 |
| **Photos and video** | White knockout on a dark, calm area. Add a Yoru overlay if the image is busy | Check it by eye. If you have to squint, darken it |
| **Mid-tones and other brand colors** | Avoid. If you must, use whichever knockout has more contrast | Aim for 4.5 : 1 or better |

On light grounds, the pale core band almost disappears against cream (1.0 : 1). That's expected. The deep outer band (4.9 : 1) draws each comet's shape, so the fire still reads.

### Dark and light mode on the web

The mark files have transparent backgrounds, so on a page that follows the visitor's theme, swap them with `<picture>`. This also works in GitHub READMEs:

```html
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="branding/logo/oni-blue-mark-on-dark.svg">
  <img src="branding/logo/oni-blue-mark-on-light.svg" alt="Oni Blue" width="160" height="160">
</picture>
```

For a favicon, use `oni-blue-app-icon-small.svg`. Its own tile keeps it readable in both light and dark browser tabs.

---

## Color

![The palette](logo/guide/palette.svg)

The palette is a night sky with one bright flame. Keep any layout to roughly **70 % night, 20 % indigo and cream, and 10 % or less blue**. The fire only feels special because it's rare.

| Name | Hex | Role |
| --- | --- | --- |
| Yoru · Night | `#0A1020` | Main background: boot, login, website |
| Ai · Indigo | `#121D36` | Panels, cards, the app icon tile |
| Kiri · Mist | `#8E9DBF` | Secondary text (7.0 : 1 on night) |
| Washi · Cream | `#F3ECE0` | The ring on dark, headings. Shared with Onitsoga |
| Sumi · Ink navy | `#0F1B31` | The ring on light grounds |
| Ao · Deep fire | `#2B5FD0` | The outer band of each comet |
| Onibi · Fire | `#4F8DF5` | The middle band. **The one accent color** |
| Shin · Core | `#E4EEFF` | The inner band of each comet |

The rules:

- **Flat colors only.** No gradients, glows, drop shadows or transparency on the mark. The fire is made of solid bands so it works in print, on screens and in one color.
- **One accent.** Onibi blue is Oni Blue's color. Amber belongs to Onitsoga Labs and gold to Onitsoga Digital, so don't bring them in.
- **The fire is the only colored part of the mark.** The ring, dots and center are always cream, navy, white or black.

### Colors on the desktop

The desktop's colors come from the wallpaper through DankMaterialShell, and that stays. The brand gets onto the desktop through the default wallpapers, which are painted in this palette, so a fresh install comes out blue. The fixed palette applies only to places that come before or outside the shell: the boot screen, login screen, installer, README and website.

---

## Type

| Face | Job | Weights |
| --- | --- | --- |
| **Outfit** | Wordmark and headings | 700–800 |
| **Plus Jakarta Sans** | Body text and UI. The same face onitsoga.com uses | 400–600 |
| **JetBrains Mono** | Terminal and code. Already the Ghostty default | 400 |
| **Shippori Mincho** | The seal only: the two characters 鬼火 | 800 |

The wordmark is **ONI BLUE** in Outfit 800, all caps, with the edition between two dots underneath: **• DX •**. This follows the Onitsoga badge's name-and-tag layout.

How the tag lines up depends on where the words sit (owner's rule, 2026-11-28):

- **Beside the mark** (horizontal lockup, boot splash): **• DX •** starts flush left under ONI BLUE.
- **Under the mark** (boot menu, welcome guide, any stacked layout): **• DX •** is centered under ONI BLUE, on the mark's axis. Use `wordmark/oni-blue-wordmark-dx-text-centered-on-dark.svg`.

---

## Motion

The mark has a full motion system, explored in the [Oni Blue Motion](https://claude.ai/artifact/3NCMw7ESTeKhPsdKigRVXe) page (private). That page plays every scenario, draws its speed curve and has a playground for the timing. The rules and numbers are below.

### Principles

- **The fire moves, the frame frames.** Only the comets move all the time. The ring, dots and center move only to enter, exit or react, never just to stay busy.
- **Dots fade, never flash.** A dot changes color with a fast fade (0.12 s) between the ring color and lit blue, and it grows by a quarter as it lights. The in-between colors are solid mixes, not transparency. In one-color versions a dot lights only by growing.
- **Clockwise, always.** "Next" trails "now" because it's on its way in. Rollback is the one deliberate exception.
- **Speed lives in the tails.** As the comets speed up, their tails stretch (up to about 38 % longer). At full speed they nearly close into a ring of fire. No motion blur, no fading, no transparency: every frame is still flat solid shapes.
- **Land with "now" on top.** Anything that stops ends with a comet at 12 o'clock, so the resting mark always matches the logo. Speed curves are scaled slightly so the total turn is a multiple of 120°.
- **Ease in, ease out.** Nothing starts or stops instantly. The only bounce is a small settle (about 5°) when the comets land.
- **Reduced motion.** If the system asks for less motion, show the still mark and switch states without spinning.

### Scenarios

| Scenario | Where | Length | What moves | How |
| --- | --- | --- | --- | --- |
| **Cycle** | Spinners, anything working when you can't tell how long it will take | 1.4 s per turn, loops | Rotation, tails | A steady, constant-speed turn. The one people will see most. |
| **Drift** | Login and lock screens, About page, website hero | 24 s per turn, loops | Rotation, tails, center | Speed swells and eases by about a third, three times per turn. The center breathes about 4 %. |
| **AI thinking** | The built-in assistant listening or thinking | 3.6 s per turn, loops | Rotation, tails, orbit, center | A breathing loop: the comets swing out about 7 % and back three times per turn, speed surging with them, while the center thins and thickens. Never confused with a plain spinner. |
| **Progress** | Anything with a real percentage: downloads, installer copying, backups | As long as the task, then the finish | Ring, dots, rotation, tails, center | The ring is the progress bar. It fills clockwise from the top-left gap, and each dot fades lit as its quarter completes. The comets cycle meanwhile, and 100 % ends with the spin-up finish. |
| **Spin-up finish** | Install complete, update ready, end of boot | About 4.5 s, once | Rotation, tails, dots, center | Cruise, ramp up to 5× in 0.7 s, hold 0.2 s, brake over 1.5 s with a long ease out, land with "now" on top and settle. The dots thump bigger and fade lit, and the center pulses once. |
| **Boot** | Boot screen (Plymouth), installer start | Builds in about 2 s, cruises as long as boot takes, then the finish | Center, dots, ring, orbit, rotation, tails | Built from the middle out: the center opens, the four dots fly out of it to their places one after another, the ring draws in around them, the dots fade lit in turn (clockwise from top right), and the comets fly out and spin up. At about 2.9 s the spinning mark slides left over 0.8 s and **ONI BLUE • DX •** fades in beside it, forming the horizontal lockup (skipped on screens too narrow for it). When the system is ready: the spin-up finish. |
| **Unlock** | Lock or login screen to desktop | About 1.7 s, once | Rotation, tails, dots, center | One quick full turn while the open center widens and its line lightens ("your files open up"), then the dots fade lit and everything settles. |
| **Update step** | The moment an update is applied. The versions view in Settings | 1 s move, once | Rotation, tails, dots, center | Exactly 120° clockwise with an ease in and out: "next" moves to the top and becomes "now". Small settle, the top-right dot fades lit, one center pulse. |
| **Rollback** | Rolling back to the previous version | 1.3 s move, once | Rotation, tails, dots, center | 120° **counterclockwise**, slower and softer than an update, so "before" returns to the top. Tails shorten while moving backwards so they never lead. |
| **Needs attention** | A wait that needs the person: a password, a choice, a failed step | Loops until handled | Rotation, tails, dots, center | Brake to a stop in 0.4 s, the dots fade lit and grow, the center beats twice. Then ease back to cruise. No shaking, no red. |
| **Self-repair** | Automatic repair, `ujust check-health` | About 3.5 s, once | Rotation, tails, orbit, dots, center | The comets stop and draw in around the center. The dots fade lit one by one, clockwise, as each check passes. Then the comets fly back out and carry on. |
| **Sleep** | Suspend, and the screen-off moment before it | Spins down in 1.4 s, then breathes | Rotation, tails, dots, center | The comets slow to a stop and the dots shrink a little, like a light dimming without fading. Then the center breathes once every 4 s. Nothing retracts, because nothing is lost. |
| **Shutdown** | Shut down, restart, log out | About 2.7 s, once | Rotation, tails, orbit, dots, ring, center | Boot in reverse. Spin down while the tails pull in, the comets sink into the center, the ring retracts, the dots fall back into the middle one by one, and the open center closes last. |
| **Hover** | App icon, website logo, branded buttons | 0.6 s, once | Rotation, tails | A quick 120° flick with a small overshoot. |

At 16–40 px, use the small mark and animate only rotation, orbit and center. The dots and tail stretch are too small to see.

### Easing

| Moment | Curve |
| --- | --- |
| Starting to move | Cubic ease in |
| Braking to a stop | Cubic ease out (long) |
| A single step (update, rollback) | Cubic or sine ease in-out |
| Landing | Damped settle, about 5° and 0.5 s |
| Hover | Back-out (overshoot then return) |
| Dot color | Sine ease in-out, 0.12 s |
| Dots flying out on boot | Back-out, 0.55 s each, 0.08 s apart |

> **Open decision:** rollback is the only counterclockwise move. If the clockwise rule should never break, rollback can go forward two steps (240°) at a slower pace instead.

---

## Voice

Write for someone who used Windows yesterday. Oni Blue sounds like a friend who knows Linux well and never makes you feel slow.

- Say what happens, when, and how to undo it.
- Use the word people would search for: "restart", not "reboot into the new deployment".
- Short sentences. Active voice. No exclamation marks.
- Never blame the person. Every error gives one next step.
- The folklore stays in the art. The words stay plain, with no "summon" or "spirit" puns in the UI.

| Write | Not |
| --- | --- |
| Your disk is 90 % full. Cleaning up frees about 6 GB. | Warning: low disk space on /var detected. |
| Docker didn't start. Run `ujust check-health` to see why. | docker.service failed with result 'exit-code'. |
| Update ready. It installs the next time you restart. Your current version stays in the boot menu. | New deployment staged. |

### Naming

- Write **Oni Blue** and **Oni Blue DX**: two words, both capitalized.
- Use lowercase only in image names and paths: `oni-blue-dx`, `/usr/share/oni-blue`.
- Never "OniBlue", "ONI-Blue" or "Oni OS".

---

## Don't

![Common mistakes](logo/guide/misuse.svg)

- **Don't recolor the fire.** It's always the three blues (or one color in the knockouts).
- **Don't add gradients, glows or shadows.** Every band is one flat color.
- **Don't flip or mirror it.** The comets move clockwise.
- **Don't stretch, squash or rotate it.** Scale it evenly. The "now" comet always sits at the top.
- **Don't drop the ring.** Without it the mark stops looking like Onitsoga and starts looking like a fan or someone else's logo.
- **Don't put the full-color mark on blue.** Use the black knockout.
- **Don't put anything inside the ring** besides what's already there. The open center stays empty.
- **Don't bring back demon imagery:** horns, fangs or faces. The early concepts in [`concepts/`](concepts/) with horns and masks are retired.
- **Don't redraw it.** Use the files, or change the settings in the build script.

---

## Files and how to rebuild them

```
branding/
├── BRAND.md              this guide
├── logo/
│   ├── build_logo.py     draws every logo SVG
│   ├── build_guide.py    draws the diagram sheets in guide/
│   ├── oni-blue-*.svg    the logo files
│   └── guide/            images used in this guide
├── concepts/             early, retired explorations
└── wallpapers/           default wallpapers in the brand palette
```

Every logo file is generated, so don't edit the SVGs by hand. To change the mark, edit the settings at the top of `build_logo.py`, then run:

```bash
python3 branding/logo/build_logo.py && python3 branding/logo/build_guide.py
```

The scripts need only Python 3. The ring, dots and comets were set in the [Oni Blue Ring Tuner](https://claude.ai/artifact/FbGhe8XELiLY14CXcrGaCk) (private; its source is `logo/ring-tuner.html`): four even arcs with round ends, weight 28, a clear gap of 44, the gaps on the diagonals, a dot of radius 10 in each gap, comets on an orbit of 88 with heads 59 wide, tails 112° and tip 4.5. The center is unchanged from the [Oni Blue Center Tuner](https://claude.ai/artifact/B6dfd2LyLMaGKwX58X6ghn): center 32, weight 24, double ring. `build_logo.py` keeps these tuner numbers and scales the whole mark by K = 168 / 160 = 1.05, so its outer edge stays at 168 and every lockup, guide sheet and boot splash keeps its size. The measurements below are after that scaling.

### Construction

Everything sits on a 400 × 400 grid centered on (200, 200). The mark files are cropped to the ring (from 28 to 372).

| Part | Measurements (grid units) |
| --- | --- |
| Ring | Four arcs with round ends on radius 153.3, thickness 29.4. Clear gaps of 46.2 between the arc ends, centered on the diagonals |
| Dots | Radius 10.5, centered on the ring in each gap: top right, bottom right, bottom left and top left |
| Comets | Heads on a circle of radius 92.4, at 12 o'clock (now), 4 o'clock (before) and 8 o'clock (next). Head width 62 |
| Fire bands | Deep: 62 wide, 112° tail. Blue: 42 wide, 81°. Core: 21 wide, 45°. Each tail stops at a round tip instead of thinning to a hairline |
| Center | Two rings, each 9.1 thick, spanning radius 21 to 46.2 |
| App icon tile | 400 × 400, corner radius 88, the mark scaled to 80 % |
| Small mark | A heavier ring (34 before scaling) with clear gaps of 40 and no dots. Solid comets 59 wide. One center ring of radius 31.5, thickness 18.9 |

---

## Still to do

- **Wordmark and lockups** (mark plus ONI BLUE • DX •) as files, horizontal and stacked.
- **PNG exports** for the hicolor icon sizes, plus a `favicon.ico`.
- **The Plymouth boot theme** using the motion rules above.
- **Social preview image** for the GitHub repo (1280 × 640).
- The small mark is a first draft. Check it on a real panel and in a browser tab before calling it final.
