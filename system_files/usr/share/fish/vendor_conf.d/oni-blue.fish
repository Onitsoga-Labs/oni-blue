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
    # --icons=auto, not a bare --icons: eza would read the next word (a folder) as its value
    alias ls 'eza --icons=auto'
    alias ll 'eza -l --icons=auto --git -a'
    alias lt 'eza --tree --level=2 --icons=auto'
end
type -q bat; and alias cat 'bat --paging=never'
# grep and find stay the real ones: tutorials and copied commands expect them.
# Use rg and fd directly for the fast versions.

# Prompt: the Oni Blue starship layout, unless you made your own
# ~/.config/starship.toml. Old prompts shrink to just the arrow (transient prompt).
if type -q starship
    if not set -q STARSHIP_CONFIG; and not test -e ~/.config/starship.toml
        set -gx STARSHIP_CONFIG /usr/share/oni-blue/starship.toml
    end
    function starship_transient_prompt_func
        starship module character
    end
    starship init fish | source
    enable_transience
end
if type -q zoxide
    # zoxide (0.9.8) copies fish's cd from $__fish_data_dir/functions/cd.fish, but fish 4
    # keeps its functions inside the fish binary, so that copy failed and cd broke.
    # Copy fish's own cd first; zoxide then skips its copy.
    if not functions -q __zoxide_cd_internal; and functions -q cd
        functions --copy cd __zoxide_cd_internal
    end
    zoxide init fish | source
    alias cd z
end
type -q fzf; and fzf --fish | source

# Leave Hyprland from a terminal
alias logout 'uwsm stop'
