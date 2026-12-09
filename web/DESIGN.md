---
name: Oni Blue website
description: The Oni Blue desktop's own look, on the web. Tokens come from the OS welcome guide (DMS 2.0 on Oni Blue).
colors:
  onibi: "#4F8DF5"
  ao: "#2B5FD0"
  core: "#E4EEFF"
  night: "#0A1020"
  night-tint: "#0D1527"
  panel: "#14203B"
  panel-2: "#1B2948"
  panel-3: "#233356"
  line: "#1F2D4D"
  accent-soft: "#1B2F5C"
  cream: "#F3ECE0"
  mist: "#8E9DBF"
  ink: "#0F1B31"
  key-face: "#1C2A4D"
  key-edge: "#0B1326"
  washi-tint: "#ECE3D4"
  paper-panel: "#FCF9F4"
  paper-panel-2: "#EFE8DB"
  paper-panel-3: "#E4DAC8"
  paper-line: "#E0D7C7"
  paper-muted: "#4A5468"
  paper-accent-soft: "#D5DCEC"
  paper-key-face: "#F7F2EA"
  paper-key-edge: "#BFB097"
typography:
  display:
    fontFamily: "IBM Plex Sans, Atkinson Hyperlegible Next, Noto Sans, system-ui, sans-serif"
    fontSize: "clamp(3rem, 8.2vw, 6rem)"
    fontWeight: 300
    lineHeight: 1.02
    letterSpacing: "-0.035em"
  headline:
    fontFamily: "IBM Plex Sans, Atkinson Hyperlegible Next, Noto Sans, system-ui, sans-serif"
    fontSize: "clamp(2.3rem, 5.4vw, 4.4rem)"
    fontWeight: 300
    lineHeight: 1.02
    letterSpacing: "-0.035em"
  feature-title:
    fontFamily: "IBM Plex Sans, Atkinson Hyperlegible Next, Noto Sans, system-ui, sans-serif"
    fontSize: "clamp(1.9rem, 3vw, 2.6rem)"
    fontWeight: 300
    lineHeight: 1.08
    letterSpacing: "-0.025em"
  title:
    fontFamily: "Atkinson Hyperlegible Next, Noto Sans, system-ui, sans-serif"
    fontSize: "clamp(1.25rem, 1.2vw + 0.9rem, 1.55rem)"
    fontWeight: 700
    lineHeight: 1.2
    letterSpacing: "-0.01em"
  lead:
    fontFamily: "Atkinson Hyperlegible Next, Noto Sans, system-ui, sans-serif"
    fontSize: "clamp(1.2rem, 1.1vw + 0.95rem, 1.5rem)"
    fontWeight: 400
    lineHeight: 1.5
  body:
    fontFamily: "Atkinson Hyperlegible Next, Noto Sans, system-ui, sans-serif"
    fontSize: "clamp(1.0625rem, 0.4vw + 0.95rem, 1.1875rem)"
    fontWeight: 400
    lineHeight: 1.62
  label:
    fontFamily: "Atkinson Hyperlegible Next, Noto Sans, system-ui, sans-serif"
    fontSize: "1rem"
    fontWeight: 700
    lineHeight: 1
  mono:
    fontFamily: "Atkinson Hyperlegible Mono, Noto Sans Mono, ui-monospace, monospace"
    fontSize: "0.92rem"
    fontWeight: 400
rounded:
  xs: "4px"
  s: "6px"
  m: "9px"
  l: "12px"
  lp: "15px"
  xl: "21px"
  pill: "999px"
spacing:
  seam: "2px"
  gap: "0.75rem"
  gutter: "clamp(1.25rem, 4vw, 3rem)"
  band: "clamp(5rem, 11vw, 9rem)"
  page: "clamp(3rem, 7vw, 5.5rem)"
  wide: "1240px"
