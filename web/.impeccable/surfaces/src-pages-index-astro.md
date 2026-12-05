---
version: 1
slug: "src-pages-index-astro"
primary_target: "src/pages/index.astro"
related_targets: ["src/pages/features.astro","src/pages/download.astro","src/pages/guide.astro","src/pages/board.astro","src/pages/404.astro","src/pages/switch/[from].astro","src/layouts/Base.astro"]
---

# Surface: the Oni Blue website (every page shares one desktop shell)

Mode: Persuade (home, features, download, switching); Read (guide, switching text); Operate (board frame, download picker).
Audience: newcomers and Linux nerds, equally (PRODUCT.md). Job: understand Oni Blue, get curious, try it safely.
Owner's asks: 2026-12-05 "ultra beautiful ... mac site but better ... animations, delight, interactivity everywhere ... lightboxes"; 2026-12-05 later "ultra makeover ... insanely beautiful ... really feel inspired from the os and its components and elements ... awe inspiring", and "always keep things in sync (images, docs, references) between the site and the builds".
Round answers (2026-12-05): free rein on content (claims stay true, experimental warning stays); lean on all four: bar/dock/quick settings, frosted windows on the wallpapers, the launcher, the logo's motion; avoid: slow or heavy on phones, too much at once, fake-looking OS, generic distro page; every page this round.
Constraints: no invented numbers; the mark per BRAND.md (no transparency, glow or recolor; now on top at rest; small mark under 40px); light and dark follow the visitor; transparent means frosted; facts that live in the OS come from the OS at build (web/src/lib/os.js, scripts/check-sync.mjs).

## Direction contract

THESIS: The site is an Oni Blue desktop, and the logo is its map. The mark's three comets (Now, Next, Before: the three versions an atomic system keeps) are the home page's three chapters; the update step and rollback carry you between them. It refuses the generic distro page (logo, three cards, screenshot, button) and a painted fake desktop: every bar, dock, launcher and quick-settings part on the page works.

OWN-WORLD: The OS's DMS 2.0 tokens from os-tokens.css on the Oni Blue wallpapers, rendered from branding at build and chosen like the OS does (light or dark, a new one every 15 minutes). Frosted DMS surfaces with a hairline edge: a floating bar, a dock with magnification and a "you are here" dot, a quick-settings panel, a launcher, windows with squircle corners and an accent border on the focused one. Plex Sans Light display, Atkinson text and mono, Phosphor duotone icons.

STORY: Land on a desktop whose mark boots. Read the promise, see the three comets labelled as the way through. Now: the real desktop, its parts explained, quick settings that restyle this very site, habits, details. Next: how an update arrives whole, signed and boot-tested. Before: roll back, safe mode, reset, check-health. Then try it: download picker, or one command on bootc.

FIRST VIEWPORT: Full-bleed wallpaper. Frosted bar on top: mark and name, page workspaces, live clock, Search (/), quick settings. Centre: the full mark at about 44vh booting, three frosted comet chips (Now, Next, Before) linking to the chapters. Under it the Plex Light headline "A calm, beautiful Linux that just works.", one line, Download (primary) and Take the tour. Dock floating at the bottom: launcher logo, guide, download, terminal (rebase command), source.

FORM: The mark is the map, position 7 of 7 on the ordered list; seed:97ac421e300373cd. Signature interaction: the chapter openers play the mark's own scenarios (unlock, update step, rollback, spin-up finish) as they arrive, with the bar's small mark turning to match; quick settings change the whole site's wallpaper, mode, window opacity and frost. Motion grammar: one moment per screen, DMS curves, all still with reduced motion.

FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance
