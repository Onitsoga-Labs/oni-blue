# Tab completion for ujust: commands with their descriptions, then each one's choices.
# The list lives in /usr/libexec/oni-blue/ujust-complete (bash uses it too).
complete -c ujust -f -a '(/usr/libexec/oni-blue/ujust-complete (commandline -xpc)[2..])'