components:
  button-primary:
    backgroundColor: "{colors.onibi}"
    textColor: "{colors.night}"
    typography: "{typography.label}"
    rounded: "{rounded.pill}"
    padding: "0.95rem 1.6rem"
  button-primary-active:
    rounded: "{rounded.l}"
  button-ghost:
    backgroundColor: "{colors.panel-2}"
    textColor: "{colors.cream}"
    typography: "{typography.label}"
    rounded: "{rounded.pill}"
    padding: "0.95rem 1.6rem"
  button-ghost-active:
    rounded: "{rounded.l}"
  chip:
    backgroundColor: "{colors.panel-2}"
    textColor: "{colors.cream}"
    rounded: "{rounded.pill}"
    padding: "0.65rem 1rem"
  chip-selected:
    backgroundColor: "{colors.onibi}"
    textColor: "{colors.night}"
  chip-active:
    rounded: "{rounded.m}"
  nav-link:
    textColor: "{colors.cream}"
    rounded: "{rounded.pill}"
    padding: "0.55rem 0.9rem"
  command:
    backgroundColor: "{colors.panel}"
    textColor: "{colors.cream}"
    typography: "{typography.mono}"
    rounded: "{rounded.pill}"
    padding: "0.45rem 0.45rem 0.45rem 1.3rem"
  search-input:
    backgroundColor: "{colors.panel}"
    textColor: "{colors.cream}"
    rounded: "{rounded.pill}"
    padding: "0.85rem 1.2rem 0.85rem 2.8rem"
  seam-list-row:
    backgroundColor: "{colors.panel}"
    textColor: "{colors.cream}"
    padding: "1rem 1.25rem"
  hotspot:
    backgroundColor: "{colors.onibi}"
    textColor: "{colors.night}"
    rounded: "{rounded.pill}"
    size: "34px"
  spot-card:
    backgroundColor: "{colors.panel-2}"
    rounded: "{rounded.xl}"
    padding: "1rem 1.15rem"
    width: "min(320px, 80%)"
  picture-frame:
    backgroundColor: "{colors.panel}"
    rounded: "{rounded.xl}"
---

# Design System: Oni Blue website

## Overview

**Creative North Star: "The Desktop, On the Web"**

The site is the Oni Blue desktop shown in a browser. It uses the same colors, fonts, shapes, shadows and motion curves as the desktop's welcome guide, which is DMS 2.0's look on Oni Blue. A visitor who installs Oni Blue should feel they have already been there.

**Where the tokens live.** The website does not own its tokens. `scripts/pull-from-os.mjs` runs before every build. It copies the `:root` blocks from the OS guide's stylesheet, `system_files/usr/share/oni-blue/guide/guide.css`, into `src/styles/os-tokens.css`. The dark values are the default. The guide's light values are placed under `prefers-color-scheme: light`. The same script copies the desktop's fonts from fontsource into `public/os-fonts/`. Both outputs are generated and gitignored. To change a color, radius, shadow, font or curve, change `guide.css` in the OS. Never set a token in `web/`. `src/styles/site.css` only arranges those tokens into the site's components. The only variables it defines itself are layout ones: page width, gutter and body size.

The pages are big and calm. One idea per screen, large light headlines, real screenshots in framed windows, and a lot of room between bands. Surfaces are tonal panels one step up from the ground. The only accent is blue. Things you can press are pills that square up while pressed, like DMS.

**Key Characteristics:**
- Tokens come from the OS guide.css. The site follows the desktop and never forks it.
- Dark (Yoru night) and light (Washi cream) follow the visitor's system setting.
- One accent: Onibi blue in dark, Ao blue in light.
- Tonal panels and DMS elevation shadows. No borders on cards.
- Pills everywhere you can press. They square up while pressed.
- IBM Plex Sans Light for display, Atkinson Hyperlegible Next for everything you read, Atkinson Hyperlegible Mono for commands.
- Motion on DMS curves, all of it off under reduced motion.

## Colors

A night-and-paper palette with one blue. Dark mode is the default in the tokens. Light mode swaps grounds and text and darkens the accent.

The hex values in the frontmatter are the dark-mode values unless the key starts with `paper-` or names a light-only role. In the CSS, components use role variables (`--bg`, `--panel`, `--text`, `--muted`, `--accent`, `--accent-ink`, `--accent-soft`). These switch with the color scheme, so a component written once works in both modes.

### Primary
- **Onibi Blue** (onibi): the accent in dark mode. Primary buttons, hotspots, selected chips, links, focus rings, the accent word in a headline, selection.
- **Ao Blue** (ao): the accent in light mode. Same roles as Onibi. It is darker so it holds contrast on cream.
- **Core Blue** (core): the pale center of the mark. Used only in the copy burst, with Onibi and the accent.

