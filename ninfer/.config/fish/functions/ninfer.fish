# Toggle the NInfer inference server
#
#   first press  -> start: ninfer-serve with the selected model configuration
#                   log appended to ~/.cache/ninfer.log
#   second press -> stop:  kill the server (and its fish wrapper) if alive
#
# Bound to SUPER + N in hyprland (hyprland.lua).
# A notification is shown on both start and stop.
function ninfer --description 'toggle the ninfer server; pick a config via zenity; toast via notify-send'
    set -l running (pgrep -f ninfer-serve)

    if test (count $running) -gt 0
        pkill -f ninfer-serve
        notify-send -t 3000 --app-name='ninfer' stopped
        return 0
    end

    set -l config (zenity --file-selection --filename=$HOME/.config/ninfer/)

    if test -z "$config"
        return 1
    end

    # Start detached: own session, no terminal, logs appended
    mkdir -p ~/.cache
    setsid fish -c "$HOME/.local/bin/ninfer-serve --config $config" >>$HOME/.cache/ninfer.log 2>&1 &
    notify-send -t 3000 --app-name='ninfer' "starting ($(path change-extension '' $(basename $config)))"
end
