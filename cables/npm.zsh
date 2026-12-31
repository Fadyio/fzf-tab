# @cable :fzf-tab:complete:npm:*
#
# NPM Cable — Preview help for npm subcommands and package info.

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

# ─── Route: subcommands ───────────────────────────────────
if [[ $group == *command* || $group == *subcommand* ]]; then
  local _help
  _help=$(npm help "$word" 2>/dev/null)
  if [[ -n $_help ]]; then
    print -r -- "$_help" | bat -l markdown 2>/dev/null || print -r -- "$_help"
  fi
  return 0
fi

# ─── Route: packages ──────────────────────────────────────
if [[ $group == *package* || $group == *dependen* ]]; then
  npm info "$word" 2>/dev/null
  return 0
fi

# ─── Fallback ─────────────────────────────────────────────
local _help
_help=$(npm help "$word" 2>/dev/null)
if [[ -n $_help ]]; then
  print -r -- "$_help" | bat -l markdown 2>/dev/null || print -r -- "$_help"
fi

return 0
