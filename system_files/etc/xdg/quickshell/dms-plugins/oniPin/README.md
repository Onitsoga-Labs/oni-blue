# Password and PIN (oniPin)

Oni Blue's settings page for your password and the PIN login, in DMS Settings →
Plugins → Password and PIN.

- **One password.** It logs you in and, on an encrypted disk, unlocks the disk at
  start-up (through the TPM chip when the computer has one). Change it here and it
  changes for both, when the disk had the same password. With the chip it needs 6
  characters, without 10.
- **Recovery key.** Make a new one (the old one stops working). It opens the disk when
  the password can't: forgotten, a new motherboard, a cleared chip.
- **Security chip.** Set it up again (after a new motherboard, with the recovery key),
  start using it on a computer that had none, or make it forget wrong tries.
- **PIN, like a phone.** After you type your password (at start-up, a login or an
  unlock), a short PIN (4 to 12 digits) logs you in and unlocks the screen for 72
  hours, or 8 hours, 24 hours or a week. A restart, the end of that time or 5 wrong
  PINs ask for the password again. Only on an encrypted disk.
- **Fingerprint and security key.** Add or remove fingerprints and security keys
  (`/usr/libexec/oni-blue/oni-auth`); after an add, DMS's own lock-screen setting
  (`enableFprint`, `enableU2f`) is switched on. DMS does the unlocking.
- **Your own account only.** Each change runs `/usr/libexec/oni-blue/oni-pin` as you,
  and it checks your password first. Disk and chip changes need an administrator.
  An administrator turns off another account's PIN with `ujust pin off NAME`.
- Nothing is kept in DMS's settings. The plugin runs nothing in the background.

In a terminal: `ujust password` and `ujust pin`. How it all works (PAM files, the
sockets, the keyring, the TPM): docs/MAINTAINING.md → PIN and TPM.
