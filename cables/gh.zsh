# @cable :fzf-tab:complete:gh:argument-1
# @cable :fzf-tab:complete:gh-pr:*
# @cable :fzf-tab:complete:gh-issue:*
# @cable :fzf-tab:complete:gh-repo:*
# @cable :fzf-tab:complete:gh-repo-delete:*
# @cable :fzf-tab:complete:gh-run:*
# @cable :fzf-tab:complete:gh-workflow:*
# @cable :fzf-tab:complete:gh-release:*
# @cable :fzf-tab:complete:gh-gist:*
#
# GitHub CLI Cable — Context-aware preview for gh completions.
#
# Routes based on $group:
#   - gh subcommands → show help
#   - gh pr → show PR details
#   - gh issue → show issue details
#   - gh repo → show repo info
#   - gh run/workflow → show run/workflow details
#
# Available variables (set by lib/-ttb-preview.tpl):
#   $word     — the currently highlighted completion candidate
#   $group    — the completion group name
#   $desc     — the display description of the candidate
#   $realpath — resolved filesystem path (not used here)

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
if [[ $group == *command* || $group == *subcommand* ]]; then
  gh help "$word" 2>/dev/null
  return 0
fi

# ─── Route: pull requests ─────────────────────────────────
if [[ $group == *pull*request* || $group == *pr* ]]; then
  gh pr view "$word" 2>/dev/null
  return 0
fi

# ─── Route: issues ────────────────────────────────────────
if [[ $group == *issue* ]]; then
  gh issue view "$word" 2>/dev/null
  return 0
fi

# ─── Route: repos ─────────────────────────────────────────
if [[ $group == *repo* ]]; then
  gh repo view "$word" 2>/dev/null
  return 0
fi

# ─── Route: workflow runs ─────────────────────────────────
if [[ $group == *run* ]]; then
  gh run view "$word" 2>/dev/null
  return 0
fi

if [[ $group == *workflow* ]]; then
  gh workflow view "$word" 2>/dev/null
  return 0
fi

# ─── Fallback: help ───────────────────────────────────────
gh help "$word" 2>/dev/null

return 0
