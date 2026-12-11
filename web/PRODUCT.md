# Product

<!-- impeccable:product-schema 1 -->

This record covers the Oni Blue website (`web/`, live at https://oniblue.onitsoga.com). The product it presents is the Oni Blue operating system in the rest of this repository.

## Platform

web

## Users

Two audiences, served equally on every page (owner, 2026-12-05):

- **Newcomers:** people coming from Windows or a Mac, or new to Linux. They want to know what Oni Blue is, whether it fits them, and that they won't get stuck. They need plain words and a clear next step.
- **Nerds:** Linux users and developers, including people already on Bluefin, Aurora, Bazzite or another bootc system. They want the facts fast: what it's built on, how updates and signing work, the one-line rebase, the source.

Neither audience should have to wade through the other's material. Depth is there for whoever wants it.

Today the visitor's job is mostly to understand Oni Blue and try it carefully: in a virtual machine, on a spare PC, or by rebasing a bootc system. The OS is very experimental (see Capabilities and Constraints).

## Product Purpose

The website explains Oni Blue, gets people to a safe first try, and helps them once they're in: download and install, the welcome guide, where things are coming from another system, and how to recover when something goes wrong.

Success: a visitor of either kind understands what Oni Blue is within one screen, finds the download or rebase command without searching, and knows how to get back to a working desktop if something breaks.

## Positioning

The idea a visitor should leave with: **a desktop that's hard to break and looks great from the first boot.**

- The system itself is image-based (Fedora Silverblue, bootc). Updates arrive whole, apply on restart, and the previous version stays in the boot menu. A version that fails its health checks rolls back by itself. Your files are never touched.
- On top sits a finished Hyprland desktop powered by Dux Modular Shell (DMS): no dotfiles, no wiki, colors from your wallpaper, one theme across apps.

**Truth limit (owner, 2026-12-05):** rollback covers the system, not the person's own desktop settings. Hyprland and DMS settings live in the home folder and can break the desktop. The site must not claim the desktop "can't break". It must explain the recovery path for settings instead (see Capabilities and Constraints).

## Operating Context

- Visitors arrive from search, GitHub, social posts and the README. Many read on a phone first and install later on a PC.
- Installing means picking the right ISO (the download page asks for the computer, then the graphics on a PC: AMD or Intel, NVIDIA GTX 16 / RTX 20 and newer, or NVIDIA GTX 900 / 10 series), checking its SHA-256, writing it to a USB stick (Fedora Media Writer, balenaEtcher) and booting it. The installer takes a whole disk. NVIDIA installs with Secure Boot on show one blue key-enrollment screen after the first restart (password `universalblue`).
- bootc users switch with one command: `sudo rpm-ostree rebase ostree-image-signed:docker://ghcr.io/onitsoga-labs/oni-blue-dx:stable` (`oni-blue-dx-nvidia` or `oni-blue-dx-nvidia-legacy` for NVIDIA cards). On the system, `ujust graphics` switches between the standard and NVIDIA images.
- On the installed system, the welcome guide opens in its own window before any browser is installed. The website's guide mirrors `docs/GUIDE.md`.
- The project is worked in the open on a public board (KanbanMCP) and GitHub (Onitsoga-Labs/oni-blue).

## Capabilities and Constraints

- **Stack:** Astro static site in `web/`, deployed by Cloudflare Workers Builds on push to `main`. A Worker (`web/worker/`) fills the download page from the R2 bucket `oni-blue` (`files.oniblue.onitsoga.com`). No cookies. Visits are counted with Pirsch, without cookies or IP addresses; `/privacy/` lists every event and has the switch to turn it off (owner, 2026-12-11).
- **Pages today:** home, features, welcome guide, download, switching from Windows / Mac / Linux, 404, `llms.txt`.
- **Editions:** Oni Blue DX (available: the full desktop plus developer tools). Oni Blue without dev tools is planned, not available.
- **Downloads (owner, 2026-12-06):** installer ISOs for every computer but Macs, one per `:stable` build, kept 7 days, each with a SHA-256 file: `oni-blue-dx` for x86_64 PCs with AMD or Intel graphics, `oni-blue-dx-nvidia` (NVIDIA's 620 driver: GTX 16, RTX 20 and newer) and `oni-blue-dx-nvidia-legacy` (580 driver: GTX 900 and 10 series, Titan V) for x86_64, and `oni-blue-dx` aarch64 for ARM PCs that boot with UEFI. Until a choice's first ISO is in the bucket, the page shows a not-yet window with the rebase command (and `ujust graphics` for NVIDIA). NVIDIA support has not been tested on real NVIDIA cards; the site says so wherever NVIDIA is offered. Macs: planned (Asahi). Images are built nightly for x86_64 and arm64 and signed.
- **Status: very experimental (owner, 2026-12-05).** Things change every day and will break. Every page carries a "very experimental" line; the download page says to use a spare PC or a VM and back up first. Keep this until the owner says otherwise.
- **Recovery the site must explain (owner, 2026-12-05):**
  - System: hold Shift at boot and pick the previous version; automatic rollback after failed health checks; `bootc`/`rpm-ostree` rollback.
  - Desktop settings: the "Oni Blue (safe mode)" session at the login screen (a clean desktop with Oni Blue's settings, the person's own untouched), then `ujust reset-desktop`, which moves Hyprland and DMS settings to a dated backup in the home folder and restores a new account's defaults. Files, apps and passwords stay.
  - Open: a recovery page on the site does not exist yet. Whether safe mode and reset-desktop have been tested on a real install is not recorded here; check before publishing steps.
- **Public board on the site (owner, 2026-12-05):** the site shows the live KanbanMCP board that the README links to, in an iframe. The board's normal page (`/p/<id>`) refuses framing; its embed address `https://kanbanmcp.com/embed/<id>` allows it. The board link is read from `README.md` (`BOARD` in `web/src/lib/site.js`), so the site and the README stay in sync. The site's CSP must allow `frame-src https://kanbanmcp.com`.
- **Terminology:** Oni Blue, Oni Blue DX, Dux Modular Shell (DMS), Hyprland, Fedora Silverblue, Universal Blue, bootc, Your Style, Bazaar, Homebrew, Gear Lever, `ujust`. Use "restart", not "reboot".

## Brand Commitments

- **Name:** "Oni Blue" and "Oni Blue DX", two words, both capitalized. Never "OniBlue", "ONI-Blue" or "Oni OS".
- **Mark (binding):** the Oni Blue mark from `branding/logo/` (ring of four arcs, four dots, three blue fire comets, open center). Use the generated files, never redraw, recolor, mirror or rotate it. Flat colors only on the mark: no gradients, glows or shadows. Rules in `branding/BRAND.md`.
- **Line:** "Burns cool. Never goes out."
- **Voice (binding):** from `branding/BRAND.md`. Write for someone who used Windows yesterday; a friend who knows Linux well and never makes you feel slow. Say what happens, when, and how to undo it. Short sentences, active voice, no exclamation marks. Never blame the reader. Folklore stays in the art; no "summon" or "spirit" puns. No demon imagery.
- **Visual direction the owner set (2026-12-05):** ultra modern, ultra clean, very understandable and intuitive. Rooted in the desktop it presents: Dux Modular Shell and Material 3 Expressive design. Since 2026-12-05 the palette, shapes and fonts come from the OS (see below); only the mark, name and voice were fixed from the start.
- **Stay in sync with the OS (owner, 2026-12-05):** the site should look, read and say what the desktop does, as far as the web allows. Where the OS has decided something, the site follows it rather than inventing its own:
  - Type: the OS uses Atkinson Hyperlegible Next (text), Atkinson Hyperlegible Mono (code) and IBM Plex Sans Light (display) (`docs/FEATURES.md`, DMS `settings.json` in `system_files/etc/skel`). The site uses them too, pulled from the OS at build time (`web/scripts/pull-from-os.mjs`).
  - Color: DMS builds a Material palette from the wallpaper (theme "dynamic", palette "dms") in light and dark. The site's colors should come from that same system, seeded from the Oni Blue wallpapers and brand blues, in light and dark.
  - Shapes, motion and components: DMS and Material 3 Expressive, and the mark's motion rules in `branding/BRAND.md`.
  - Customization: everything in the look is changed in DMS Settings, in plain switches and sliders. The site says so and shows where (the home page's Make it yours section).
  - Content: words come from the repo's docs, not a separate copy. The welcome guide is already rendered from `docs/GUIDE.md` (`web/src/lib/guide.js`); features, recovery steps and release facts should follow `docs/FEATURES.md`, `README.md` and `docs/RELEASES.md` the same way.
  - When the OS changes (fonts, palette, a feature, a command), the site changes with it.
- **Third-party marks:** Oni Blue is not affiliated with or endorsed by the Fedora Project; keep that notice. Never name the private benchmark desktop.

## Evidence on Hand

- Real screenshots of the system: `docs/images/showcase/` (desktop, Your Style, launcher, browser picker, Security app, wallpapers, installer privacy page, welcome guide).
- Brand assets: `branding/logo/`, `branding/wordmark/`, `branding/wallpapers/`; motion rules for the mark in `branding/BRAND.md`.
- Product facts: `README.md`, `docs/FEATURES.md`, `docs/GUIDE.md`, `docs/RELEASES.md`, `docs/WEBSITE.md`.
- Absent, and not to be invented: user counts, testimonials, press, benchmarks or RAM and boot-time figures (none are published), hardware compatibility lists, and any claim of stability beyond what the release process actually does.

## Product Principles

1. **Honest first.** Say plainly what works, what's experimental and what can break, and pair every risk with how to undo it.
2. **One page, two depths.** A newcomer gets the plain answer first; the nerd gets the exact command, file or mechanism one step away. Never make either read the other's material to reach their own.
3. **The site is the OS, on the web.** Same type, color system, shapes and words as the desktop, so a visitor who installs it feels they've arrived somewhere they already know.
4. **Show the real thing.** Real screenshots and real commands over illustrations and adjectives.
5. **Every promise maps to the ethos:** easy to use, easy coming from Windows, super stable, fast and light, secure, AI-forward, modern, beautiful, calm.
6. **Calm, like the desktop.** No nagging, no hype, nothing that shares data. The site sets no cookies; it counts visits anonymously with Pirsch and says exactly what on `/privacy/`, where anyone can turn it off.

## Accessibility & Inclusion

- Newcomers and non-native English readers: plain words, the term people would search for, no jargon without a one-line explanation.
- Respect reduced motion: the mark's motion system shows the still mark when the system asks for less motion.
- The OS ships in many languages; the site is English only for now (open decision).
