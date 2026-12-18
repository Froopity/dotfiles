#!/usr/bin/env bash
# Toggle a lazygit popup for the current git repository.
# All repositories share one tmux session, with one window each. Closing the
# popup detaches, so the same window is reused the next time that repo is opened.
set -euo pipefail

# Quote a string for fish, which is the tmux default-shell and parses popup commands.
fish_quote() {
	printf "'%s'" "${1//\'/\'\\\'\'}"
}

attach() {
	local runtime=$1
	local socket target

	IFS= read -r socket <"$runtime/socket"
	IFS= read -r target <"$runtime/target"
	rm -rf "$runtime"

	# Unset TMUX so this becomes its own client on the popup tty, and -S keeps
	# it on the same server.
	if ! env -u TMUX tmux -S "$socket" attach-session -t "$target"; then
		printf 'failed to open lazygit\n' >&2
		sleep 2
		exit 1
	fi
}

if [[ "${1:-}" == "attach" ]]; then
	attach "${2:?}"
	exit 0
fi

current_session=$(tmux display-message -p '#{session_name}')
popup_flag=$(tmux show-environment -t "$current_session" LAZYGIT_POPUP 2>/dev/null || true)
if [[ "$popup_flag" == "LAZYGIT_POPUP=1" ]]; then
	client=$(tmux display-message -p '#{client_tty}')
	if [[ -n "$client" ]]; then
		tmux detach-client -t "$client"
	else
		tmux detach-client
	fi
	exit 0
fi

pane_path=$(tmux display-message -p '#{pane_current_path}')
client=$(tmux display-message -p '#{client_tty}')
if [[ -z "$pane_path" || -z "$client" || -z "${TMUX:-}" ]]; then
	exit 1
fi

# One window per repository. Outside a repo, key off the directory itself.
if ! id_path=$(git -C "$pane_path" rev-parse --show-toplevel 2>/dev/null); then
	id_path=$pane_path
fi

session=lazygit
window_name=$(basename "$id_path")
socket=${TMUX%%,*}

if ! tmux has-session -t "$session" 2>/dev/null; then
	tmux new-session -d -s "$session" -n "$window_name" -c "$id_path" -e LAZYGIT_POPUP=1 "exec lazygit"
	target=$(tmux display-message -p -t "${session}:" '#{window_id}')
	tmux set-option -w -t "$target" @lazygit-path "$id_path"
else
	target=
	while IFS=$'\t' read -r id path; do
		if [[ "$path" == "$id_path" ]]; then
			target=$id
			break
		fi
	done < <(tmux list-windows -t "$session" -F $'#{window_id}\t#{@lazygit-path}')

	if [[ -z "$target" ]]; then
		target=$(tmux new-window -d -P -F '#{window_id}' -t "${session}:" -n "$window_name" -c "$id_path" "exec lazygit")
		tmux set-option -w -t "$target" @lazygit-path "$id_path"
	fi
fi

runtime=$(mktemp -d "${TMPDIR:-/tmp}/lazygit-popup.XXXXXX")
printf '%s\n' "$socket" >"$runtime/socket"
printf '%s\n' "$target" >"$runtime/target"

script=$(readlink -f "${BASH_SOURCE[0]}")
cmd="/usr/bin/bash $(fish_quote "$script") attach $(fish_quote "$runtime")"

# From run-shell, display-popup can return as soon as the popup is shown.
# attach removes the handoff directory after reading it; wait for that before
# cleaning up so a fast return does not delete the paths first.
tmux display-popup -c "$client" -d "$id_path" -w 90% -h 90% -E "$cmd" || true
for _ in $(seq 1 50); do
	if [[ ! -d "$runtime" ]]; then
		exit 0
	fi
	sleep 0.1
done
rm -rf "$runtime"
