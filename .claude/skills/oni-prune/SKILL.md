---
name: oni-prune
description: Free disk space in the Oni Blue repo and podman without losing anything we can't rebuild. Use when the disk is filling up, before a backup, at the end of a round, or when asked to clean up, prune, or free space.
---

# Prune what we can rebuild

**First, check this still applies.** Read `scripts/prune.sh` and `docs/MAINTAINING.md` →
Disk space. Fix them together if they drifted.

1. **Measure.** `df -h /home`, `du -sh output .claude/worktrees/*/output`,
   `podman system df` (host: `flatpak-spawn --host`).
2. **Nothing running.** No build, VM or ISO job. The script refuses if there is one.
3. **List.** `scripts/prune.sh` with no flag lists every path and its size. Read it.
4. **Delete.** `scripts/prune.sh --do`.
5. **Tagged images the script leaves.** `podman images --sort size`. Keep `:dev`,
   the installer `:dev`, base images the next build pulls (fedora, bootc-image-builder,
   akmods), and the latest of each name. `podman rmi` old extras (`:vmtest`, `:dev-last-repack`,
   old akmods tags). Then `podman image prune -f`.
6. **Outside the repo** (ask first, it is the owner's): `~/.cache` (chromium-headless,
   thumbnails, claude-code-tmp, agent-tmp). Report sizes; delete only on a yes.
7. **Report** before and after free space.

Never delete: git-tracked files, `.git`, `.claude/rules`, `.claude/skills`, the keys under
`output/` that the Secure Boot tests reuse (`output/mok`, `output/ovmf-sb`) unless the
owner says so, or the newest image of each name.
