# Oni Blue — Board brief

> Build Oni Blue, an atomic Linux desktop for everyone, especially people coming from Windows.

## What this board is for
Build Oni Blue: an atomic Linux desktop in the Universal Blue family. It is Hyprland + Dux Modular Shell (DMS) on Fedora Silverblue, with Bluefin's building blocks.

## Who it serves
- Everyone, especially people coming from Windows.
- Oni Blue DX adds developer tools.
- The owner is not an experienced Linux builder. They want low maintenance over control.

## The thing we are building
Two images from one repo (github.com/Onitsoga-Labs/oni-blue). Both build for x86_64 and aarch64.

| Image | Status | What it holds |
|---|---|---|
| `oni-blue-dx` | Primary, built first | Everything in Oni Blue, plus Docker, Podman, VS Code, devcontainers, VMs and dev CLIs |
| `oni-blue` | Later | A complete desktop with no developer tools |

## Ethos
**Check every card against it.**
- Ease of use.
- Easy for Windows switchers.
- Super stable.
- Fast.
- Secure.
- Low RAM, above all at idle right after first login.
- AI-forward, but provider-agnostic and loaded on demand.

## Stack and where the code lives
- **Base:** `quay.io/fedora-ostree-desktops/silverblue:45` + `ghcr.io/projectbluefin/common` + `ghcr.io/ublue-os/brew` (finpilot pattern).
- **Build:** BlueBuild (`recipes/recipe.yml`). The current plain `Containerfile` is a scaffold to replace.
- **Hyprland:** from the `nett00n/hyprland` COPR.
- **DMS:** from the `duxlabs/dms` and `duxlabs/dux-repo` COPRs.
- **System files:** `system_files/` is copied into the image. Shared files go under `/usr/share/oni-blue`.
- **CI:** `.github/workflows/build.yml`. Images on `ghcr.io/onitsoga-labs`.

## How to run it and test it
| Step | What it does |
|---|---|
| `scripts/build.sh` | Builds the image (rootful podman) |
| `scripts/make-disk.sh` | Makes `output/qcow2/disk.qcow2` |
| `scripts/run-vm.sh` | Boots it in QEMU. Test login: see `README.md`, "Testing in a virtual machine". Test disk only |
| In-build gates | `rpm -q` and `systemctl` checks, then `bootc container lint` |

**Builds are heavy.** One build at a time on the owner's machine. Say `busyFor` first.

## How we ship
- **Branches:** a branch per card, pull request to `main`. The owner merges.
- **Channels:** every passing nightly goes to `:testing`. A `:testing` build that boots in a VM is retagged `:stable`. Dated tags are kept.
- **Signing:** images are signed with cosign.
- **Locks:** lock only build tooling: Actions by SHA, BlueBuild `cli_version`, Fedora major. Renovate updates them.

