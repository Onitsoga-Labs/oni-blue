# How Oni Blue is released

Every push to `main`, and every night at 06:00 UTC, GitHub builds Oni Blue DX for
**x86 and ARM** (`.github/workflows/build.yml`):

1. **Build.** Both architectures build natively on GitHub's own x86 and ARM machines.
   The build runs its checks (packages, services, the splash, `bootc container lint`).
   If any check fails, nothing is published.
2. **Boot test.** The x86 image boots in a throwaway VM (bcvk) and runs its own
   self-test (`/usr/libexec/oni-blue/self-test --ephemeral`).
3. **Publish** to `ghcr.io/onitsoga-labs/oni-blue-dx` as one image for both architectures:

| Tag | What it is |
|---|---|
| `:testing`, `:testing-YYYYMMDD` | Every build that passed its checks. For VMs and brave testers |
| `:stable`, `:stable-YYYYMMDD` | A `:testing` build that also passed the boot test. **PCs use this** |
| `:<commit>` | Every published build, to go back to any day |
| `:latest` | Same as `:testing`, for older test setups |

If the boot test fails, `:testing` still updates but `:stable` stays on the last good
build. GitHub emails the repo owner when a run fails.

## Make the image public (one-time, owner only)

New GitHub packages start private, and then PCs can't download updates. Open
[the oni-blue-dx package](https://github.com/orgs/Onitsoga-Labs/packages/container/package/oni-blue-dx)
→ **Package settings → Change visibility → Public**. Check it worked with
`skopeo inspect docker://ghcr.io/onitsoga-labs/oni-blue-dx:stable` (no login needed).

## Signing (one-time setup, owner only)

Images are signed with [cosign](https://docs.sigstore.dev/) once a key exists. The key is
a secret, so the owner creates it on their own PC:

```bash
nix run nixpkgs#cosign -- generate-key-pair
```

It asks for a password (you can leave it empty). Then:

1. In GitHub: **Settings → Secrets and variables → Actions → New repository secret**.
   Name `SIGNING_SECRET`, value: the contents of `cosign.key`. If you set a password,
   add it as `SIGNING_PASSWORD`.
2. Commit **`cosign.pub` only** to the repo root. Never commit `cosign.key`.
3. Keep `cosign.key` somewhere safe (a password manager), then delete the local copy.

The next build signs itself. PCs will check the signature against `cosign.pub`
(planned: the image's container policy).

## Keeping build tools current

Actions are pinned to exact commits so a hijacked tag can't change what runs.
[Renovate](https://github.com/apps/renovate) (install the app on this repo once) opens
updates for the pins and merges them itself when the build passes. The bcvk version is
pinned with its checksum in the workflow and updated by hand.
