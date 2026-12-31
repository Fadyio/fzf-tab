# @cable :fzf-tab:complete:stat:*
#
# Stat Cable — Preview file metadata.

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

# ─── Route: files ─────────────────────────────────────────
local _file=${realpath:-$word}
if [[ -e $_file || -L $_file ]]; then
  print -r -- "${_c_bold}${_c_cyan}${_file:t}${_c_reset}"
  print ""
  stat "$_file" 2>/dev/null
  if [[ -f $_file ]]; then
    print ""
    print -r -- "${_c_dim}───────────────────────────────────${_c_reset}"
    bat --color=always --decorations=always --style=numbers --line-range=:30 --wrap=character "$_file" 2>/dev/null || head -30 "$_file" 2>/dev/null
  fi
fi

return 0
