# Commands ONI BLUE adds for apps and AI agents (bw, keepassxc-cli, prusa-slicer and the other
# 3D printing commands, from their apps' Flatpaks).
# Last in PATH, so anything you install yourself comes first.
case ":$PATH:" in
    *:/usr/libexec/oni-blue/bin:*) ;;
    *) PATH="$PATH:/usr/libexec/oni-blue/bin" ;;
esac
