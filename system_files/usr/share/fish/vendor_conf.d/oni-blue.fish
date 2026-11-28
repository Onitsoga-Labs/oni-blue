# Oni Blue shell defaults for fish. Ships with the OS and updates with it.
# Your own settings go in ~/.config/fish/config.fish (they load after this and win).
# fish already has autosuggestions, syntax highlighting and Ctrl+Left/Right word jumps.

status is-interactive; or exit

set -g fish_greeting   # no welcome text

set -q EDITOR; or set -gx EDITOR micro
set -q VISUAL; or set -gx VISUAL micro
set -gx _ZO_DOCTOR 0
fish_add_path -g $HOME/.local/bin

# Modern tools under familiar names
if type -q eza
    alias ls 'eza --icons'
    alias ll 'eza -l --icons --git -a'
    alias lt 'eza --tree --level=2 --icons'
end
type -q bat; and alias cat 'bat --paging=never'
# grep and find stay the real ones: tutorials and copied commands expect them.
# Use rg and fd directly for the fast versions.

type -q starship; and starship init fish | source
if type -q zoxide
    zoxide init fish | source
    alias cd z
end
type -q fzf; and fzf --fish | source

# Leave Hyprland from a terminal
alias logout 'uwsm stop'
