# @cable :fzf-tab:complete:sudo:argument-1
# @cable :fzf-tab:complete:proxychains:argument-1
# @cable :fzf-tab:complete:strace:argument-1
#
# Sudo Cable — Preview external commands for sudo/proxychains/strace.

# ─── Colors ───────────────────────────────────────────────
local _c_reset=$'\033[0m'
local _c_bold=$'\033[1m'
local _c_cyan=$'\033[36m'
local _c_yellow=$'\033[33m'
local _c_dim=$'\033[2m'

# ─── Route: options (flags starting with -) ───────────────
if [[ $word == -* ]]; then
  print -r -- "${_c_bold}${_c_cyan}${word}${_c_reset}"
  [[ -n $desc ]] && print -r -- "${_c_dim}${desc}${_c_reset}"
  return 0
fi

# ─── Route: external commands ─────────────────────────────
if [[ $group == *external*command* || $group == *command* ]]; then
  local _cmd_path=${commands[$word]-}
  if [[ -n $_cmd_path ]]; then
    local _type
    _type=$(file "$_cmd_path" 2>/dev/null)
    print -r -- "${_c_bold}${_c_cyan}${word}${_c_reset}"
    print -r -- "${_c_dim}${_cmd_path}${_c_reset}"
    print ""
    if [[ $_type == *text* || $_type == *script* ]]; then
      bat --color=always --decorations=always --style=numbers --line-range=:50 --wrap=character "$_cmd_path" 2>/dev/null || head -50 "$_cmd_path"
    else
      # For binaries, show man page summary
      local _man_output
      _man_output=$(MANPAGER="cat" command man "$word" 2>/dev/null | col -bx 2>/dev/null | head -30)
      [[ -n $_man_output ]] && print -r -- "$_man_output"
    fi
  fi
fi

return 0
