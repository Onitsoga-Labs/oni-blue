# The website and the download bucket

| What | Where |
|---|---|
| Website | <https://oniblue.onitsoga.com>: Cloudflare Worker `oni-blue-web`, code in `web/` |
| Downloads and other public files | R2 bucket `oni-blue`, public at <https://files.oniblue.onitsoga.com> |
| Cloudflare account | Onitsoga Labs |

## The bucket

**Everything in it is public.**

| Folder | What | Kept |
|---|---|---|
| `images/` | Installer ISOs, each with a `.sha256` | The newest build of each image and architecture |
| `media/` | Pictures and videos | Until deleted |
| `brand/` | Logos, icons and wallpapers | Until deleted |

R2 has no real folders: a folder appears with its first file. Add one by hand (up to
300 MB; use rclone for more), from `web/`:

```bash
npx wrangler r2 object put oni-blue/media/name.webp --file name.webp --remote
```

## How ISOs get there

1. `build.yml` publishes the images, every night at 06:00 UTC and when run by hand (not
   on a push). Each image that passed its boot test (`:stable`) gets an installer from
   `iso.yml`: `oni-blue-dx`, `oni-blue-dx-nvidia` and `oni-blue-dx-nvidia-legacy` for
   x86_64, and `oni-blue-dx` for aarch64.
2. `iso.yml` builds the installer with `scripts/make-iso.sh --no-vm`, as root on the
   runner (on your own PC it builds in a VM instead). The live system is always DX;
   `PAYLOAD` is the image it installs.
3. `scripts/upload-iso.sh` uploads `images/<image>-<version>-<arch>.iso` and its
   checksum (the checksum first). It deletes nothing. `IMAGE` (default
   `oni-blue-dx`) and `ARCH` (default `x86_64`) set the name. The image is an edition
   (`oni-blue-dx`, later `oni-blue`), with `-nvidia` or `-nvidia-legacy` for NVIDIA's
   driver or `-asahi` for Apple Silicon Macs, and the arch is `x86_64` or `aarch64`. The
   download page reads the same pattern (`web/src/lib/editions.js`).

## How old ISOs leave

The website's Worker deletes them, on Cloudflare, with nothing on GitHub involved
(owner, 2026-12-09: "so we don't have to rely on GitHub"). Its cron trigger
(`wrangler.jsonc`, four times a day) runs `web/worker/prune.js`:

