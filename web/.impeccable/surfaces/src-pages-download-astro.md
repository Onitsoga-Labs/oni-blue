---
version: 1
slug: "src-pages-download-astro"
primary_target: "src/pages/download.astro"
related_targets: ["worker/builds.js"]
---

# Surface: the download page

Mode: Operate (the picker is a task: find and get the right installer), inside the site's Persuade shell.
Audience: newcomers and Linux nerds (PRODUCT.md). Job: get the right file for this computer, check it, write the stick; or get the one switch command.
Owner's ask (2026-12-07): "make the download page on the website a lot more intuitive and gorgeous and user-friendly". Round answers: Installer wizard layout; keep the site banner, drop the big warning box, one plain experimental line by the Download button; checksum commands as Windows, Mac and Linux tabs, opened on the visitor's own system.
Constraints: content shows without JavaScript (every pane stacks); claims stay true (NVIDIA untested on real cards, ARM laptops depend on the model); links to #pick, #usb, #switch, #updates and #experimental keep working; the Worker fills #builds from the bucket.

## Direction contract

THESIS: The download page is Oni Blue's own installer, run in the browser: one question per pane under the installer's step bar, pre-answered by the browser's guess, ending at the right file and the USB steps. It refuses the long questionnaire (every choice on one scroll, the button four screens down) and the generic distro download grid.

OWN-WORLD: The site's DMS tokens and wallpapers. One frosted window shaped like the installer wizard: its step bar of round icon chips joined by short dashes, the current chip filled with the accent and carrying its label; each pane a large Plex Light question; option tiles in seams with an accent ring and a check when picked; Back as a ghost pill and Next as the accent pill, bottom right.

STORY: The visitor reads the browser's guess, confirms or changes the computer and graphics, lands on their installer with a big Download button and one experimental line beside it, then checks it on their own system (Windows, Mac or Linux tab) and writes the stick. Bootc users get the command; Mac users get the plan.

FIRST VIEWPORT: Bar; page head "Download Oni Blue" with one short lead; the wizard window at full width: step bar on top (Computer, Graphics, Download, USB stick), pane 1 "What will you install it on?" with four tiles (2 by 2 on desktop, stacked on phones), the guess line under them, Back and Next at the window's bottom right, all visible without scrolling at 1440 by 900.

FORM: Installer wizard, position 3 of 7 on the ordered list; seed:86d6f82d3d140716. Signature interaction: the step bar. Chips fill as you advance, done chips become buttons back, and the pane slides in the direction of travel on DMS curves. Without JavaScript every pane stacks as one page.

FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance
