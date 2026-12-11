# How Oni Blue is released

Every night at 06:00 UTC, and when run by hand (GitHub → Actions → **build-image** →
Run workflow, on `main`), GitHub builds Oni Blue DX for **x86 and ARM**, and its two
NVIDIA images for x86 (`.github/workflows/build.yml`). A push to `main` doesn't start a
build; pull requests are built and tested but publish nothing.

| Image | For | Architectures |
|---|---|---|
| `oni-blue-dx` | AMD and Intel graphics, and NVIDIA on the open-source driver | x86, ARM |
| `oni-blue-dx-nvidia` | NVIDIA's driver (open modules): GTX 16, RTX 20 and newer | x86 |
| `oni-blue-dx-nvidia-legacy` | NVIDIA's 580 driver: GTX 900, GTX 10 and Titan V | x86 |

The NVIDIA images are DX plus Universal Blue's signed driver (`nvidia/`, MAINTAINING →
NVIDIA images). `ujust graphics` switches a PC between them.

1. **Build.** Both architectures build natively on GitHub's own x86 and ARM machines.
   The build runs its checks (packages, services, the splash, `bootc container lint`).
   If any check fails, nothing is published.
2. **Boot test.** Each x86 image boots in a throwaway VM (bcvk) and runs its own
   self-test (`/usr/libexec/oni-blue/self-test --ephemeral`, `scripts/boot-test.sh`).
   The NVIDIA images boot there without an NVIDIA card, as on a PC whose card isn't
   used yet.
3. **Publish** to `ghcr.io/onitsoga-labs/<image>`, DX as one image for both
   architectures. Each image gets these tags:

| Tag | What it is |
|---|---|
| `:testing`, `:testing-YYYYMMDD` | Every build that passed its checks. For VMs and brave testers |
| `:stable`, `:stable-YYYYMMDD` | A `:testing` build that also passed the boot test. **PCs use this** |
| `:<commit>` | Every published build, to go back to any day |
| `:latest` | Same as `:testing`, for older test setups |

If an image's boot test fails, its `:testing` still updates but its `:stable` stays on
the last good build; the other images go on. GitHub emails the repo owner when a run
fails.