- For each image and architecture it keeps the newest build, by version number, and
  deletes older ones with their `.sha256`. `KEEP_BUILDS` in `wrangler.jsonc` sets how many
  stay (1, the owner's choice); the download page shows a table of builds when there are
  more than one.
- The newest build always stays, however old. If builds fail for a week, or an image
  stops being built, its last installer stays on the download page. An R2 lifecycle rule
  deletes by age and would empty the page, so `images/` has none. (The bucket keeps
  Cloudflare's own rule that ends unfinished multipart uploads after 7 days.)
- A `.sha256` whose ISO never arrived (a failed upload) goes after 2 days. One whose ISO
  is still uploading stays.
- It touches only names the download page reads (`parseKey` in `web/src/lib/editions.js`).
  Anything else in `images/`, and everything outside it, stays.
- Each run logs one line, `{"prune": {"listed": …, "deleted": […]}}`: Cloudflare dashboard
  → Workers → `oni-blue-web` → Logs. Tests: `web/test/prune.test.js` (part of `npm run
  check`).

To run the cron itself on your PC, from `web/`: put files in a local bucket (`npx wrangler
r2 object put oni-blue/images/<name> --local --file <file>`), start `npx wrangler dev
--test-scheduled`, and open `http://localhost:8787/cdn-cgi/handler/scheduled`. The
`/__scheduled` path from Cloudflare's docs gets the site's 404 page here. Tested this way on
2026-12-09 with three builds of each image: it kept the newest of each and a file that
isn't an installer.

A new deploy picks up a changed cron or `KEEP_BUILDS`. To clean up by hand, from `web/`:
`npx wrangler r2 object delete oni-blue/images/<name> --remote`.

A pull request that changes the installer builds the ISO too, and uploads nothing. To
build and upload by hand: GitHub → Actions → **build-iso** → Run workflow, on `main`.

## Keys and tokens

Save these in the password vault.

| Name | What it is | Where it lives | Save it? |
|---|---|---|---|
| R2 Access Key ID and Secret Access Key | Lets GitHub upload ISOs. You make it once (below) | GitHub secrets `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY` | **Yes.** Cloudflare shows the secret once |
| R2 S3 endpoint | `https://<account ID>.r2.cloudflarestorage.com` | Built by the upload script | With the key above |
| Cloudflare account ID | Not secret | GitHub variable `R2_ACCOUNT_ID` | With the key above |
| Image signing key and password | PCs refuse updates not signed with it (docs/RELEASES.md) | GitHub secrets `SIGNING_SECRET`, `SIGNING_PASSWORD`; `scripts/setup-signing.sh` leaves a copy in `output/signing/` | **Yes, above all.** GitHub never shows it again |
| Turnstile secret | The contact form's spam check: the shared Onitsoga Labs widget's secret | Worker secret `TURNSTILE_SECRET` on `oni-blue-web`; the same value as on the mailer and Dice Linked | Already saved with those |
| Contact inbox | Where the contact form sends | Worker secret `CONTACT_TO` on `oni-blue-web`, so the address stays out of this public repo | No |
| Pirsch identification code | Tells Pirsch which site a visit is for. Public: every page sends it | `PIRSCH.code` in `web/src/lib/count.js` | No |
| Cloudflare's build token | Used by auto-build | Made and kept by Cloudflare | No |
| `GITHUB_TOKEN` | Made by GitHub for each run | Nowhere | No |

### Make the upload key (once)

1. Cloudflare dashboard → Onitsoga Labs → **R2 object storage** → **Manage API tokens**
   → **Create API token**.
2. Permission **Object Read & Write**, applied to the bucket `oni-blue` only.
3. Save the Access Key ID and the Secret Access Key in the vault.
4. Run this and paste the two values:

```bash
scripts/setup-r2.sh
```

Until then the ISO is built and not uploaded, with a warning on the run.

## How the website deploys

Cloudflare builds and deploys it by itself (Workers Builds, set on the Worker under
**Settings → Build**):

| Setting | Value |
|---|---|
| Repository, branch | `Onitsoga-Labs/oni-blue`, `main` |
| Root directory | `web` |
| Build command | `npm run build` |
| Deploy command | `npx wrangler deploy` |
| Build watch paths | `web/*`, `docs/*`, `branding/*`, `README.md`, `Containerfile`, `system_files/*` |

`Containerfile` and `system_files/*` are new (2026-12-05; `system_files/*` replaces
`system_files/usr/share/oni-blue/guide/*`): change them in the dashboard. The site reads
shortcuts, defaults and commands from there (see Staying in sync), so without them a change
on the OS side alone won't reach the site until something in `web/` changes.

A push to `main` builds no OS image; that waits for the nightly build or a manual run.

Files under `/_astro/` have hashed names and a year's cache (`web/public/_headers`). An
address with no file goes to the Worker, which sends the 404 page with `no-store`
(`notFound` in `web/worker/index.js`, tested in `web/test/notfound.test.js`). Before
2026-12-09, Cloudflare sent that page itself and it took the year's cache too. A browser
that asked for a new script while a deploy was still spreading then kept the 404 for a
year, and that page's scripts stayed broken for it.

## Working on the site

```bash
cd web && npm ci && npm run dev
```

| Command | What it does |
|---|---|
| `npm run check` | Builds the site and runs the tests |
| `npm run preview` | Runs it as Cloudflare does, with an empty local bucket (add test files with `wrangler r2 object put … --local`) and a contact form that sends nothing (below) |
| `CLOUDFLARE_ACCOUNT_ID=… npm run deploy` | Deploys by hand |

### Contact form

`/contact/` sends each message to the owner's inbox as one email, through Cloudflare Email
Sending, the way Dice Linked and Love Allergy do it. Nothing is stored. The page is a plain
file; `web/worker/contact.js` answers `/api/contact`:

- `GET` says whether the form is on, with the Turnstile site key.
- `POST` checks, in order: the request comes from this site's own page, the form is on, the
  fields, the hidden field only bots fill in (filled: it answers "sent" and sends nothing),
  3 messages a minute per IP (`CONTACT_LIMIT`), then Turnstile. It sends from
  `no-reply@onitsoga.com`, with Reply-To set to the sender's address when they give one.

Turnstile, Cloudflare's spam check, loads only once the visitor starts writing, so opening
the page contacts no one else. The page says Cloudflare sees the visitor's IP address.
`public/_headers` allows `challenges.cloudflare.com` for scripts and frames on every page:
the site is one document under the client router, so the first page's policy covers the
rest.

**Turning it on (once).** Until both secrets are set, the page says the form isn't working
and sends people to GitHub issues.

1. Cloudflare dashboard → Onitsoga Labs → **Turnstile** → the shared widget, "Onitsoga
   mailer" (Dice Linked's and the mailer's; its site key is `TURNSTILE_SITE_KEY` in
   `web/wrangler.jsonc`) → add `oniblue.onitsoga.com` to its hostnames. Done 2026-12-07.
2. In `web/`, set the widget's secret key, then the inbox address. Both set 2026-12-07.

```bash
npx wrangler secret put TURNSTILE_SECRET
```

```bash
npx wrangler secret put CONTACT_TO
```

Nobody has to copy the secret key by hand: Cloudflare's API returns it with the widget
(`GET /accounts/<account>/challenges/widgets/<site key>`, field `result.secret`), and
Wrangler's own login can read it (`npx wrangler auth token`). On 2026-12-07 it went from
there straight into `wrangler secret put` through a pipe, without being shown, and
Cloudflare's siteverify then answered `invalid-input-response` for a dummy token (a wrong
secret gets `invalid-input-secret`). `GET /api/contact` answers `{"on": true, …}` once the
Worker has everything it needs.

