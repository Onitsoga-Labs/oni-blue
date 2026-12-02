# Login and PIN (oniPin)

Oni Blue's settings page for the PIN login, in DMS Settings → Plugins → Login and PIN.

- **Like a phone.** After you type your password (the disk password at start-up, a
  login or an unlock), a short PIN (4 to 12 digits) logs you in and unlocks the screen
  for 72 hours, or 8 hours, 24 hours or a week. A restart, the end of that time or 5
  wrong PINs ask for the password again. The password always works.
- **Only on an encrypted disk.** On a plain disk the page says so and offers nothing.
- **Your own PIN only.** Each change runs `/usr/libexec/oni-blue/oni-pin` as you, and
  it checks your password first, so the PIN works at once. An administrator turns off
  another account's PIN with `ujust pin off NAME`.
- Nothing is kept in DMS's settings: the PIN's hash and its hours are in
  `/var/lib/oni-blue/pin/<user>` (root only). The plugin runs nothing in the background.

How it all works (PAM files, the socket, the keyring, the TPM): docs/MAINTAINING.md →
PIN and TPM.
