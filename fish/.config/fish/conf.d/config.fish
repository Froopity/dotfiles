if status is-interactive

    set -l bat_cmd bat
    if not command -q bat; and command -q batcat
        alias bat=batcat
        set bat_cmd batcat
    end

    if command -q $bat_cmd
        set -x MANROFFOPT -c
        set -x MANPAGER "sh -c 'col -bx | $bat_cmd -l man -p'"
    end

    if test -f ~/.config/ripgrep/config
        set -x RIPGREP_CONFIG_PATH ~/.config/ripgrep/config
    end

    fish_add_path ~/.local/bin
    fish_add_path /opt/nvim-linux-x86_64/bin

    # franciscolourenco/done notification settings
    set -U __done_min_cmd_duration 20000
    set -U __done_notification_urgency_level low

    if command -q nvim
        export EDITOR="nvim"
    else
        export EDITOR="vim"
    end
    alias editor="$EDITOR"
    alias edit="editor"
    alias vi="editor"
    alias nconfig="cd ~/.config/nvim && $EDITOR ."

    alias profile="config"
    alias reload="exec fish"

    # Typo correction
    alias exiot="exit"
    alias exot="exit"

    function mkcd
        mkdir -p $argv
        cd $argv
    end

    function history
        builtin history --show-time='%F %T ' $argv
    end

    function uv-help
        echo '# /// script'
        echo '# dependencies = ['
        echo '#   "rich",'
        echo '# ]'
        echo '# ///'
    end

    function fish_rm_path --argument path
        set path (path resolve $path)
        set path_index (contains -i $path $fish_user_paths)

        if test $status -ne 0
            echo $path not in fish_user_paths
            return 1
        end

        echo Removing $path at index $path_index from fish_user_paths

        set -e fish_user_paths[$path_index]
    end

    function config --description 'Fuzzy-open a file in the dotfiles repo, or a path if given'
        set -l dotfiles ~/dotfiles

        if test (count $argv) -gt 0
            editor $dotfiles/$argv
            return
        end

        set -l previewer cat
        if command -q bat
            set previewer bat --color=always
        else if command -q batcat
            set previewer batcat --color=always
        end

        set -l finder find $dotfiles -type f -not -path '*/.git/*'
        if command -q fd
            set finder fd --type f --hidden --exclude .git . $dotfiles
        end

        set -l file ($finder | fzf --preview "$previewer {}")
        test -n "$file"; and editor $file
    end

    # Replace ls with eza
    if command -q eza
        alias ls='eza -al --color=auto --group-directories-first --icons=auto'
        alias la='eza -a --color=auto --group-directories-first --icons=auto'
        alias ll='eza -l --color=auto --group-directories-first --icons=auto'
        alias l.="eza -a | grep -e '^\.'"

        function lt
            if string match -qr '^-?[0-9]+(\.?[0-9]*)?$' -- "$argv[1]"
                ls --tree --level $argv
            else
                ls --tree --level 2 $argv
            end
        end
    end

    # Common use
    alias tarnow='tar -acf '
    alias untar='tar -zxvf '
    alias wget='wget -c '
    alias psmem='ps auxf | sort -nr -k 4'
    alias psmem10='ps auxf | sort -nr -k 4 | head -10'
    alias ..='cd ..'
    alias ...='cd ../..'
    alias ....='cd ../../..'
    alias .....='cd ../../../..'
    alias ......='cd ../../../../..'
    alias dir='dir --color=auto'
    alias vdir='vdir --color=auto'
    alias grep='grep --color=auto'
    alias fgrep='fgrep --color=auto'
    alias egrep='egrep --color=auto'
    alias tb='nc termbin.com 9999'

    # Git aliases
    alias g="git"
    alias gs="g status"
    alias gt="g switch"
    alias gd="g diff"
    alias gl="g log"
    alias ga="g add"
    alias gc="g commit"
    alias gb="g branch"
    alias gp="g push"
    alias gpl="g pull"

    # LazyGit lazy alias
    alias lg="lazygit"

    # Python aliases
    alias pypl="uv run python"

    # Nvim diff view
    if command -q nvim
        alias diff="nvim -c 'DiffviewOpen'"
    end

    abbr --add greptail "stdbuf -o0 grep"

    # Directories to always skip in Ctrl-T/Alt-C search (matched by name, not full path).
    set -gx FZF_DEFAULT_OPTS "--walker-skip=.git,node_modules,.venv,venv,__pycache__,dist,build,target,.cache"
    set -gx FZF_CTRL_T_OPTS "--walker=file,dir,hidden"
    set -gx FZF_ALT_C_OPTS "--walker=dir,hidden"

    if command -q fzf
        fzf --fish | source

        if test -f ~/.config/fish/fzf-git.sh/fzf-git.fish
            source ~/.config/fish/fzf-git.sh/fzf-git.fish
        end
    end

    bind ctrl-delete kill-word
    bind ctrl-backspace backward-kill-word

    if command -q zoxide
        zoxide init fish | source
    end

    function __ssh_agent_is_started -d "check if ssh agent is already started"
        if begin
                test -f $SSH_ENV; and test -z "$SSH_AGENT_PID"
            end
            source $SSH_ENV >/dev/null
        end

        if test -z "$SSH_AGENT_PID"
            return 1
        end

        ps -ef | grep $SSH_AGENT_PID | grep -v grep | grep -q ssh-agent
        return $status
    end

    function __ssh_agent_start -d "start a new ssh agent"
        ssh-agent -c | sed 's/^echo/#echo/' >$SSH_ENV
        chmod 600 $SSH_ENV
        source $SSH_ENV >/dev/null
        true
    end

    function fish_ssh_agent --description "Start ssh-agent if not started yet, or uses already started ssh-agent."
        if test -z "$SSH_ENV"
            set -xg SSH_ENV $HOME/.ssh/environment
        end

        if not __ssh_agent_is_started
            __ssh_agent_start
        end
    end

    fish_ssh_agent

    # Audio handling
    function strip-audio --description 'Extract the audio track from a video file as WAV'
        if test (count $argv) -lt 1
            echo "Usage: strip-audio <input video> [output.wav]" >&2
            return 1
        end

        set -l input $argv[1]
        set -l output $argv[2]
        if test -z "$output"
            set output (path change-extension wav $input)
        end

        ffmpeg -i $input -vn -acodec pcm_s16le $output
    end

    alias spleet="spleet2"
    alias spleet2="demucs --two-stems=vocals"
    alias spleet4="demucs"

end