The `send_email` binding needs onitsoga.com onboarded in Cloudflare Email Service on this
account, which it already is (Dice Linked sends from it).

**Trying it locally.** `npm run preview` runs the Worker on localhost with Turnstile's test
keys, which always pass, and wrangler writes each email to `web/.wrangler/tmp/email/`
instead of sending it. The script's `--local-upstream` keeps the request's address on
localhost; without it wrangler dev hands the Worker the live address and the form says it's
off. `node --test test/contact.test.js` covers the checks.

### Staying in sync

The site reads the repo, so it doesn't drift. Before every build and dev run,
`web/scripts/pull-from-os.mjs` takes four things from the OS (all gitignored in `web/`):

- The welcome guide app (`system_files/usr/share/oni-blue/guide/`), served at
  `/guide-app/` and framed on `/guide/`. Its inline theme script moves to `theme.js`,
  since the site allows no inline scripts.
- The guide's design tokens (DMS 2.0's colors, shapes, motion) into
  `web/src/styles/os-tokens.css`. Light mode follows the visitor's system.
- The desktop's fonts (Atkinson Hyperlegible Next and Mono, IBM Plex Sans Light), and Outfit, the boot screen's face, for the name, into
  `web/public/os-fonts/`.
- The wallpapers (`branding/wallpapers/`), rendered to WebP at three widths, and the
  colorful ones the site uses from the installer's set
  (`installer/files/usr/share/oni-blue/wallpapers/inspired/`, listed in
  `web/src/lib/walls.js`), into `web/public/os-walls/`. Each section of a page shows one.

While it builds, `web/src/lib/os.js` reads facts from the OS's own files, so no page types
them by hand:

| What | From |
|---|---|
| Fedora version | `Containerfile` (`ARG FEDORA_VERSION`) |
| Window opacity | `system_files/etc/skel/.config/dms/settings.json` (`hyprlandWindowOpacity`) |
| Wallpaper interval | `system_files/etc/skel/.local/state/dms/session.json` (`wallpaperCyclingInterval`) |
| Every keyboard shortcut | `system_files/etc/skel/.config/hypr/dms/binds.lua` |
| Every `ujust` command | `system_files/usr/share/oni-blue/just/oni-blue.just` |

The text guide on `/guide/`, the switching pages and the home page's questions
come from [`GUIDE.md`](GUIDE.md) (renaming a "Coming from …" heading fails the build),
screenshots from `images/showcase/`, the logo from `branding/`, and the public
board link from the README. The home and features pages are otherwise written by hand in
`web/src/pages/`; update them when a feature changes.

Change the guide, its tokens, the fonts, the wallpapers or any of those files in the OS,
never in `web/`. If something moved so a script can't find it, the build fails with a
message saying what.

After every build, `web/scripts/caps.mjs` writes the name in capitals (ONI BLUE), in the
boot screen's font, on the built pages (`web/src/lib/caps.js`, which the Worker also runs on
the download list it adds). Then two checks run, and either one stops the deploy:

- `web/scripts/check-sync.mjs`: every link into the repo on GitHub points at a file that
  exists; every shortcut the site shows is bound in `binds.lua`; every `ujust` command it
  shows is a recipe; every link to the site from the OS, the docs or the README reaches a
  page; the editions match the README's Editions table; every result in the site's
  launcher (`/search.json`) opens a page and a section that exist.
- `web/scripts/check-glass.mjs`: the Frost Rule in `web/DESIGN.md`. Anything see-through
  is frosted glass, never plain transparency, and the blur survives the build.

