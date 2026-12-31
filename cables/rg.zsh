# @cable :fzf-tab:complete:rg:*
#
# Ripgrep Cable — Context-aware preview for rg completions.

# ─── Colors ───────────────────────────────────────────────
local _c_reset=$'\033[0m'
local _c_bold=$'\033[1m'
local _c_cyan=$'\033[36m'
local _c_dim=$'\033[2m'

# ─── Route: options (flags starting with -) ───────────────
if [[ $word == -* ]]; then
  print -r -- "${_c_bold}${_c_cyan}${word}${_c_reset}"
  [[ -n $desc ]] && print -r -- "${_c_dim}${desc}${_c_reset}"
  return 0
fi

# ─── Route: files ─────────────────────────────────────────
local _file=${realpath:-$word}
if [[ -f $_file ]]; then
  bat --color=always --decorations=always --style=numbers --line-range=:50 --wrap=character "$_file" 2>/dev/null || head -50 "$_file" 2>/dev/null
elif [[ -d $_file ]]; then
  if (( $+commands[eza] )); then
    eza --icons --color=always -1 "$_file" 2>/dev/null
  else
    _ttb_ls -1 "$_file" 2>/dev/null
  fi
fi

return 0
