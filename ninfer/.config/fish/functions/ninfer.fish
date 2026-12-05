# Toggle the NInfer inference server
#
#   first press  -> start: ninfer-serve with the selected model configuration
#                   log appended to ~/.cache/ninfer.log
#   second press -> stop:  kill the server (and its fish wrapper) if alive
#
# Bound to SUPER + N in hyprland (hyprland.lua).
# A notification is shown on both start and stop; while booting, the
# notification is replaced with the latest log line and turns into a
# "ready" notification once the server reports it is listening.
function ninfer-notify --description '(internal) replace the ninfer boot notification with a message'
    set -l notif_id $argv[1]
    set -l msg $argv[2]
    set -l timeout $argv[3]

    if test -n "$notif_id" -a -n "$timeout"
        notify-send -t $timeout -r $notif_id --app-name='ninfer' "$msg"
    else if test -n "$notif_id"
        notify-send -r $notif_id --app-name='ninfer' "$msg"
    else if test -n "$timeout"
        notify-send -t $timeout --app-name='ninfer' "$msg"
    else
        notify-send --app-name='ninfer' "$msg"
    end
end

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
    set -l logfile $HOME/.cache/ninfer.log
    mkdir -p $HOME/.cache
    setsid fish -c "$HOME/.local/bin/ninfer-serve --config $config" </dev/null >>$logfile 2>&1 &

    # Stream the boot log into a persistent notification
    set -l notif_id (notify-send --print-id --app-name='ninfer' "starting ($(path change-extension '' $(basename $config)))")

    # Wait (bounded) for the server process to appear
    set -l tries 0
    while not pgrep -f ninfer-serve >/dev/null
        set tries (math "$tries + 1")
        if test $tries -ge 20
            ninfer-notify $notif_id "failed to start; see $logfile" 3000
            return 1
        end
        sleep 0.5
    end

    # Watch the log until the server is ready (or dies before being ready)
    set -l last ''
    set -l last_display ''
    set -l start (date +%s)
    set -l timeout 600

    while test (math "$(date +%s) - $start") -lt $timeout
        if not pgrep -f ninfer-serve >/dev/null
            break
        end

        set -l line (tail -n 1 $logfile 2>/dev/null)
        if test -n "$line" -a "$line" != "$last"
            set last "$line"
            set last_display (string replace -r -- '^[0-9]{4}-[0-9]{2}-[0-9]{2} [^[:space:]]+[[:space:]]+' '' $line)

            if string match -q -- '*listening on http*' "$line"
                ninfer-notify $notif_id "ready: $last_display" 3000
                return 0
            end

            ninfer-notify $notif_id "$last_display"
        end

        sleep 1
    end

    # The server died before becoming ready, or took too long to boot
    if pgrep -f ninfer-serve >/dev/null
        ninfer-notify $notif_id "timed out starting; see $logfile" 3000
    else if test -n "$last_display"
        ninfer-notify $notif_id "exited before ready: $last_display" 3000
    else
        ninfer-notify $notif_id "exited before ready; see $logfile" 3000
    end
    return 1
end
