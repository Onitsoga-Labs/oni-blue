# Shared helpers for the build scripts.
# Already root (e.g. inside scripts/test-vm.sh): no sudo needed.
# In a real terminal, sudo asks for the password as usual. Without one (e.g. when
# started from an app), sudo shows a password dialog instead (scripts/askpass.sh).
if [ "$(id -u)" = 0 ]; then
  SUDO=()
  TTY_FLAGS=()
elif (exec </dev/tty) 2>/dev/null; then
  SUDO=(sudo)
  TTY_FLAGS=(-it)
else
  export SUDO_ASKPASS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/askpass.sh"
  SUDO=(sudo -A)
  TTY_FLAGS=()
fi

# The real user, even when running under sudo (owns output/ so QEMU can use it).
OWNER="${SUDO_UID:-$(id -u)}:${SUDO_GID:-$(id -g)}"