### Neutral
- **Yoru Night** (night): the dark ground. Also the text on blue buttons in dark mode, and the text in light mode.
- **Night Tint** (night-tint): the alternate band ground in dark mode (`.band.tint`, footer).
- **Night Panels** (panel, panel-2, panel-3): tonal surfaces, each a step lighter. Panel holds list rows, commands and picture frames. Panel-2 holds ghost buttons, chips and open FAQ rows. Panel-3 is the scrollbar thumb.
- **Night Line** (line): a hairline, used only as the inset edge of the search field.
- **Soft Blue** (accent-soft): the background of the very-experimental line and of notices.
- **Washi Cream** (cream): the text in dark mode, the ground in light mode.
- **Mist** (mist): muted text in dark mode. Captions, leads, hints.
- **Ink** (ink): the mark's ring in light mode.
- **Key face and edge** (key-face, key-edge): the OS guide's keys. On the site, `kbd` is a raised keycap with its own mix so it stands out on any window: in dark mode mist mixed into panel-2 with a lighter outline and key-edge as its thicker bottom, in light mode the panel with a slate outline. The outline stays about 3:1 against the window (2026-12-09).
- **Paper family** (washi-tint, paper-panel, paper-panel-2, paper-panel-3, paper-line, paper-muted, paper-accent-soft, paper-key-face, paper-key-edge): the light-mode values of the same roles. In light mode, raised panels are lighter than the paper and carry the shadow.

### Named Rules
**The Borrowed Tokens Rule.** Every color, radius, shadow, font and curve comes from the OS guide.css through `os-tokens.css`. If the site needs a new token, add it to the guide first. Never redefine one in `site.css`.

**The One Blue Rule.** Blue is the only accent. The guide also defines a gold (`--later`) and a violet (`--spy`) for its own demos. The site does not use them.

**The State Layer Rule.** Hover, pressed and selected surfaces mix the text color or the accent into the panel, as DMS does: `--hover` and `--press` mix text into panel (8% and 12% in dark, 6% and 10% in light), `--picked` mixes the accent in. Use these variables. Don't invent new hover colors.

## Typography

**Display Font:** IBM Plex Sans Light, 300 (with Atkinson Hyperlegible Next)
**Body Font:** Atkinson Hyperlegible Next (with Noto Sans, system-ui)
**Label/Mono Font:** Atkinson Hyperlegible Mono (with Noto Sans Mono, ui-monospace)
**Name Font:** Outfit ExtraBold (800), the face of the wordmark on the boot and disk-unlock screens (owner, 2026-12-05), for the name ONI BLUE wherever it appears: the bar, headings, buttons and running text (`.name`, `--name`, and `<oni-name>`, which `scripts/caps.mjs` wraps around the name in the built pages). Tracked 0.02em, as in the wordmark. The file is `OutfitName.ttf`, shared with the installer (`branding/logo/build_name_font.py`).

**Character:** A thin, wide display face for the big lines, and a face built for legibility for everything people read. These are the desktop's own fonts.

### Hierarchy
- **Display** (300, clamp 3rem to 6rem, line-height 1.02, tracking -0.035em): the home h1. One per page. On inner pages h1 runs from 2.6rem to 4.6rem.
- **Headline** (300, clamp 2.3rem to 4.4rem, 1.02): section h2. On inner pages 1.8rem to 2.6rem.
- **Feature title** (300, clamp 1.9rem to 2.6rem, 1.08): titles beside big screenshots. The same light face also sets the principles terms, the version labels and the footer motto, around 1.5rem to 2.4rem.
- **Title** (Atkinson 700, clamp 1.25rem to 1.55rem, 1.2): h3, step titles, spot-card titles.
- **Lead** (400, clamp 1.2rem to 1.5rem, 1.5): the paragraph under a headline, in muted color, max 40em.
- **Body** (400, clamp 1.0625rem to 1.1875rem, 1.62): running text. Prose blocks cap at 70ch, FAQ answers at 65ch.
- **Label** (700, 1rem, line-height 1): buttons, chips, segmented controls, nav (600 at 0.95rem).
- **Mono** (0.92rem in blocks, 0.88em inline): commands, `code` and `kbd`.

### Named Rules
**The Light Display Rule.** Plex Sans Light is for large type only, about 1.5rem and up. Everything under that is Atkinson Hyperlegible Next.

**The Accent Word Rule.** A headline may color one phrase with the accent, using `em` set upright. One phrase per headline at most, and only the h1 and three section heads on the home page (Make it yours, Three versions, Try it). Everywhere else size and weight carry the heading.

## Layout

