# @cable :fzf-tab:complete:make:*
# @cable :fzf-tab:complete:gmake:*
# @cable :fzf-tab:complete:bmake:*
# @cable :fzf-tab:complete:dmake:*
# @cable :fzf-tab:complete:pmake:*
#
# Make Cable — Preview make targets, variables, and files.
#
# Routes based on $group:
#   - make target → dry-run showing what would execute
#   - make variable → show variable definition
#   - file → preview the file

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

case $group in
  *target*)
    local _output
    _output=$(make -n "$word" 2>/dev/null)
    if [[ -n $_output ]]; then
      print -r -- "$_output" | bat -l sh 2>/dev/null || print -r -- "$_output"
    fi
    ;;
  *variable*)
    local _output
    _output=$(make -pq 2>/dev/null | grep "^$word = " 2>/dev/null)
    if [[ -n $_output ]]; then
      print -r -- "$_output" | bat -l sh 2>/dev/null || print -r -- "$_output"
    fi
    ;;
  *file*)
    local _file=${realpath:-$word}
    if [[ -f $_file ]]; then
      bat --color=always --decorations=always --style=numbers --line-range=:50 --wrap=character "$_file" 2>/dev/null || head -50 "$_file" 2>/dev/null
    fi
    ;;
  *)
    local _output
    _output=$(make -n "$word" 2>/dev/null)
    if [[ -n $_output ]]; then
      print -r -- "$_output" | bat -l sh 2>/dev/null || print -r -- "$_output"
    fi
    ;;
esac

return 0
