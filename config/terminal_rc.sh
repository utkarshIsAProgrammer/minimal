#!/usr/bin/env bash

export SHELL=/bin/bash
export TERM=xterm-256color
export COLORTERM=truecolor
export HISTFILE="$HOME/.bash_history"
export HISTSIZE=10000
export HISTFILESIZE=20000
export HISTCONTROL=ignoreboth:erasedups
unset KITTY_PID KITTY_WINDOW_ID KITTY_PUBLIC_KEY KITTY_INSTALLATION_DIR TERMINFO STARSHIP_SHELL ZDOTDIR ZSH_AUTOSUGGEST_STRATEGY

# Source user's standard bashrc (paths/aliases/options) while skipping Zsh/Kitty prompt/line-editor shims
if [ -f "$HOME/.bashrc" ]; then
  if grep -qE 'blesh/ble\.sh|ble-attach|starship init bash' "$HOME/.bashrc" 2>/dev/null; then
    source <(sed -E \
      -e 's#^([[:space:]]*)(source|\.)[[:space:]]+.*blesh/ble\.sh.*#\1:#' \
      -e 's#^([[:space:]]*)ble-attach.*#\1:#' \
      -e 's#^([[:space:]]*)eval "\$\(starship init bash\)".*#\1:#' \
      "$HOME/.bashrc")
  else
    source "$HOME/.bashrc"
  fi
fi

# Re-assert Bash environment and reload pure Bash history
export SHELL=/bin/bash
export HISTFILE="$HOME/.bash_history"
shopt -s histappend 2>/dev/null || true
history -c
if [ -f "$HISTFILE" ]; then
  history -r "$HISTFILE"
fi

# Ensure standard Backspace and Ctrl+Arrows / Ctrl+Backspace / Ctrl+Delete work reliably in Bash readline
bind '"\C-?": backward-delete-char' 2>/dev/null || true
bind '"\e[1;5D": backward-word' 2>/dev/null || true
bind '"\e[1;5C": forward-word' 2>/dev/null || true
bind '"\e[3;5~": kill-word' 2>/dev/null || true
bind '"\e[127;5u": backward-kill-word' 2>/dev/null || true
bind '"\e\x7f": backward-kill-word' 2>/dev/null || true
bind '"\eb": backward-word' 2>/dev/null || true
bind '"\ef": forward-word' 2>/dev/null || true
bind '"\ed": kill-word' 2>/dev/null || true

# Auto-sync editor buffers and sidebar tree whenever terminal command completes
_minimal_nvim_bin() {
  if [ -n "${MINIMAL_ROOT:-}" ] && [ -x "$MINIMAL_ROOT/bin/nvim" ]; then
    printf '%s\n' "$MINIMAL_ROOT/bin/nvim"
  elif command -v nvim >/dev/null 2>&1; then
    command -v nvim
  fi
}

_minimal_last_exit=0
_minimal_hist_prev="${HISTCMD:-0}"
_minimal_gap_ready=0

_minimal_prompt_sync() {
  _minimal_last_exit=$?
  local cur="${HISTCMD:-0}"
  if [ "${_minimal_gap_ready:-0}" -eq 1 ] && [ "$cur" != "$_minimal_hist_prev" ]; then
    local last
    last="$(HISTTIMEFORMAT='' history 1 2>/dev/null)"
    case "$last" in
      *" clear"|*" clear "*|*" reset"|*" reset "*) ;;
      *) printf '\n' ;;
    esac
  fi
  _minimal_hist_prev="$cur"
  _minimal_gap_ready=1
  if [ -n "$NVIM" ]; then
    local nbin
    nbin="$(_minimal_nvim_bin)"
    [ -n "$nbin" ] && "$nbin" --server "$NVIM" --remote-send "<Cmd>lua _G.sync_buffers_with_disk()<CR>" 2>/dev/null || true
  fi
}
export PROMPT_COMMAND="_minimal_prompt_sync"

