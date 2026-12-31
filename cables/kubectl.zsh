# @cable :fzf-tab:complete:kubectl:argument-1
# @cable :fzf-tab:complete:kubectl-get:*
# @cable :fzf-tab:complete:kubectl-describe:*
# @cable :fzf-tab:complete:kubectl-logs:*
# @cable :fzf-tab:complete:kubectl-delete:*
# @cable :fzf-tab:complete:kubectl-apply:*
# @cable :fzf-tab:complete:kubectl-exec:*
# @cable :fzf-tab:complete:kubectl-edit:*
# @cable :fzf-tab:complete:kubectl-scale:*
#
# Kubectl Cable — Context-aware preview for kubectl completions.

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
if [[ $group == *command* || $group == *subcommand* || (-z $realpath && -z $group) ]]; then
  local _help
  _help=$(kubectl "$word" --help 2>/dev/null)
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
    return 0
  fi
fi

# ─── Route: pods ──────────────────────────────────────────
if [[ $group == *pod* ]]; then
  kubectl describe pod "$word" 2>/dev/null | head -40
  return 0
fi

# ─── Route: namespaces ────────────────────────────────────
if [[ $group == *namespace* ]]; then
  kubectl get all -n "$word" 2>/dev/null | head -30
  return 0
fi

# ─── Route: resources ─────────────────────────────────────
if [[ $group == *resource* || $group == *type* ]]; then
  kubectl explain "$word" 2>/dev/null | head -30
  return 0
fi

# ─── Fallback ─────────────────────────────────────────────
[[ -n $desc ]] && print -r -- "${_c_dim}${desc}${_c_reset}"

return 0
