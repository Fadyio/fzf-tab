# @cable :fzf-tab:complete:aws:*
#
# AWS CLI Cable — Context-aware preview for AWS CLI completions.
#
# The aws_completer uses bashcompinit, so the context is always
# "complete:aws:" regardless of depth. We use $words to detect
# whether we're at service level or subcommand level.
#
# Routes based on $words and $word:
#   - flags (--region, --output, etc.) → show flag description
#   - aws <service> (top-level) → short desc + command list
#   - aws <service> <subcommand> → full description + options
#
# Available variables (set by lib/-ttb-preview.tpl):
#   $word     — the currently highlighted completion candidate
#   $group    — the completion group name
#   $desc     — the display description of the candidate
#   $words    — array of words on the command line
#   $realpath — resolved filesystem path (not used here)

# ─── Disable pager (aws help opens man/less/nvim otherwise) ─
export AWS_PAGER=""
export MANPAGER="cat"

# ─── Colors ───────────────────────────────────────────────
local _c_reset=$'\033[0m'
local _c_bold=$'\033[1m'
local _c_cyan=$'\033[36m'
local _c_green=$'\033[32m'
local _c_yellow=$'\033[33m'
local _c_dim=$'\033[2m'

# ─── Raw help (stripped of man formatting) ────────────────
_aws_raw() { aws "$@" help 2>/dev/null | col -b 2>/dev/null }

# ─── Word wrap plain text to fit preview pane ─────────────
_aws_wrap() {
  local width=${COLUMNS:-60}
  (( width > 80 )) && width=80
  fold -s -w "$width"
}

# ─── Determine service from command line ──────────────────
# words[1]=aws, words[2]=service (if present), words[3]=subcommand (if present)
local _aws_service="" _aws_subcmd=""
if (( $#words >= 2 )) && [[ $words[2] != -* ]]; then
  _aws_service=$words[2]
  if (( $#words >= 3 )) && [[ $words[3] != -* ]]; then
    _aws_subcmd=$words[3]
  fi
fi

# ─── Route: options (flags starting with -) ───────────────
if [[ $word == -* ]]; then
  local _raw_help _flag_help

  # Determine which help page to fetch for flag context
  if [[ -n $_aws_subcmd ]]; then
    _raw_help=$(_aws_raw "$_aws_service" "$_aws_subcmd")
  elif [[ -n $_aws_service ]]; then
    _raw_help=$(_aws_raw "$_aws_service")
  else
    _raw_help=$(_aws_raw)
  fi

  # Extract flag description - handles both formats:
  # Format 1 (subcommands): "--flag (type) description on same line"
  # Format 2 (global opts): "--flag (type)\n\n       description on next line"
  _flag_help=$(print -r -- "$_raw_help" | awk -v flag="$word" '
    BEGIN { found=0; output="" }
    # Match the line containing our flag
    !found && index($0, flag) > 0 && /^[[:space:]]+--/ {
      found=1
      line=$0
      gsub(/^[[:space:]]+/, "", line)
      output=line
      next
    }
    # Once found, collect continuation lines
    found {
      # Stop at next flag or section header
      if (/^[[:space:]]+--/ || /^[A-Z]/) { exit }
      # Skip blank lines
      if (/^[[:space:]]*$/) { next }
      # Append description lines
      line=$0
      gsub(/^[[:space:]]+/, "", line)
      if (length(line) > 0) { output = output " " line }
    }
    END { if (output != "") print output }
  ')

  if [[ -n $_flag_help ]]; then
    # Split: "--flag (type) description..." → name="--flag" desc="description..."
    local _flag_name _flag_desc
    if [[ $_flag_help == *') '* ]]; then
      _flag_name=${_flag_help%%') '*}
      _flag_name="${_flag_name})"
      _flag_desc=${_flag_help#*') '}
    else
      _flag_name=$word
      _flag_desc=$_flag_help
    fi
    print -r -- "${_c_bold}${_c_cyan}${_flag_name}${_c_reset}"
    print ""
    print -r -- "$_flag_desc" | _aws_wrap
  else
    print -r -- "${_c_bold}${_c_cyan}${word}${_c_reset}"
    print ""
    [[ -n $desc ]] && print -r -- "$desc"
  fi
  return 0
fi

# ─── Route: subcommand help (within a service) ────────────
if [[ -n $_aws_service ]]; then
  local _raw_help
  _raw_help=$(_aws_raw "$_aws_service" "$word")

  # Description
  local _desc_text
  _desc_text=$(print -r -- "$_raw_help" | awk '
    /^DESCRIPTION/ { in_desc=1; next }
    /^[A-Z]/ && in_desc { exit }
    in_desc { gsub(/^[[:space:]]+/, ""); if (NF || started) { started=1; print } }
  ')

  # Synopsis
  local _syn_text
  _syn_text=$(print -r -- "$_raw_help" | awk '
    /^SYNOPSIS/ { in_syn=1; next }
    /^[A-Z]/ && in_syn { exit }
    in_syn { gsub(/^[[:space:]]+/, ""); if (NF || started) { started=1; print } }
  ')

  if [[ -n $_desc_text ]]; then
    print -r -- "${_c_bold}${_c_yellow}DESCRIPTION${_c_reset}"
    print -r -- "$_desc_text" | _aws_wrap
  fi
  if [[ -n $_syn_text ]]; then
    print ""
    print -r -- "${_c_bold}${_c_yellow}SYNOPSIS${_c_reset}"
    print -r -- "${_c_dim}"
    print -r -- "$_syn_text" | _aws_wrap
    print -r -- "${_c_reset}"
  fi
  return 0
fi

# ─── Route: service help (top-level) ─────────────────────
local _raw_help
_raw_help=$(_aws_raw "$word")

# Short description (up to first period)
local _desc_text
_desc_text=$(print -r -- "$_raw_help" | awk '
  /^DESCRIPTION/ { in_desc=1; next }
  /^[A-Z]/ && in_desc { exit }
  in_desc {
    gsub(/^[[:space:]]+/, "")
    if (/^$/) next
    desc = desc (desc ? " " : "") $0
    if (match(desc, /\./)) { print substr(desc, 1, RSTART); exit }
  }
')

# Command list
local _cmds_text
_cmds_text=$(print -r -- "$_raw_help" | awk '
  /^AVAILABLE COMMANDS/ || /^COMMANDS/ { in_cmds=1; next }
  /^[A-Z]/ && in_cmds { exit }
  in_cmds { gsub(/^[[:space:]]+/, ""); if (/^o /) { sub(/^o /, ""); print } }
')

if [[ -n $_desc_text ]]; then
  print -r -- "$_desc_text" | _aws_wrap
  print ""
fi
if [[ -n $_cmds_text ]]; then
  print -r -- "${_c_bold}${_c_yellow}COMMANDS${_c_reset}"
  print -r -- "$_cmds_text" | while IFS= read -r _cmd; do
    print -r -- "  ${_c_green}${_cmd}${_c_reset}"
  done
fi
return 0