# Git branch parser with vibrant status colors (uses \001/\002 so Bash readline wraps long lines accurately)
parse_git_branch() {
  local branch
  branch=$(git symbolic-ref --short HEAD 2>/dev/null || git rev-parse --short HEAD 2>/dev/null)
  if [ -n "$branch" ]; then
    local dirty
    dirty=$(git status --porcelain 2>/dev/null)
    if [ -n "$dirty" ]; then
      # Amber/Yellow branch with red star for uncommitted changes
      printf " \001\033[1;33m\002(\001\033[1;31m\002%s*\001\033[1;33m\002)\001\033[0m\002" "$branch"
    else
      # Emerald Green branch for clean git repo
      printf " \001\033[1;32m\002(%s)\001\033[0m\002" "$branch"
    fi
  fi
}

_minimal_git_dev() {
  local branch
  branch=$(git symbolic-ref --short HEAD 2>/dev/null || git rev-parse --short HEAD 2>/dev/null)
  if [ -n "$branch" ]; then
    local st staged=0 dirty=0
    st=$(git status --porcelain 2>/dev/null)
    if [ -n "$st" ]; then
      staged=$(printf '%s\n' "$st" | grep -cE '^[MADRC]' || true)
      dirty=$(printf '%s\n' "$st" | grep -cE '^.[MD]|^\?\?' || true)
      printf " \001\033[1;33m\002(%s \001\033[1;32m\002+%s\001\033[0m\002/\001\033[1;31m\002~%s\001\033[1;33m\002)\001\033[0m\002" "$branch" "$staged" "$dirty"
    else
      printf " \001\033[1;32m\002(%s)\001\033[0m\002" "$branch"
    fi
  fi
}

_minimal_arrow_prompt() {
  if [ "${_minimal_last_exit:-0}" -eq 0 ]; then
    printf "\001\033[1;32m\002❯\001\033[0m\002"
  else
    printf "\001\033[1;31m\002❯\001\033[0m\002"
  fi
}

_minimal_dev_exit() {
  if [ "${_minimal_last_exit:-0}" -ne 0 ]; then
    printf " \001\033[1;31m\002[exit:%s]\001\033[0m\002" "$_minimal_last_exit"
  fi
}

_MINIMAL_PROMPT_PROFILE_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/minimal/bash_prompt_profile"

_minimal_enable_starship_profile() {
  local profile="${1:-default}"
  local pdir="$HOME/.config/starship/profiles"
  if ! command -v starship >/dev/null 2>&1; then
    return 1
  fi
  if [ "$profile" = "starship" ]; then
    if [ -r "$HOME/.config/starship/active_profile" ]; then
      profile="$(tr -d '[:space:]' < "$HOME/.config/starship/active_profile")"
    else
      profile="default"
    fi
  fi
  if [ "$profile" = "default" ] || [ ! -r "$pdir/${profile}.toml" ]; then
    export STARSHIP_CONFIG="$HOME/.config/starship/starship.toml"
  else
    export STARSHIP_CONFIG="$pdir/${profile}.toml"
  fi
  export STARSHIP_CACHE="${STARSHIP_CACHE:-$HOME/.cache/starship}"
  if ! declare -F starship_precmd >/dev/null 2>&1; then
    export PROMPT_COMMAND="_minimal_prompt_sync"
    eval "$(starship init bash)"
  elif [[ "${PROMPT_COMMAND:-}" != *"starship_precmd"* ]]; then
    export STARSHIP_PROMPT_COMMAND="_minimal_prompt_sync"
    export PROMPT_COMMAND="starship_precmd"
  fi
  return 0
}

