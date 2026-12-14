# Keep disk use down: reuse, overwrite, prune

Owner rule (2026-12-14): the repo and podman had grown past 180 GB of things we can
rebuild (VM disks, ISOs, image copies). The owner backs up the repo, so junk costs real
time. `scripts/prune.sh` is the one way to clean up; `docs/MAINTAINING.md` → Disk space has the details.

While you work:
- **One file per purpose, overwritten in place.** A VM disk is `output/qcow2/disk.qcow2`
  or `output/iso/target.qcow2`. Delete the old one before making a new one; never keep
  `disk-2`, `site-111.iso` or dated copies "just in case".
- **Reuse before you rebuild.** Follow the fast test loop (`vm-push`, then `vm-update`).
  A new disk or ISO only for installer or USB work.
- **Tag images `:dev` and `:vmtest` only.** No new tag per attempt. `podman rmi` the extras.
- **Nothing big in the repo tree outside `output/`.** `output/` is untracked; never stage it.
- **Downloads and test models go in `output/` too**, so one prune clears them.

At the end of every round (tests done, work pushed), no build or VM running:
1. `scripts/prune.sh` (host: `flatpak-spawn --host sh -c 'cd <repo> && scripts/prune.sh'`), read the list.
2. `scripts/prune.sh --do`.
3. Say what was freed in the report.

Limits to stay under: `output/` 10 GB, podman 60 GB. Over that: prune before the next build.
Never prune mid-build or while a VM runs (the script refuses). Never delete git-tracked files,
`.git`, or the newest image of each name.
