# @cable :fzf-tab:complete:sysctl:*
#
# Sysctl Cable — Preview sysctl variable values.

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

# ─── Route: sysctl variables ──────────────────────────────
if [[ $group == *sysctl*variable* || -z $group ]]; then
  local _output
  _output=$(sysctl "$word" 2>/dev/null)
  if [[ -n $_output ]]; then
    print -r -- "$_output" | bat -l toml 2>/dev/null || print -r -- "$_output"
  fi
fi

return 0
