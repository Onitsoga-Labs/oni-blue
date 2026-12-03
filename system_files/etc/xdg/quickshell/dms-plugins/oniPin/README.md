# Password and PIN (oniPin)

A signpost in DMS Settings → Plugins → Password and PIN: one button that opens the
**Security** app (`/usr/libexec/oni-blue/security-app`). Since 2026-12-03 the Security app
does everything this page used to: your password (one for the main account and the disk),
the recovery key and the security chip, the PIN, fingerprints and security keys, auto-login,
the accounts on this computer and the firewall. One place, not two forms that drift apart.

The plugin runs nothing in the background and keeps nothing in DMS's settings. In a
terminal: `ujust password` and `ujust pin`. How it all works: docs/MAINTAINING.md →
Security app, and PIN and TPM.