The content column is 1240px wide (`--wide`) with a fluid gutter from 1.25rem to 3rem. The hero screenshot breaks out to 1400px. Sections are full-width bands with large vertical padding (5rem to 9rem). Every other band can use the tinted ground.

Two-column sections use uneven fractions: 7 to 4 for a screenshot with text, 5 to 6 or 5 to 7 for the version dial and the guide. The gallery is a six-column bento: a big tile spans four columns and two rows, half tiles span three, the rest span two. At 980px the two-column sections stack and the bento drops to two columns. At 860px the nav folds into a Menu button and spot cards drop below the screenshot. At 560px the bento is one column and commands wrap with a full-width Copy button.

Buttons sit in a wrapping row with a 0.75rem gap. Inner pages put a sticky table of contents in a 15rem column beside the prose.

## Elevation & Depth

Depth comes from tonal panels plus DMS's four elevation levels. Shadows are lit from above: a short key shadow and a wider soft one. In dark mode the shadow color is near-black blue. In light mode it is a warm brown at lower strength. The values live in guide.css as `--e1` to `--e4`.

### Shadow Vocabulary
- **e1** (`--e1`): resting primary buttons, command bars, notices.
- **e2** (`--e2`): button hover, the floating nav bar, lightbox buttons.
- **e3** (`--e3`): pictures, hotspots, spot cards, the board frame.
- **e4** (`--e4`): the hero desktop screenshot and the guide frame. The biggest windows only.

Floating surfaces (the nav bar, spot cards, the zoom badge, the lightbox backdrop) are frosted: a translucent panel with `backdrop-filter: var(--frost)` (`blur(24px) saturate(1.6)`) and a 1px inset hairline of the text color at 9 to 10%. This matches the desktop's frosted bar.

**The wallpaper (owner, 2026-12-05).** Each section of a page has its own wallpaper, crossfaded as you scroll into it (`lib/walls.js`, `html[data-walls]`): Oni Blue's own in the current mode, taking turns with colorful ones from the installer's set. Nothing rotates on a timer, and quick settings only switch light or dark. Switching is one 0.8s crossfade of the whole page, with elements' own color transitions off meanwhile so nothing flashes twice. Short sections share one: a new wallpaper starts only once the sections before it fill a screen and a half, and it changes once you stop scrolling, never mid-flight. The home page's hero doesn't use them: it is its own unit, a stage that fills the whole screen until you start scrolling, then eases up into a card with rounded bottom corners, with its own picture (the installer's sunrise gorge, its sun rising behind the logo) under a wash in the page color, so no wallpaper comets clash with the logo's (owner, 2026-12-05). Past the first screen a light frost (`.wall-frost`, `--frost-light`, a 34% wash of the page color) sits over the wallpaper, so text set straight on it reads.

**The name is in capitals (owner, 2026-12-05):** ONI BLUE wherever the site shows it, tracked out a little in the bar and headings. The OS and installer write it that way too. `scripts/caps.mjs` capitalizes anything the built pages still get in mixed case (docs, page sources) and sets it in the name font (the dev server shows it as written).

**The Frost Rule (owner, 2026-12-05).** On this site, see-through means frosted glass, never plain transparency. Anything you can see through blurs what is behind it: windows, the bar, the dock, popups, the launcher and its backdrop, comet labels, spot cards, ghost buttons, the lightbox. They are the glass list in `site.css` (`backdrop-filter: var(--glass)`). A see-through layer that sits only on one of them (a row in a window, a button in the bar) uses a `--tint` token, because what shows through it is already frosted. Nothing rests half-faded: text on the wallpaper uses the solid `--on-wall` mix, with a halo in the page color so a moon or a sunrise behind it can't wash it out. The two exceptions are the light layer of a Phosphor duotone icon and the hero's wash, which sits over the hero's own picture. `scripts/check-glass.mjs` runs after every build. It fails the build on a see-through background without a blur, on a resting opacity, and on a blur the minifier dropped, so none of those deploy. Write only the standard `backdrop-filter`: given both, the build's minifier keeps just the `-webkit-` one, which Chrome and Firefox ignore. The welcome guide has its own rule at the end of `deck.css`.

### Named Rules
**The Lift-on-Hover Rule.** Elements move up one level on hover (e1 to e2) and settle back when pressed. Nothing gains a shadow it did not have at rest.