_minimal_apply_prompt_profile() {
  local name="${1:-minimal}"
  export MINIMAL_PROMPT_PROFILE="$name"
  case "$name" in
    clean)
      export PROMPT_COMMAND="_minimal_prompt_sync"
      export PS1='\[\033[1;36m\]\W\[\033[0m\]$(parse_git_branch) $(_minimal_arrow_prompt) '
      ;;
    git)
      export PROMPT_COMMAND="_minimal_prompt_sync"
      export PS1='\[\033[1;36m\]\w\[\033[0m\]$(parse_git_branch)\n$(_minimal_arrow_prompt) '
      ;;
    compact)
      export PROMPT_COMMAND="_minimal_prompt_sync"
      export PS1='$(_minimal_arrow_prompt) '
      ;;
    dev)
      export PROMPT_COMMAND="_minimal_prompt_sync"
      export PS1='\[\033[1;34m\][\t]\[\033[0m\] \[\033[1;36m\]\w\[\033[0m\]$(_minimal_git_dev)$(_minimal_dev_exit) $(_minimal_arrow_prompt) '
      ;;
    starship|default|powerline|slanted|pills|tree|twoline|flames|pixel)
      if _minimal_enable_starship_profile "$name"; then
        return 0
      fi
      if [ "$name" = "twoline" ]; then
        export PROMPT_COMMAND="_minimal_prompt_sync"
        export PS1='\[\033[1;36m\]\w\[\033[0m\]$(parse_git_branch)\n$(_minimal_arrow_prompt) '
        return 0
      fi
      ;&
    minimal|*)
      export MINIMAL_PROMPT_PROFILE="minimal"
      export PROMPT_COMMAND="_minimal_prompt_sync"
      export PS1='\[\033[1;36m\]\w\[\033[0m\]$(parse_git_branch) \[\033[1;32m\]\$ \[\033[0m\]'
      ;;
  esac
}

prompt-profile() {
  local cur="${MINIMAL_PROMPT_PROFILE:-minimal}"
  local name="${1:-}"
  local all_profiles="minimal git clean compact dev default powerline slanted pills tree twoline flames pixel starship"
  if [ -z "$name" ] || [ "$name" = "list" ]; then
    echo "Bash prompt profiles (current: $cur):"
    for p in $all_profiles; do
      if [ "$p" = "$cur" ]; then
        printf "  * %s\n" "$p"
      else
        printf "    %s\n" "$p"
      fi
    done
    echo "Usage: prompt-profile <name>"
    return 0
  fi
  case "$name" in
    minimal|git|clean|compact|dev|default|powerline|slanted|pills|tree|twoline|flames|pixel|starship)
      mkdir -p "$(dirname "$_MINIMAL_PROMPT_PROFILE_FILE")"
      printf '%s\n' "$name" > "$_MINIMAL_PROMPT_PROFILE_FILE"
      _minimal_apply_prompt_profile "$name"
      echo "Prompt profile set to: $name"
      ;;
    *)
      echo "Unknown profile: '$name' (choose: $all_profiles)" >&2
      return 1
      ;;
  esac
}

_minimal_saved_profile="minimal"
if [ -r "$_MINIMAL_PROMPT_PROFILE_FILE" ]; then
  _minimal_saved_profile="$(tr -d '[:space:]' < "$_MINIMAL_PROMPT_PROFILE_FILE")"
fi
_minimal_apply_prompt_profile "${_minimal_saved_profile:-minimal}"
unset _minimal_saved_profile

# Terminal commands to interact seamlessly with Minimal editor
_minimal_forward_open() {
  if [ -z "$NVIM" ]; then
    command minimal "$@"
    return
  fi
  local nbin
  nbin="$(_minimal_nvim_bin)"
  if [ -z "$nbin" ]; then
    command minimal "$@"
    return
  fi
  if [ "$#" -eq 0 ]; then
    "$nbin" --server "$NVIM" --remote-send "<Cmd>lua _G.focus_editor_from_terminal()<CR>" 2>/dev/null || true
    return
  fi
  for target in "$@"; do
    if [ -n "$target" ] && [ "$target" != "--gui" ]; then
      local abs_path
      if [[ "$target" = /* ]]; then
        abs_path="$target"
      else
        abs_path="$(realpath -m "$target" 2>/dev/null || readlink -m "$target" 2>/dev/null || echo "$PWD/$target")"
      fi
      local escaped="${abs_path//\\/\\\\}"
      escaped="${escaped//\'/\\\'}"
      "$nbin" --server "$NVIM" --remote-send "<Cmd>lua _G.open_file_from_terminal('$escaped')<CR>" 2>/dev/null || true
    fi
  done
}

minimal() {
  _minimal_forward_open "$@"
}

code() {
  _minimal_forward_open "$@"
}

neovide() {
  _minimal_forward_open "$@"
}
