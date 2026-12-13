function devsession --description 'Create or attach a tmux (or Rex) coding cockpit'
    set -l session_name
    if test (count $argv) -ge 1
        set session_name $argv[1]
    else
        set session_name (basename "$PWD")
    end

    # Inside Rex there is no tmux to attach to: build the same cockpit as a
    # Rex session instead.
    if set -q REX_BLOCK; and not set -q TMUX
        __devsession_rex "$session_name"
        return $status
    end

    if set -q TMUX
        printf '%s\n' 'Already in a tmux session. Detach first or run devsession from outside tmux.'
        return 1
    end

    if tmux has-session -t "$session_name" 2>/dev/null
        tmux attach-session -t "$session_name"
        return $status
    end

    set -l workspace $PWD
    set -l notes_root
    if set -q OBSIDIAN_VAULT
        set notes_root $OBSIDIAN_VAULT
    else
        set notes_root "$HOME/annotations/bzasc_brain"
    end

    set -l cols (tput cols)
    set -l lines (tput lines)

    tmux new-session -d -s "$session_name" -n code -c "$workspace" -x "$cols" -y "$lines"

    set -l main_pane (tmux display-message -p -t "$session_name":code '#{pane_id}')
    set -l right_pane (tmux split-window -h -P -F '#{pane_id}' -t "$main_pane" -c "$workspace" -l 30%)
    set -l bottom_pane (tmux split-window -v -P -F '#{pane_id}' -t "$main_pane" -c "$workspace" -l 20%)

    #tmux send-keys -t "$main_pane" 'nvim' C-m
    #tmux send-keys -t "$right_pane" 'claude' C-m

    tmux new-window -t "$session_name": -n annotation -c "$notes_root"
    tmux select-window -t "$session_name":code
    tmux select-pane -t "$main_pane"
    tmux attach-session -t "$session_name"
end

function __devsession_rex --argument-names session_name
    set -l workspace $PWD
    set -l notes_root
    if set -q OBSIDIAN_VAULT
        set notes_root $OBSIDIAN_VAULT
    else
        set notes_root "$HOME/annotations/bzasc_brain"
    end

    # tmux: has-session — reuse the session when it already exists
    set -l session_id (rex ls --json | jq -r --arg label "$session_name" \
        'first(.sessions[] | select(.label == $label) | .session_id)')

    if test -z "$session_id"
        # tmux: new-session -s "$session_name" -n code -c "$workspace"
        set -l created (rex new "$session_name" --window code --cwd "$workspace" --json | string collect)
        or return 1
        set session_id (echo $created | jq -r '.session_id')
        set -l main_pane (echo $created | jq -r '.initial_windows[0].block_ids[0]')

        # tmux: split-window -h -l 30% / split-window -v -l 20%, both off the main pane
        # (-s is required: without it -b is looked up in the session we run from)
        rex split -s "$session_id" -b "$main_pane" --split=right --ratio 30 --cwd "$workspace" --focus=false >/dev/null
        and rex split -s "$session_id" -b "$main_pane" --split=below --ratio 20 --cwd "$workspace" --focus=false >/dev/null
        # tmux: new-window -n annotation -c "$notes_root"
        and rex window new -s "$session_id" annotation --cwd "$notes_root" --focus=false >/dev/null
        if test $status -ne 0
            # don't leave a half-built session for the next run to reuse
            rex kill "$session_id" >/dev/null 2>&1
            return 1
        end
    end

    # tmux: attach-session. The app only takes actions from the CLI when
    # Settings > General > Remote Control is on; otherwise switch by hand.
    if not rex do session.select session_id="$session_id" >/dev/null 2>&1
        printf '%s\n' "Rex session '$session_name' is ready. Switch to it with prefix+s (or cmd+k)."
    end
end