Every `:stable` image on `main` also gets an installer ISO on the
[download page](https://oniblue.onitsoga.com/download/), kept until a newer one replaces it
([WEBSITE.md](WEBSITE.md)): one per x86 image, and DX for ARM. The live system on every
stick is DX (it starts on any graphics card); only the image it installs differs. Both
architectures build as root on GitHub's runners (`make-iso.sh --no-vm`). ARM's ISO is
new, so a failure there doesn't fail the run. There's no ARM boot test yet: ARM's
`:stable` follows the x86 boot test.

## Release notes

After an update, a PC says what changed. The notes come with the image, so the PC
downloads nothing extra.

- **A commit subject is a release note.** Write it for the person at the PC, as
  "Area: what changed" ("Dock: toolbox apps can be pinned"). Subjects that start with
  `Build:`, `Test VM:`, `CI:`, `README:`, `Installer:` or `Docs:` stay out, and so do
  merges and `WIP`. Only commits that change `system_files/`, `build_files/`,
  `Containerfile` or `nvidia/` count, since nothing else reaches a PC.
- **Notes are grouped by build.** `scripts/release-notes.sh` writes
  `system_files/usr/share/oni-blue/release-notes.json` (gitignored): this build first,
  then each earlier published build with the commits since the one before it, 30 groups
  at most. `scripts/build.sh` runs it before every local build and CI's "Release notes"
  step before every image build. CI checks out the full history (`fetch-depth: 0`).
  `scripts/release-notes.sh -` prints the file.
  - The earlier builds come from GitHub: build.yml runs on `main` whose `publish` job
    passed. The version is rebuilt from the run number and the day its x86 Version step
    ran. This needs the job's `actions: read` permission and `GITHUB_TOKEN`.
  - A build whose commit isn't in the history any more (it was rewritten) drops out.
  - Notes older than the oldest build found go one group per day (`day`). So does
    everything when GitHub can't be asked: local builds, or the API failing. Then the
    newest day stands for this build.
- On the PC, `oni-whats-new.service` runs `/usr/libexec/oni-blue/whats-new login` at
  login. It compares version numbers, never commits, so a rewritten history or notes
  that dropped off the list can't make old notes look new.
  - When the running version is newer than the one the account last saw, DMS shows a
    notification with up to 3 notes from the builds in between and a **What's new**
    button, which opens the window (our DMS plugin `oniWhatsNew`).
  - A new account gets no notification.
  - On an older version (a rollback) it says nothing and keeps the newer one, so going
    forward again says nothing either.
  - The version seen is in `~/.local/state/oni-blue/whats-new.json`.
  - Checked offline by `scripts/test-whats-new/run.sh`.
- **An update that waits for a restart** gets its own notification, once:
  "Update ready: restart to finish", the new version, up to 3 of its notes, and
  **What's new** and **Restart…** buttons. **Restart…** opens DMS's power menu, so
  nothing restarts until the person picks Reboot there. ostree writes
  `/run/ostree/staged-deployment` whenever something stages an update: the nightly
  `rpm-ostreed-automatic.timer`, DMS's Software updates → **Install**, `rpm-ostree
  upgrade` or `bootc upgrade`. `oni-update-ready.path` sees that and starts
  `oni-update-ready.service` (`whats-new ready`), which also runs at login. The last
  update it announced is in `~/.local/state/oni-blue/update-ready.json`. A deployment on
  the same image (`rpm-ostree install`, boot options) or an older version (`rpm-ostree
  deploy`) gets no notification. While a
  notification waits for an answer, a newer update gets none: the open one already says
  to restart, and its **What's new** button reads the newest notes.
- The window shows the version you run under its title. An update that waits for a
  restart comes first, by number ("ONI BLUE 45.20261207.91 installs the next time you
  restart."), with the notes of its builds newer than the one running (read from that
  deployment on disk; none from an image before 2026-12-08). A deployment on the same
  image (`rpm-ostree install`, boot options) isn't another version, so it gets no
  section. Then the newest 5 builds (owner, 2026-12-08), each under its number, or its
  date for a day of older notes. The launcher's **What's new** entry and
  `ujust whats-new` show the same list.
- **Fedora's updates.** Most nightly builds bring only Fedora's package updates and no
  commit of ours, so the notes alone would say nothing about them. Each image also
  carries `/usr/share/oni-blue/packages.json`, written at the end of its build
  (`build_files/build.sh`, and `nvidia/build.sh` for the NVIDIA images) by
  `/usr/share/oni-blue/updates/oni_updates.py write`:
  - every source package in the image and its version;
  - Fedora's security advisories whose fix the image has: id, severity, day, the fixed
    versions and the CVE numbers. They come from Fedora's update metadata (`dnf advisory
    info --installed --security`), the data Fedora's update system (Bodhi) publishes,
    read with a throwaway dnf cache so none of it stays in the image. If it can't be
    read, the build goes on, the file says `"security": null`, and GitHub shows a warning.

  The PC compares two of these files, both on disk, so nothing is downloaded and every
  build in between counts:
  - at login, the packages saved at this account's last login
    (`~/.local/state/oni-blue/packages.json`), else the deployment the PC ran before;
  - for an update waiting for a restart, the running version and the staged one.

  A security fix counts when its fixed version is newer than what the PC had and not
  newer than what it gets: fixes the PC already had, packages that didn't change or went
  back to an older version, and new packages bring none. Versions compare the way rpm
  compares them (checked against rpm's own on 1,156 pairs).
  - **The window** gets a group for the waiting update ("Also in this update") and one
    for the running version ("System updates in this version", since which version).
    Security fixes come first, worst first, with up to 3 CVE numbers per package. Then
    the packages people know by name with their versions (Linux kernel, Mesa, NVIDIA
    driver, firmware, PipeWire, Hyprland, DMS, Quickshell, systemd, listed in
    `oni_updates.py`), then how many others were updated. These lines are translated;
    package names aren't.
  - **The notifications** ("ONI BLUE updated", "Update ready") start with "Security
    fixes: …" when there are any. After an update with security fixes and no notes,
    the login notification still comes, with just that line. Other package updates
    alone bring no notification: they're in the window.
  - What that login found is kept in `~/.local/state/oni-blue/updates.json` for the window.
  - Flatpak apps (Firefox, Steam and others) update on their own and aren't in it.
- **Where the version number shows:** under What's new's title, fastfetch's **Version**
  line, `rpm-ostree status`, and `/usr/lib/os-release` (`VERSION`, `IMAGE_VERSION`).
  It's `<fedora>.<date>.<run>`, for example 45.20261206.90: Fedora 45, built on
  6 December 2026 (UTC), GitHub build 90. MAINTAINING → Software updates → Version label.
- The notes stay in English; the window says so when the PC uses another language. Its
  headings and the lines about Fedora's updates are translated.

## Make the image public (one-time, owner only)

New GitHub packages start private, and then PCs can't download updates. Open each
package ([oni-blue-dx](https://github.com/orgs/Onitsoga-Labs/packages/container/package/oni-blue-dx),
[oni-blue-dx-nvidia](https://github.com/orgs/Onitsoga-Labs/packages/container/package/oni-blue-dx-nvidia),
[oni-blue-dx-nvidia-legacy](https://github.com/orgs/Onitsoga-Labs/packages/container/package/oni-blue-dx-nvidia-legacy))
→ **Package settings → Change visibility → Public**. Until then the publish job ends
with "An image is private" (it still signs everything first). Check it worked with
`skopeo inspect docker://ghcr.io/onitsoga-labs/<image>:stable` (no login needed).

## Signing (one-time setup, owner only)

Images are signed with [cosign](https://docs.sigstore.dev/) once a key exists. The key is
a secret, so the owner makes it on their own PC, once:

```bash
scripts/setup-signing.sh
```

It makes the key pair (in a throwaway cosign container), saves the private key and its
password as the `SIGNING_SECRET` and `SIGNING_PASSWORD` repository secrets (with `gh`),
and writes the public key to `system_files/etc/pki/containers/oni-blue.pub`. Commit that
file. The private key stays in `output/signing/` (never committed): move it to a password
manager, then delete it.

From the next build on:

- CI signs every published image (only the Sign step sees the key).
- The image ships `/etc/containers/policy.json`: every image under
  `ghcr.io/onitsoga-labs` must carry this signature (`build_files/build.sh`). One key signs
  every edition (DX, the base edition, the Asahi ones), so a new edition needs no new key:
  its workflow signs with the same `SIGNING_SECRET`.
- The installer writes the new system's origin as `ostree-image-signed:docker://…`, so
  `bootc upgrade` and rpm-ostree follow that policy. (bootc's default,
  `ostree-unverified-registry:`, skips it.)
- A build with no key fails instead of publishing an unsigned image.

Two traps, both found 2026-12-04 when every update failed with "rpm-ostree: exit status 1"
in DMS:

- **The policy's top-level `default` must not be `insecureAcceptAnything`.** rpm-ostree and
  bootc refuse a signed origin then ("containers-policy.json specifies a default of
  `insecureAcceptAnything`; refusing usage"). Ours is `reject`, and each transport allows
  everything else through its `""` scope, so podman, toolbox and distrobox work as before.
- **Sign in cosign's classic format** (`--new-bundle-format=false
  --use-signing-config=false`). cosign 3 otherwise stores the signature as an OCI referrer:
  `cosign verify` passes, but PCs only read `sha256-<digest>.sig` tags and report "A
  signature was required, but no signature exists". The Sign step fails if a `.sig` tag is
  missing.

The same message came back on 2026-12-08 (build 101) for a different reason: CI moved
`:stable` to the new build before signing it, and a PC that checked for updates in those two
minutes saw an unsigned image. Trying again a few minutes later worked. Now the publish job
pushes each image under its commit only, signs it, and then copies it to `:testing` and
`:stable` (`skopeo copy --preserve-digests`, checked against the signed digest). Keep that
order.

A PC installed before both fixes can't update itself (its update path refuses). Once a fixed
image is on `:stable`, run once: `sudo bootc switch ghcr.io/onitsoga-labs/oni-blue-dx:stable`,
restart, then `sudo bootc switch --enforce-container-sigpolicy ghcr.io/onitsoga-labs/oni-blue-dx:stable`.

Losing the key means PCs refuse every new update. Keep the copy safe. To change keys:
ship an image signed with the old key that carries the new public key, then switch CI
to the new key.

Not yet: Keyless signing (GitHub's OIDC) can't be checked by `policy.json`, which
only matches Fulcio certificates by e-mail, and GitHub's are URIs.

## Keeping build tools current

Actions are pinned to exact commits so a hijacked tag can't change what runs.
[Renovate](https://github.com/apps/renovate) (install the app on this repo once) opens
updates for the pins and merges them itself when the build passes. The bcvk version is
pinned with its checksum in the workflow and updated by hand.
