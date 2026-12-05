# What's new (oniWhatsNew)

Oni Blue's release notes in a DMS window.

- **After an update.** At the first login on a new version, `oni-whats-new.service` runs
  `/usr/libexec/oni-blue/whats-new login`. When the version brings notes you haven't
  seen, DMS shows a notification with the first three and a **What's new** button.
- **The window.** The button, the launcher's "What's new in Oni Blue" and this plugin's
  settings page run `whats-new show`. It writes `~/.cache/oni-blue/whats-new.json`
  (waiting for a restart, new in this version, earlier) and calls
  `dms ipc call oniWhatsNew open`. Esc, the close button or a click outside closes it.
- **Where the notes come from.** `scripts/release-notes.sh` turns the subjects of the
  commits that change the system into `/usr/share/oni-blue/release-notes.json` before
  each image build. Nothing is downloaded. An update that waits for a restart brings its
  own file, read from its deployment on disk. The notes are in English.
- Off for an account that switched it off in Settings → Plugins. Accounts made before
  it existed get it switched on the first time it's needed.

docs/RELEASES.md → Release notes.
