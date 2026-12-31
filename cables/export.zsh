# @cable :fzf-tab:complete:export:*
#
# Export Cable — Show variable name, value, and description.
# Shares logic with env.zsh cable.

# ─── Colors ───────────────────────────────────────────────
local _c_reset=$'\033[0m'
local _c_bold=$'\033[1m'
local _c_cyan=$'\033[36m'
local _c_green=$'\033[32m'
local _c_yellow=$'\033[33m'
local _c_dim=$'\033[2m'

# ─── Route: options (flags starting with -) ───────────────
if [[ $word == -* ]]; then
  print -r -- "${_c_bold}${_c_cyan}${word}${_c_reset}"
  [[ -n $desc ]] && print -r -- "$desc"
  return 0
fi

# ─── Route: environment variables ─────────────────────────
local _varname=${word%%=*}
local _value=${(P)_varname}

print -r -- "${_c_bold}${_c_cyan}\$${_varname}${_c_reset}"
print ""

if [[ -n $_value ]]; then
  if [[ $_value == *:* && ${#_value} -gt 60 ]]; then
    print -r -- "${_c_yellow}Value:${_c_reset}"
    print -r -- "$_value" | tr ':' '\n' | while IFS= read -r _entry; do
      [[ -n $_entry ]] && print -r -- "  ${_c_green}${_entry}${_c_reset}"
    done
  else
    print -r -- "${_c_yellow}Value:${_c_reset} ${_c_green}${_value}${_c_reset}"
  fi
else
  print -r -- "${_c_yellow}Value:${_c_reset} ${_c_dim}(empty)${_c_reset}"
fi

return 0
