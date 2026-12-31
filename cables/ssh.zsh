# @cable :fzf-tab:complete:ssh:*
# @cable :fzf-tab:complete:scp:*
# @cable :fzf-tab:complete:sftp:*
#
# SSH Cable — Preview for ssh/scp/sftp completions.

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

# ─── Route: users ─────────────────────────────────────────
if [[ $group == *user* ]]; then
  finger "$word" 2>/dev/null
  return 0
fi

# ─── Route: hosts ─────────────────────────────────────────
if [[ $group == *host* || -z $group ]]; then
  grc --colour=on ping -c1 -W2 "$word" 2>/dev/null || ping -c1 -W2 "$word" 2>/dev/null
fi

return 0