**The Flat Mark Rule.** The mark itself never gets a shadow, glow, gradient, transparency or recolor (branding/BRAND.md). `Mark.astro` takes it from the generated files in `branding/logo`: the full mark from 40px up, the small mark below (the nav). Ring, dots and center use `--mark-ring` (cream on dark, ink on light, as in the on-dark and on-light files); the fire keeps its blues, and the small mark's single band is Onibi on dark and Ao on light.

## Shapes

Radii follow DMS at radius strength 38: xs 4px, s 6px, m 9px, l 12px, lp 15px, xl 21px. Anything you can press is a full pill. Large containers (screenshots, list groups, notices, frames) use xl.

Cards have no borders. A grouped list is one rounded xl clip with rows set 2px apart, so the ground shows through as seams.

### Named Rules
**The Squish Rule.** Pills square up while pressed: buttons to l (12px), chips and the Copy button to m (9px), on the `--back-out` spring. The selected segment of a segmented control turns into a full pill.

**The Seam Rule.** Group related rows (FAQ, principles, steps, the version list, the where-is-it map) as panels 2px apart inside one xl clip. Don't draw a border around each one.

## Components

### Buttons
- **Shape:** full pill (999px), squaring up to 12px while pressed.
- **Primary:** accent background, `--accent-ink` text, 700 weight at 1rem, padding 0.95rem by 1.6rem, e1 shadow.
- **Hover / Focus:** background mixes 12% of the text color in, shadow goes to e2, it rises 1px. Focus is a 2px accent outline 3px out.
- **Ghost:** panel-2 background, text color, no shadow. Hover uses `--hover`.

### Chips
- **Style:** panel-2 pill, 600 weight at 0.95rem, padding 0.65rem by 1rem.
- **State:** selected chips (`aria-pressed="true"`) fill with the accent. Pressed chips square to 9px.

### Segmented control
- Joined buttons 2px apart, outer ends rounded to a pill and inner corners at 6px. The selected one fills with the accent and becomes a full pill.

### Cards / Containers
- **Corner Style:** xl (21px) for groups, frames and notices. l (12px) for small fact lists and tables.
- **Background:** panel, with panel-2 for open or emphasized rows. Notices use accent-soft.
- **Shadow Strategy:** list groups are flat. Notices and the latest-release box use e1. Pictures use e3.
- **Border:** none.
- **Internal Padding:** 1rem to 1.5rem per row. Notices run 1.25rem to 2rem.

### Inputs / Fields
- **Style:** panel background, full pill, 1px inset line, a muted search icon inside on the left.
- **Focus:** 2px accent outline 2px out.

### Icons
- Phosphor duotone, the desktop's own icon family, read from `@phosphor-icons/core` at build time (`Icon.astro`; `IconSprite.astro` for HTML the Worker makes). The light layer sits at 25%. In text and buttons they are 1.2em in `currentColor`; on option cards, knob tiles and steps they are larger and accent blue. Every button that does something gets one; body text does not. Arch and edition tags always pair an icon with the word, never an icon alone.

