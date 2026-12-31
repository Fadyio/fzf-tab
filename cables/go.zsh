# @cable :fzf-tab:complete:go:argument-1
# @cable :fzf-tab:complete:go-get:*
# @cable :fzf-tab:complete:go-install:*
# @cable :fzf-tab:complete:go-mod:argument-1
# @cable :fzf-tab:complete:go-tool:argument-1
# @cable :fzf-tab:complete:go-test:*
# @cable :fzf-tab:complete:go-build:*
# @cable :fzf-tab:complete:go-run:*
#
# Go Cable — Context-aware preview for Go completions.
#
# Handles:
#   - go <subcommand> → show help
#   - go get/install <pkg> → show package docs
#   - go mod <subcommand> → show mod help
#   - go tool <tool> → show tool help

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
if [[ -z $realpath ]]; then
  local _help
  _help=$(go help "$word" 2>/dev/null)
  if [[ -n $_help ]]; then
    print -r -- "$_help" | while IFS= read -r _line; do
      if [[ $_line == usage:* || $_line == Usage:* ]]; then
        print -r -- "${_c_bold}${_c_yellow}${_line}${_c_reset}"
      elif [[ $_line == [[:space:]]*-* ]]; then
        print -r -- "${_c_cyan}${_line}${_c_reset}"
      elif [[ $_line == [[:space:]]* && -n $_line ]]; then
        print -r -- "${_c_dim}${_line}${_c_reset}"
      else
        print -r -- "$_line"
      fi
    done
    return 0
  fi
fi

# ─── Route: packages (go get/install) ─────────────────────
if [[ -n $word ]]; then
  local _doc
  _doc=$(go doc "$word" 2>/dev/null | head -30)
  if [[ -n $_doc ]]; then
    print -r -- "$_doc"
    return 0
  fi
fi

# ─── Fallback ─────────────────────────────────────────────
[[ -n $desc ]] && print -r -- "${_c_dim}${desc}${_c_reset}"

return 0
