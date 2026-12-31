# @cable :fzf-tab:complete:file:*
#
# File Cable — Preview file type, metadata, and content.

# ─── Colors ───────────────────────────────────────────────
local _c_reset=$'\033[0m'
local _c_bold=$'\033[1m'
local _c_cyan=$'\033[36m'
local _c_green=$'\033[32m'
local _c_yellow=$'\033[33m'
local _c_dim=$'\033[2m'

local _file=${realpath:-$word}
[[ -e $_file || -L $_file ]] || return 0

# ─── File type ────────────────────────────────────────────
local _type _width=${COLUMNS:-60}
(( _width > 80 )) && _width=80
_type=$(file -b "$_file" 2>/dev/null)
print -r -- "${_c_bold}${_c_cyan}${_file:t}${_c_reset}"
print -r -- "$_type" | fold -s -w "$_width"
print ""

# ─── Metadata ─────────────────────────────────────────────
local _size _perms _mod
if [[ $OSTYPE == darwin* ]]; then
  _size=$(stat -f '%z' "$_file" 2>/dev/null)
  _perms=$(stat -f '%Sp' "$_file" 2>/dev/null)
  _mod=$(stat -f '%Sm' -t '%Y-%m-%d %H:%M' "$_file" 2>/dev/null)
else
  _size=$(stat -c '%s' "$_file" 2>/dev/null)
  _perms=$(stat -c '%A' "$_file" 2>/dev/null)
  _mod=$(stat -c '%y' "$_file" 2>/dev/null)
  _mod=${_mod%.*}
fi

# Human-readable size
local _hsize
if [[ -n $_size ]]; then
  if (( _size >= 1073741824 )); then
    _hsize="$(( _size / 1073741824 ))G"
  elif (( _size >= 1048576 )); then
    _hsize="$(( _size / 1048576 ))M"
  elif (( _size >= 1024 )); then
    _hsize="$(( _size / 1024 ))K"
  else
    _hsize="${_size}B"
  fi
fi

[[ -n $_perms ]] && print -r -- "${_c_yellow}Perms:${_c_reset}    ${_perms}"
[[ -n $_hsize ]] && print -r -- "${_c_yellow}Size:${_c_reset}     ${_hsize}"
[[ -n $_mod ]]   && print -r -- "${_c_yellow}Modified:${_c_reset} ${_mod}"

# ─── Content preview ──────────────────────────────────────
if [[ -f $_file && -r $_file ]]; then
  # Skip binary files
  if [[ $_type == *text* || $_type == *JSON* || $_type == *XML* || $_type == *script* || $_type == *empty* ]]; then
    print ""
    print -r -- "${_c_dim}───────────────────────────────────${_c_reset}"
    if (( $+commands[bat] )); then
      bat --color=always --decorations=always --style=numbers --line-range=:50 --wrap=character "$_file" 2>/dev/null
    elif (( $+commands[batcat] )); then
      batcat --color=always --style=numbers --line-range=:50 --wrap=character "$_file" 2>/dev/null
    else
      head -n 50 "$_file" 2>/dev/null
    fi
  fi
elif [[ -d $_file ]]; then
  print ""
  print -r -- "${_c_dim}───────────────────────────────────${_c_reset}"
  if (( $+commands[eza] )); then
    eza --icons --color=always -1 "$_file" 2>/dev/null
  else
    _ttb_ls -1 "$_file" 2>/dev/null
  fi
fi

return 0