### Download wizard (download page)
- **One window, like the installer (owner, 2026-12-07):** the download page is the installer run in the browser, in one frosted `.win`. Its top line holds the window title and the step bar: round 2.6rem chips joined by short 2px dashes, each with its step's icon. The current chip is filled accent and carries its label, done chips take accent-soft and are buttons back, chips ahead are tint. Under 960px only the current chip keeps its label; on phones the chips shrink and the title goes. Steps show as they apply: Computer; Graphics (PCs and bootc systems); Download (Switch, with the terminal icon, on bootc); USB stick (installers only).
- **Panes:** one question per pane in Plex Light, its icon in an accent-soft tile. The browser's guess sits under the question and above the choices, says what it read and that nothing was sent, and pre-picks a choice. A pane slides in from the side you're heading to with a short blur (0.46s, ease-out), with no movement under reduced motion. Back is a ghost pill at the bottom left, Next an accent pill at the bottom right ("Next: Graphics", plain "Next" on phones). On the Download step Next turns ghost, since the download is the main button. The last step offers the welcome guide in its place.
- **Choices** are tint panels in seams, 2px apart in one xl clip: the accent icon in an accent-soft square, the name, one plain line, then a status badge (accent-soft when ready, `--tint-2` when planned) and the technical name (`x86_64`, `aarch64`, the driver). Machines sit four across from 1200px and two from 640px; graphics three across from 992px; one column on phones. The picked one takes the `--tint-accent` fill, its icon filled accent, a check, and a 2px accent ring inset 4px and rounded like the clip, so a corner panel's ring isn't cut. Focus adds a second ring. Hover changes the tint and tilts the icon; nothing lifts out of the seams. A click on a choice moves on after 0.34s; arrow keys only pick, and Enter moves on. What a choice can't promise yet (NVIDIA: not tested on a real card) is a bold line under its text, never hidden in a badge.
- **The Download step:** tags for the arch, graphics and edition, the result as an h2, then one big accent button with the size. Beside it sits a single muted line with the flask icon (very experimental, a spare PC or a VM, installing erases the disk) ending in "What that means". That link opens the fold with the whole warning, which stays hidden while the button shows; the bootc and Mac steps have no button and keep the fold. Then the version and date, the SHA-256 with Copy and the `.sha256` file, and the every-build fold. The Edition control follows, hidden on a Mac and where no edition has an installer. No warning box: the site banner and the one line carry it (One Blue).
- **The USB step:** four steps as seamed rows, each led by an accent icon. The checksum command sits in Windows, Mac and Linux tabs (a segmented control that opens on the visitor's own system, three equal names on phones). From 992px the installer's disk page stands beside the steps as a real screenshot that opens in the lightbox.
- **Without JavaScript** every step stacks: a note says the questions can't run, every installer is listed, and the USB step shows each system's command. The step bar, Back and Next, and the question panes are hidden. If `site.js` never runs, `boot.js` adds `js-late` after 4s and the page shows the same.
- A step's how-to ("How do I check?") is a fold like the every-build list: a tint panel, l radius, its icon turning accent when open.
- The Secure Boot notice (NVIDIA downloads only): inside the download, a `--tint-accent` box at l radius, titled with an accent icon; the blue screen's choices in order, in bold, with muted caret icons between them. Not pills: nothing in it can be pressed.

### Command
- A pill-shaped panel holding one line of mono text and an accent Copy pill at the right end. Copy squares up when pressed, says "Copied", and sets off a small burst of blue dots. Below 560px it wraps and the Copy button goes full width.

### Navigation
- **One bar on every page (owner, 2026-12-05):** sticky and frosted, like DMS's, and the same on every page: only the screen's width changes it, never the page's content. On the left the mark and the name, then the site's pages as workspace pills (Home, Features, Guide, Switching, Progress), each with its dock icon, the one you're on filled accent. Beside them the section you're in, like a focused window's title; on pages with sections it opens a frosted "On this page" list to jump between them, and it shortens with an ellipsis before anything else gives way. Then Search, quick settings (light or dark only) and Download. By width: at 1340px and under Search loses its label and Download leaves the bar (it's in the dock); at 1060px the name goes; at 920px the other pages show by icon only (named on hover and to screen readers); at 760px the pills leave the bar for the dock and the name comes back. No clock.
- **The dock:** the same pages, same order and icons as the bar's pills, then Download, the terminal and GitHub. Always on screen, 76px tall (66px on phones, where it spans the width and its icons share it). It magnifies under a mouse. On a phone, sliding a finger along it shows each icon's name 38px above the finger; letting go on one opens it, a plain tap works as usual. Content keeps clear of it with body padding.
- **No interactive welcome guide on phones (owner, 2026-12-05):** it isn't designed for them. At 760px and under, and on a touch phone turned sideways, `.desk-only` hides Take the tour, Try it in your browser and the guide's frame; `/guide/` keeps the guide as text.
- **Between pages (owner, 2026-12-05):** the site is one document. Astro's client router (`<ClientRouter />`) swaps the page inside it with one 0.35s crossfade, while the bar, dock and notice hold still (named layers). The next page's wallpaper, hero picture and first screenshot are decoded before the swap, and the look, wallpaper and frost are set on the new page before it shows, so nothing arrives late, unblurred or rebuilt. Never name the wallpaper or its frost: named layers are drawn over the rest of the page and hide the new content. `site.js` sets each page up in `page()` and takes the last one down: window and document listeners go through its `addEventListener` and `onDoc`, and anything async checks `ctl.signal`. Links that don't lead to a page of the site take `data-astro-reload`. Arriving (`html.arrived`), the bar, dock and hero logo don't replay their entrances; only what's below the first screen (`.wait`) arrives as you reach it.
- **Icons are never widowed:** an icon never sits alone on a line at the top of its container. It leads a line (a window's title line: icon and name; a settings row; a picker card's name) or sits beside its text.