The download page is filled from the bucket on each visit (`web/worker/`), so a new ISO
shows up with no deploy. The Worker groups the files by image and arch, and the page's
wizard (computer, graphics, then the download and the USB stick, like the installer)
shows the group that matches. The editions
and computers it knows are in `web/src/lib/editions.js`: a new edition or architecture
appears as soon as its first file lands, and only a new kind of computer needs a change
there. `/download/latest` points at the newest Oni Blue DX for x86_64;
`/download/latest?image=oni-blue&arch=aarch64` picks another group.

## Search engines

Each page has its own title, description, canonical address, link preview and structured
data; there's a sitemap, `robots.txt` and `llms.txt`. The site sets no cookies; it counts
visits with Pirsch (Counting visits, below). To see how it ranks, add the domain in Google Search Console and submit
`https://oniblue.onitsoga.com/sitemap-index.xml`.

**Titles and descriptions.** A page passes its title without the name, such as
`title="Contact"`, and `Base.astro` adds " | Oni Blue" in the tab and in search results.
A title with the name in it stays as it is. Link previews show the title without the
suffix, because `og:site_name` already carries the name. Search results cut titles past
about 60 characters and descriptions past about 160, so the build fails when a page goes
over (`test/og.test.js`).

**Link previews.** Every page shares its own picture, `/og/<page>.jpg`, drawn at build time
by `src/lib/og.js`. It shows one of the page's wallpapers, a frosted window with the logo,
the bar's Download button, and the page's own h1 and lead. Each picture is 1200 × 630, the
size Facebook, LinkedIn, X, Slack, Discord and WhatsApp show without cropping. The text is
drawn as outlines from IBM Plex Sans and the name's own font with opentype.js, so the
picture comes out the same on any build machine. A new page needs an entry in `CARDS`,
and the build fails without one. The card's title must also match the page's h1. Leads
longer than two lines fail the build as well. Check a live page with
[opengraph.xyz](https://www.opengraph.xyz), [Hey Meta](https://www.heymeta.com) or
[Iframely's debugger](https://debug.iframely.com); none of them needs an account.
Platforms keep a preview for days. Facebook's Sharing Debugger and LinkedIn's Post
Inspector can fetch it again, but both need a sign-in.

## Counting visits

The site counts visits with [Pirsch](https://pirsch.io), which uses no cookies and keeps
no IP addresses (owner, 2026-12-11). The counts are in Pirsch's dashboard.

- **What's sent.** A page view for each page you land on, and the events in
  `web/src/lib/count.js` (`EVENTS`). The privacy page (`/privacy/`) shows that list as its
  table, so a new event appears there by itself. The build fails if the code sends an event
  that isn't in the list, or the list has one that nothing sends (`test/count.test.js`).
- **What's never sent.** Anything typed (search, sums, the contact form), the download page's
  guess at the visitor's graphics, the light or dark choice.
- **Who isn't counted.** Copies of the site at another address (the dev server, a preview),
  and browsers with Pirsch's own opt-out key set. Then Pirsch's script isn't loaded at all.
  Everything else follows Pirsch's defaults: Do Not Track and Global Privacy Control change
  nothing, and the site has no opt-out switch (owner, 2026-12-11).
- **Leaving your own visits out.** On each of your browsers, open the site, then the
  browser console (F12), and run `localStorage.setItem('disable_pirsch', '1')`. To count
  that browser again, run `localStorage.removeItem('disable_pirsch')`.
- **How it loads.** `web/src/scripts/count.js` adds Pirsch's script, `pa.js`, once per page
  you land on, and each run sends that page's view. Pirsch's own history tracking stays off:
  under Astro's client router it would file each page under the previous page's title.
  Its link and download tracking stays off too. `count.js` catches clicks on the document,
  so pages swapped in later work without setup and a download counts once.
- **A new event.** Add it to `EVENTS` with a plain `when` and `sends`, then call
  `count('Name', { key: value })` from `count.js` or `site.js`. Meta values are short strings.
  Never put typed text in them.
- **Watching events.** In the browser console run `sessionStorage.setItem('oni-count', 'log')`.
  Every event is then logged, with the reason when it isn't sent (on `localhost` that's
  `copy`).
- **Not counted here.** Downloads straight from `/download/latest` or the bucket, such as
  links in the README or on GitHub, never load a page. Cloudflare's traffic numbers for
  `files.oniblue.onitsoga.com` include those.
- **Content-Security-Policy.** `public/_headers` allows `https://api.pirsch.io` in
  `script-src` and `connect-src`; the test checks it.

## Changing the address

`web/astro.config.mjs` (`site`), `web/wrangler.jsonc` (`routes`, `FILES_URL`), the
bucket's custom domain in R2, the site's domain in Pirsch, and this page. Redirect the old address to the new one.
