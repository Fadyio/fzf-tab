# @cable :fzf-tab:complete:which:*
# @cable :fzf-tab:complete:type:*
# @cable :fzf-tab:complete:whence:*
#
# Which Cable — Preview command location and info.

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

# ─── Route: commands ──────────────────────────────────────
local _cmd_path=${commands[$word]-}
if [[ -n $_cmd_path && -f $_cmd_path ]]; then
  local _type
  _type=$(file "$_cmd_path" 2>/dev/null)
  print -r -- "${_c_bold}${_c_cyan}${word}${_c_reset}"
  print -r -- "${_c_dim}${_cmd_path}${_c_reset}"
  [[ -n $_type ]] && print -r -- "${_c_dim}${_type#*: }${_c_reset}"
  print ""
  if [[ $_type == *text* || $_type == *script* ]]; then
    bat --color=always --decorations=always --style=numbers --line-range=:30 --wrap=character "$_cmd_path" 2>/dev/null || head -30 "$_cmd_path"
  fi
else
  # Might be a builtin or alias
  print -r -- "${_c_bold}${_c_cyan}${word}${_c_reset}"
  whence -v "$word" 2>/dev/null
fi

return 0
