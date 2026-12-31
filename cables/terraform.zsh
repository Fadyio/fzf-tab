# @cable :fzf-tab:complete:terraform:argument-1
# @cable :fzf-tab:complete:terraform-workspace:*
# @cable :fzf-tab:complete:terraform-init:*
# @cable :fzf-tab:complete:terraform-plan:*
# @cable :fzf-tab:complete:terraform-apply:*
#
# Terraform Cable — Context-aware preview for terraform completions.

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

# ─── Route: subcommand help ───────────────────────────────
local _help
_help=$(terraform "$word" --help 2>/dev/null)
if [[ -n $_help ]]; then
  print -r -- "$_help" | while IFS= read -r _line; do
    if [[ $_line == Usage:* || $_line == usage:* ]]; then
      print -r -- "${_c_bold}${_c_yellow}${_line}${_c_reset}"
    elif [[ $_line == [[:space:]]*-* ]]; then
      print -r -- "${_c_cyan}${_line}${_c_reset}"
    elif [[ $_line == [[:space:]]* && -n $_line ]]; then
      print -r -- "${_c_dim}${_line}${_c_reset}"
    else
      print -r -- "$_line"
    fi
  done
fi

return 0
