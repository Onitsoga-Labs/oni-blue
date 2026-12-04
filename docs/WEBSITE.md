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
| `images/` | Installer ISOs, each with a `.sha256` | Every build of the last 7 days |
| `media/` | Pictures and videos | Until deleted |
| `brand/` | Logos, icons and wallpapers | Until deleted |

R2 has no real folders: a folder appears with its first file. Add one by hand (up to
300 MB; use rclone for more), from `web/`:

```bash
npx wrangler r2 object put oni-blue/media/name.webp --file name.webp --remote
```

## How ISOs get there

1. `build.yml` publishes an image. Only if it passed the boot test (`:stable`) does it
   call `iso.yml`.
2. `iso.yml` builds the installer with `scripts/make-iso.sh` (x86_64 only).
3. `scripts/upload-iso.sh` uploads `images/oni-blue-dx-<version>-x86_64.iso` and its
   checksum, then deletes everything in `images/` older than 7 days.

Many builds in one day are all kept. The cleanup runs only after a good upload, so if
builds fail for a week, the last good ISOs stay on the download page. (An R2 lifecycle
rule would delete them, so there is none for `images/`.)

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
| Build watch paths | `web/*`, `docs/*`, `branding/*`, `README.md` |

A push that changes only `web/` builds no OS image (`build.yml` skips it).

## Working on the site

```bash
cd web && npm ci && npm run dev
```

| Command | What it does |
|---|---|
| `npm run check` | Builds the site and runs the tests |
| `npm run preview` | Runs it as Cloudflare does, with an empty local bucket (add test files with `wrangler r2 object put … --local`) |
| `CLOUDFLARE_ACCOUNT_ID=… npm run deploy` | Deploys by hand |

The site reads the repo, so it doesn't drift: the welcome guide and the switching pages
come from [`GUIDE.md`](GUIDE.md) (renaming a "Coming from …" heading fails the build),
screenshots from `images/showcase/`, the logo and sky from `branding/`, and the public
board link from the README. The home and features pages are written by hand in
`web/src/pages/`; update them when a feature changes.

The download page is filled from the bucket on each visit (`web/worker/`), so a new ISO
shows up with no deploy. `/download/latest` always points at the newest.

## Search engines

Each page has its own title, description, canonical address, social card and structured
data; there's a sitemap, `robots.txt` and `llms.txt`. The site sets no cookies and runs
no analytics. To see how it ranks, add the domain in Google Search Console and submit
`https://oniblue.onitsoga.com/sitemap-index.xml`.

## Changing the address

`web/astro.config.mjs` (`site`), `web/wrangler.jsonc` (`routes`, `FILES_URL`), the
bucket's custom domain in R2, and this page. Redirect the old address to the new one.
