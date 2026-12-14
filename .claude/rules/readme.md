# Keep the README current and credit everyone

The README is the project's front page. Owner rule (2026-11-28): it stays beautiful,
true and complete. Check it in the same change as the work, not later.

## Credits

- Every upstream project we ship, build from or copy from is credited in `## Credits`
  in README.md, with a link and one short line on what it gives Oni Blue.
- This covers packages from a COPR, base images, downloads in `build_files/`, vendored
  files (shaders, plugins, fonts, icons) and art.
- `scripts/check-credits.sh` checks GitHub sources, COPRs and base images. CI runs it,
  so a missing credit fails the build. Run it before you commit.
- The script can't see everything. Credit by hand what it misses, such as Fedora
  packages, fonts and websites. Put the author's name where the license asks for it.
- Keep vendored files' license next to them (for example `LICENSE.cursor-shaders`).

## Other parts to keep true

When your change touches one of these, update the README in the same commit:

- **Status note and Roadmap.** Tick a box when a feature lands. Change the status when
  the install path changes (for example the first ISO).
- **What you get.** The six cards describe what ships today. Never claim a planned feature.
- **Testing in a virtual machine.** Match `scripts/`: commands, needs, login.
- **Repo layout.** Add new top-level folders.
- **Badges.** Fedora version must match `ARG FEDORA_VERSION` in the Containerfile.
- **Screenshots** in `docs/images/showcase/` show the current desktop. Retake them after a
  visible change to the bar, launcher, an app in the gallery, the installer or the theme:
  `scripts/readme-shots/run.sh` (docs/MAINTAINING.md → README pictures). They come from the
  test VM, never from a real user's machine.
- **Built in the open.** The board picture (`docs/images/board-{dark,light}.svg`) and the
  list under it name real cards. Refresh both when they go stale.

## Look

- The header uses the D2 wordmark from `branding/wordmark/` (dark and light through
  `<picture>`). Don't swap in another logo. Rebuild with `branding/logo/build_wordmark.py`.
- Brand colors only: night `#0A1020`, cream `#F3ECE0`, Onibi blue `#4F8DF5`.
- Never name the private benchmark: see private-names.md.