### Hotspots and spot cards (signature)
- Numbered accent circles (34px, 28px on small screens) placed on the real desktop screenshot. A ring pings around each one. Pressing one grows it, inverts it to text-on-ground, and opens a frosted spot card (xl radius, e3) that names the part and explains it. Chips under the screenshot open the same cards.

### Pictures and lightbox (signature)
- Every screenshot sits in an xl frame with e3 and opens in a full-screen lightbox: the picture grows out of its frame while the frosted backdrop fades in, and on close shrinks back into the frame of the last one shown (a view transition, `.zooming`). On hover the picture scales up 2.5% and a frosted round expand badge appears. The lightbox has a frosted backdrop and round previous, next and close buttons (`.lb-close`: never `.close`, the closing section's class). It walks through every picture on the page in order, and behind it the page scrolls smoothly to each one, so the wallpaper changes with the sections. On close, the last picture glows accent twice and goes out. A click anywhere but the picture or a button closes it.

### Motion
- Curves come from guide.css: `--ease` for state changes, `--ease-out` for things arriving, `--back-out` and `--spring-fast` for springs, `--fx` for fades.
- Each section arrives once as you reach it, in a way that suits its content: headings and leads rise and clear; lists (finder rows, settings tiles, principles) cascade 45ms apart; pictures and the playground lift from 94%; the recovery steps arrive in order and draw an accent rule. The hero rises in on load. The hero screenshot grows from 86% as it scrolls into view where scroll timelines exist.
- The mark moves only in BRAND.md's scenarios, played by `site.js` on the parts `Mark.astro` groups (ring, dots, orbit, comets, core):
  - **Boot, then Drift:** the hero mark, on a fresh load only (arriving from another page it's already built and drifting). Its Now, Next and Before labels each point at a comet with a thin accent line that follows the comets as they turn; past halfway, a pointer moves to the comet arriving, and when the comets lock into place every pointer stands straight. Labels arrive at 1.1s. Clicking a label flings you to its chapter: the comets spin a full turn while the page sweeps there, fast in the middle and settling at the end (a wheel or touch stops it; reduced motion jumps).
  - **Hover flick:** the nav mark, 120° with back-out.
  - **Update step and Rollback:** the versions dial, with a 5° settle, the top-right dot lit and one center pulse. The dial arrives with one update step; its labels point the same way as the hero's.
  - **Now, Next and Before appear in two places only (owner, 2026-12-05):** the hero and the update dial. The other chapters open on words alone, and the bar names the home sections Desktop, Updates and Way back.
  - **Self-repair:** the health check. Each dot lights as one of its four checks passes.
  - **Cycle:** the small mark while the lightbox picture or the guide frame loads.
  - Not used on the site: AI thinking, Progress, Unlock, Sleep and Shutdown. None of them has a moment on the site that means the same thing.
- The back-out overshoot is the brand's own hover and landing curve, so the detector's bounce-easing advisory is expected. The Make it yours miniature sizes and rounds in `cqi` so it scales with its frame; those values sit off the type and radius scales on purpose.
- Everything decorative runs only under `prefers-reduced-motion: no-preference`. Without JavaScript nothing is hidden.

## Do's and Don'ts

### Do:
- **Do** change tokens in `system_files/usr/share/oni-blue/guide/guide.css` and rebuild. The site picks them up through `pull-from-os.mjs`.
- **Do** use the role variables (`--bg`, `--panel`, `--text`, `--muted`, `--accent`, `--accent-ink`) so each component works in light and dark.
- **Do** make anything you can press a pill that squares up while pressed (12px for buttons, 9px for chips).
- **Do** group related rows with 2px seams inside one 21px clip.
- **Do** use e1 to e4 by size and importance: e4 only for the biggest windows.
- **Do** frost floating surfaces with a blurred translucent panel and a hairline inset edge.
- **Do** put every animation behind `prefers-reduced-motion: no-preference`.
- **Do** show real screenshots in framed windows that open in the lightbox.

### Don't:
- **Don't** define colors, radii, shadows, fonts or curves in `web/`. `os-tokens.css` and `public/os-fonts/` are generated.
- **Don't** add a second accent hue. The guide's gold and violet are for its demos only.
- **Don't** put borders around cards or list rows. Use tonal panels and seams.
- **Don't** set Plex Sans Light below about 1.5rem.
- **Don't** add a shadow, glow or gradient to the mark.
- **Don't** hide content until JavaScript runs.
