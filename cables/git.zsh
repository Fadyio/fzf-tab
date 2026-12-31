# @cable :fzf-tab:complete:git-add:*
# @cable :fzf-tab:complete:git-restore:*
# @cable :fzf-tab:complete:git-blame:*
# @cable :fzf-tab:complete:git-branch:*
# @cable :fzf-tab:complete:git-switch:*
# @cable :fzf-tab:complete:git-check-ignore:*
# @cable :fzf-tab:complete:git-checkout:*
# @cable :fzf-tab:complete:git-describe:*
# @cable :fzf-tab:complete:git-diff:*
# @cable :fzf-tab:complete:git-cherry-pick:*
# @cable :fzf-tab:complete:git-help:*
# @cable :fzf-tab:complete:git-log:*
# @cable :fzf-tab:complete:git-push:*
# @cable :fzf-tab:complete:git-pull:*
# @cable :fzf-tab:complete:git-fetch:*
# @cable :fzf-tab:complete:git-reflog:*
# @cable :fzf-tab:complete:git-show:*
# @cable :fzf-tab:complete:git-stash:*
# @cable :fzf-tab:complete:git-rebase:*
# @cable :fzf-tab:complete:git-merge:*
# @cable :fzf-tab:complete:git-reset:*
# @cable :fzf-tab:complete:git-revert:*
# @cable :fzf-tab:complete:git-tag:*
# @cable :fzf-tab:complete:git-remote:*
# @cable :fzf-tab:complete:git-clone:*
# @cable2 :fzf-tab:complete:git-checkout:*
# @cable2 :fzf-tab:complete:git-switch:*
# @cable2 :fzf-tab:complete:git-branch:*
# @cable2 :fzf-tab:complete:git-merge:*
# @cable2 :fzf-tab:complete:git-rebase:*
#
# Git Cable — Context-aware preview for git completions.
#
# Available variables (set by lib/-ttb-preview.tpl):
#   $word     — the currently highlighted completion candidate
#   $group    — the completion group name
#   $desc     — the display description of the candidate
#   $realpath — resolved filesystem path (not used here)
#   $TTB_PANE — 1 (primary preview) or 2 (secondary preview, @cable2)

local _file=${realpath#--*=}

# ─── Colors ───────────────────────────────────────────────
local _c_reset=$'\033[0m'
local _c_bold=$'\033[1m'
local _c_cyan=$'\033[36m'
local _c_yellow=$'\033[33m'
local _c_dim=$'\033[2m'

# ─── Disable pager for git help ───────────────────────────
export GIT_PAGER="cat"
export MANPAGER="cat"

# ─── Pane 2 (secondary preview): diff stat vs HEAD ──────
if [[ ${TTB_PANE:-1} == 2 ]]; then
  if [[ -n $word ]]; then
    command git diff --stat --color=always HEAD..."$word" 2>/dev/null \
      || command git diff --stat --color=always "$word" 2>/dev/null
  fi
  return 0
fi

# ─── Route: options (flags starting with -) ───────────────
if [[ $word == -* ]]; then
  print -r -- "${_c_bold}${_c_cyan}${word}${_c_reset}"
  [[ -n $desc ]] && print -r -- "${_c_dim}${desc}${_c_reset}"
  return 0
fi

# ─── Preview width for wrapping ───────────────────────────
local -i _pw=${COLUMNS:-80}
(( _pw > 120 )) && _pw=120

# ─── Route: branches ─────────────────────────────────────
if [[ $group == *branch* || $group == *head* ]]; then
  command git log --graph --color=always --decorate -20 \
    --format="%C(auto)%h%d %C(reset)%w(${_pw},0,9)%s%C(reset) %C(dim)- %an, %ar%C(reset)" \
    "$word" 2>/dev/null
  return 0
fi

# ─── Route: tags ──────────────────────────────────────────
if [[ $group == *tag* ]]; then
  command git tag -l --format='%(contents)' "$word" 2>/dev/null | head -20
  command git log --color=always -5 \
    --format="%C(auto)%h %C(reset)%w(${_pw},0,9)%s%C(reset) %C(dim)- %ar%C(reset)" \
    "$word" 2>/dev/null
  return 0
fi

# ─── Route: remotes ───────────────────────────────────────
if [[ $group == *remote* ]]; then
  command git remote show "$word" 2>/dev/null
  return 0
fi

# ─── Route: hosts (push/pull/fetch) ──────────────────────
if [[ $group == *host* ]]; then
  grc --colour=on ping -c1 -W2 "$word" 2>/dev/null || ping -c1 -W2 "$word" 2>/dev/null
  return 0
fi

# ─── Route: commit objects ────────────────────────────────
if [[ $group == *commit* || $group == *revision* || $group == *object* ]]; then
  command git show --color=always --stat "$word" 2>/dev/null
  return 0
fi

# ─── Route: reflog ────────────────────────────────────────
if [[ $group == *reference* || $group == *reflog* ]]; then
  command git reflog --color=always \
    --format="%C(auto)%h %C(reset)%w(${_pw},0,9)%gs%C(reset) %C(dim)- %ar%C(reset)" \
    "$word" 2>/dev/null
  return 0
fi

# ─── Route: stash ─────────────────────────────────────────
if [[ $group == *stash* ]]; then
  command git stash show -p --color=always "$word" 2>/dev/null
  return 0
fi

# ─── Route: untracked files ───────────────────────────────
if [[ $group == *untracked* ]]; then
  if [[ -f $_file ]]; then
    bat --color=always --decorations=always --style=numbers --line-range=:50 --wrap=character "$_file" 2>/dev/null || head -50 "$_file"
  elif [[ -d $_file ]]; then
    if (( $+commands[eza] )); then
      eza --icons --color=always -1 "$_file" 2>/dev/null
    else
      _ttb_ls -la "$_file" 2>/dev/null
    fi
  fi
  return 0
fi

# ─── Route: modified/cached files ─────────────────────────
if [[ $group == *modified* || $group == *changed* ]]; then
  command git diff --color=always "$_file" 2>/dev/null
  return 0
fi

if [[ $group == *cached* || $group == *staged* ]]; then
  command git diff --cached --color=always "$_file" 2>/dev/null || bat --color=always --decorations=always --style=numbers --wrap=character "$_file" 2>/dev/null
  return 0
fi

# ─── Route: tree files (diff/cherry-pick) ─────────────────
if [[ $group == *tree*file* ]]; then
  bat --color=always --decorations=always --style=numbers --line-range=:50 --wrap=character "$_file" 2>/dev/null || head -50 "$_file"
  return 0
fi

# ─── Route: local repository (push/pull) ──────────────────
if [[ $group == *local*repository* ]]; then
  bat --color=always --decorations=always --style=numbers --line-range=:50 --wrap=character "$_file" 2>/dev/null || head -50 "$_file"
  return 0
fi

# ─── Fallback: try diff, then file preview, then log ──────
if [[ -n $realpath && -f $_file ]]; then
  command git diff --color=always "$_file" 2>/dev/null || bat --color=always --decorations=always --style=numbers --line-range=:50 --wrap=character "$_file" 2>/dev/null || head -50 "$_file"
elif [[ -n $word ]]; then
  command git log --graph --color=always --decorate -15 \
    --format="%C(auto)%h%d %C(reset)%w(${_pw},0,9)%s%C(reset) %C(dim)- %an, %ar%C(reset)" \
    "$word" 2>/dev/null || command git show --color=always "$word" 2>/dev/null
fi

return 0
