# @cable :fzf-tab:complete:find:*
#
# Find Cable — Context-aware preview for find completions.

# ─── Colors ───────────────────────────────────────────────
local _c_reset=$'\033[0m'
local _c_bold=$'\033[1m'
local _c_cyan=$'\033[36m'
local _c_dim=$'\033[2m'

# ─── Route: options (flags starting with -) ───────────────
if [[ $word == -* ]]; then
  local _flag_help _width=${COLUMNS:-60}
  (( _width > 80 )) && _width=80

  # macOS find uses man page, GNU find uses --help
  _flag_help=$(MANPAGER="cat" man find 2>/dev/null | col -b 2>/dev/null | awk -v flag="$word" '
    BEGIN { found=0; output="" }
    # Match: "     -name pattern" or "     -type c" (indented flag at start)
    !found && /^[[:space:]]+/ && index($0, flag) > 0 {
      # Verify the flag is at the start of the option definition
      line = $0
      gsub(/^[[:space:]]+/, "", line)
      if (index(line, flag) == 1 || index(line, flag) == 2) {
        found = 1
        output = line
        next
      }
    }
    found {
      # Stop at next option (line starting with spaces then -)
      if (/^[[:space:]]+-[a-z]/ && !/^[[:space:]]{10,}/) { exit }
      # Stop at section headers
      if (/^[A-Z]/) { exit }
      # Collect description lines (more indented)
      line = $0
      gsub(/^[[:space:]]+/, "", line)
      if (length(line) > 0) {
        output = output " " line
      }
    }
    END { if (output != "") print output }
  ')

  if [[ -n $_flag_help ]]; then
    # Split into flag name and description
    local _flag_name _flag_desc
    # The flag line looks like: "-name pattern True if..."
    # Find where the description starts (after the flag + args)
    _flag_name=${word}
    _flag_desc=${_flag_help#*"$word"}
    _flag_desc=${_flag_desc##[[:space:]]}
    # Remove argument part (e.g., "pattern " before "True if...")
    if [[ $_flag_desc == [a-z]* ]]; then
      # Has an argument like "pattern" before description
      local _arg=${_flag_desc%% *}
      _flag_desc=${_flag_desc#* }
      _flag_name="${word} ${_arg}"
    fi
    print -r -- "${_c_bold}${_c_cyan}${_flag_name}${_c_reset}"
    print ""
    print -r -- "$_flag_desc" | fold -s -w "$_width"
  else
    print -r -- "${_c_bold}${_c_cyan}${word}${_c_reset}"
    print ""
    [[ -n $desc ]] && print -r -- "$desc" | fold -s -w "$_width"
  fi
  return 0
fi

# ─── Route: files/directories ─────────────────────────────
local _file=${realpath:-$word}
if [[ -d $_file ]]; then
  if (( $+commands[eza] )); then
    eza --icons --color=always -1 "$_file" 2>/dev/null
  else
    _ttb_ls -1 "$_file" 2>/dev/null
  fi
elif [[ -f $_file ]]; then
  if (( $+commands[bat] )); then
    bat --color=always --decorations=always --style=numbers --line-range=:50 --wrap=character "$_file" 2>/dev/null
  elif (( $+commands[batcat] )); then
    batcat --color=always --style=numbers --line-range=:50 --wrap=character "$_file" 2>/dev/null
  else
    head -n 50 "$_file" 2>/dev/null
  fi
fi

return 0