## Decisions already made
- **Float everything.** Float the base and all packages. Never pin a package version to fix a break. Security patches must flow.
- **User apps live outside the image.** They update with no restart: Homebrew (Helium browser, AI CLIs, editors), Flatpak, our Claude Desktop updater. Only OS pieces (kernel, Hyprland, DMS, Ghostty) are in the image.
- **Browser:** the person picks browsers in the installer (only when it's online); Helium is picked first. The browser picker works with any Chromium or Firefox family browser.
- **Theming:** let DMS own theming (matugen). Do not hardcode themes such as Catppuccin.
- **App stores:** Bazaar, Homebrew and Gear Lever. No GNOME Software.
- **GNOME:** stays as a fallback session. GNOME-only services must not run in the Hyprland session. Trim GNOME later, a few pieces at a time.
- **Keybinds:** match Windows where Windows has one. Hyprland Lua config, so the DMS keybind editor owns them.
- **Docs:** `README.md` explains every decision to users. `docs/FEATURES.md` lists what ships. Keep both current and friendly.

## In scope and out of scope
- **In:** the recipe, packages, system files, CI, signing, ISO, VM tests, desktop defaults, self-protection, docs.
- **Out:** the owner's NixOS host config, password or bookmark extensions, NVIDIA (later, x86 only), work for other boards.

## Ready and done
**Ready** when the card names the files, the edition (DX, base or both), the arch, and how to test it.

**Done** when:
- the image builds;
- in-build checks and `bootc container lint` pass;
- the change works in a VM boot, when it touches boot, login or the desktop;
- README or FEATURES is updated, when users would notice;
- idle RAM is measured, when the change adds a service.

## Priorities
1. Unblock the BlueBuild conversion first.
2. Then a DX image that boots to Hyprland on x86 and ARM.
3. Safety gates (tests, channels, signing) before polish.
4. Polish before the base edition.

## Guardrails
- **Never name the private desktop benchmark** in files, commits, issues or cards. Refer to it as "the benchmark" only in chat with the owner.
- **Owner only:** never push to `main`, retag `:stable`, change signing keys or repo secrets, or publish a release without the owner.
- **Never add a layered RPM** where Flatpak or Homebrew fits.
- **Never add an always-on background service** without an idle RAM number.
- **Verify upstream facts** (repo names, COPRs, package names) before you build on them. They move often.
- **Stop and raise** when a change breaks rollback, signing or the update path.

## Team on this board
| Persona | Does here | Level | Brief |
|---|---|---|---|
| Forge | Image | Worker | Oni |
| Lumen | Desktop | Worker | Oni |
| Pilot | VM and hardware QA | Worker | Oni |
| Warden | CI, signing, release | Worker | Oni |
| Medic | Stability, idle RAM | Worker | Oni |
| Radar | Upstream and research | Worker | Oni |
| Scout | Triages and assigns | Coordinator | Shared |
| Nova | Reviews and may mark done | Orchestrator | Shared |
| Scribe | Keeps `README.md` and `docs/FEATURES.md` friendly | Worker | Shared |
| Clause | Checks licenses and redistribution: codecs, non-free tools (RAR, Steam), upstream trademarks and logos, GPL source obligations | Worker | Shared |
| Sentinel | Audits security and supply chain | Comment only | Shared |
| Mallory | Tries to break updates, rollback and signing | Comment only | Shared |
| Probe | Gives second opinions | Comment only | Shared |
| Pip | Reviews as a Windows switcher on first login | Comment only | Shared |

- **Finishing (owner, 2026-11-30):** Forge, Lumen, Pilot, Warden, Medic, Radar and Nova finish straight to Done with `complete`. Use Review only when a person must check or decide, or when part of the acceptance is unproven.
- **Not on this board:** Brick (Forge builds here) and Ledger.
- **Shared persona briefs were written for other products.** Lines about KanbanMCP paths, migrations, agent-docs or billing do not apply here. This section says what each does here.
- **Brief order:** workspace, then this board, then the persona. The narrower brief wins on how to work. The owner wins over all.
- **Sub-agents:** use the `oni-team` skill. Models up to Opus only. One build or VM boot at a time.
- **Labels:** `image`, `desktop`, `test`, `ci`, `release`, `stability`, `ram`, `research`, `upstream`, plus the built-in ones.

## People to ask
| Who | For |
|---|---|
| The owner (Ago) | Decides and merges |
| @Nova | Reviews |
| @Scout | Triages |
| @Forge | Owns the recipe |
| @Pilot | Proves it boots |

## How we know it worked
- Nightly builds stay green.
- `:stable` never ships a build that did not boot.
- Idle RAM after first login stays low and measured.
- Install takes minutes.
- A Windows user finds the keys and apps without help.

## Links
- `README.md`
- `docs/FEATURES.md`
- [BlueBuild](https://blue-build.org/)
- [finpilot](https://github.com/projectbluefin/finpilot)
- [DMS (dux-shell)](https://github.com/duxlabs-dev/dux-shell)
