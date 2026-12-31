# @cable :fzf-tab:complete:brew-install:*
# @cable :fzf-tab:complete:brew-uninstall:*
# @cable :fzf-tab:complete:brew-info:*
# @cable :fzf-tab:complete:brew-cleanup:*
# @cable :fzf-tab:complete:brew-list:*
# @cable :fzf-tab:complete:brew-ls:*
# @cable :fzf-tab:complete:brew-tap:*
# @cable :fzf-tab:complete:brew-upgrade:*
# @cable :fzf-tab:complete:brew-outdated:*
# @cable :fzf-tab:complete:brew:argument-1
#
# Brew Cable — Context-aware preview for all Homebrew completions.
#
# Routes based on $group:
#   - brew subcommands (argument-1) → show --help
#   - brew list/ls packages → show installed files
#   - brew tap → show tap info
#   - brew install/uninstall/info/cleanup/upgrade/outdated → formatted package info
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
local _c_green=$'\033[32m'
local _c_yellow=$'\033[33m'
local _c_magenta=$'\033[35m'
local _c_white=$'\033[37m'
local _c_dim=$'\033[2m'

# ─── Route: options (flags starting with -) ───────────────
if [[ $word == -* ]]; then
  print -r -- "${_c_bold}${_c_cyan}${word}${_c_reset}"
  [[ -n $desc ]] && print -r -- "${_c_dim}${desc}${_c_reset}"
  return 0
fi

# ─── Route: brew subcommand help ──────────────────────────
# When completing the first argument to brew, $group is typically
# "command" or "built-in command" or "external command"
if [[ $group == *command* || $group == *subcommand* ]]; then
  local _help
  _help=$(brew "$word" --help 2>/dev/null)
  if [[ -n $_help ]]; then
    print -r -- "$_help" | while IFS= read -r _line; do
      if [[ $_line == Usage:* || $_line == usage:* || $_line == *Usage:* ]]; then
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
fi

# ─── Route: brew list/ls — show installed files ───────────
if [[ $group == *installed* ]]; then
  brew list "$word" 2>/dev/null
  return 0
fi

# ─── Route: brew tap — show tap info ─────────────────────
if [[ $group == *tap* ]]; then
  brew tap-info "$word" 2>/dev/null
  return 0
fi

# ─── Route: package info (default) ───────────────────────
local _brew_raw
_brew_raw=$(brew info "$word" 2>/dev/null) || return 0
[[ -n $_brew_raw ]] || return 0

local _in_languages=0 _in_analytics=0
local _line _name="" _desc_text="" _url="" _from=""
local _install_status="" _install_path="" _install_date="" _install_size=""
local -a _sections=() _deps=() _artifacts=() _requirements=() _analytics=()
local -i _past_header=0

while IFS= read -r _line; do
  if [[ $_line == "==> Languages"* ]]; then
    _in_languages=1
    continue
  fi
  if (( _in_languages )); then
    [[ $_line == "==>"* ]] && _in_languages=0 || continue
  fi

  if [[ -z $_name && $_line == "==>"* ]]; then
    _name=${_line#==> }
    continue
  fi

  if (( ! _past_header )); then
    if [[ $_line == "==>"* ]]; then
      _past_header=1
    elif [[ -z $_desc_text && -n $_line && $_line != http* && $_line != "Installed"* && $_line != "Not installed"* && $_line != "  "* && $_line != "From:"* && $_line != "Bottle"* ]]; then
      _desc_text=$_line
      continue
    elif [[ $_line == http* && -z $_url ]]; then
      _url=$_line
      continue
    elif [[ $_line == "Installed"* || $_line == "Not installed"* ]]; then
      _install_status=$_line
      continue
    elif [[ $_line == "/"* && $_line == *"("*")"* ]]; then
      _install_path=$_line
      continue
    elif [[ $_line == "  Installed on"* ]]; then
      _install_date=${_line##  }
      continue
    elif [[ $_line == "From:"* ]]; then
      _from=${_line#From: }
      continue
    elif [[ $_line == "Bottle Size:"* || $_line == "Installed Size:"* ]]; then
      [[ -z $_install_size ]] && _install_size=$_line || _install_size+="  $_line"
      continue
    else
      continue
    fi
  fi

  if [[ $_line == "==> Dependencies"* ]]; then
    _sections+=("deps")
    continue
  elif [[ $_line == "==> Requirements"* ]]; then
    _sections+=("reqs")
    continue
  elif [[ $_line == "==> Artifacts"* ]]; then
    _sections+=("artifacts")
    continue
  elif [[ $_line == "==> Options"* ]]; then
    _sections+=("options")
    continue
  elif [[ $_line == "==> Analytics"* ]]; then
    _in_analytics=1
    continue
  elif [[ $_line == "==>"* ]]; then
    _sections+=("other")
    continue
  fi

  if (( _in_analytics )); then
    [[ -n $_line ]] && _analytics+=("$_line")
    continue
  fi

  case ${_sections[-1]-} in
    deps) [[ -n $_line ]] && _deps+=("$_line") ;;
    reqs) [[ -n $_line ]] && _requirements+=("$_line") ;;
    artifacts) [[ -n $_line ]] && _artifacts+=("$_line") ;;
  esac
done <<< "$_brew_raw"

print ""
print "  ${_c_bold}${_c_cyan}${_name}${_c_reset}"

if [[ -n $_desc_text ]]; then
  print "  ${_c_white}${_desc_text}${_c_reset}"
fi

if [[ -n $_url ]]; then
  print "  ${_c_dim}${_url}${_c_reset}"
fi

print ""

if [[ -n $_install_status ]]; then
  if [[ $_install_status == "Not installed"* ]]; then
    print "  ${_c_yellow}○  Not installed${_c_reset}"
  else
    print "  ${_c_green}●  ${_install_status}${_c_reset}"
  fi
  if [[ -n $_install_path ]]; then
    print "  ${_c_dim}   ${_install_path}${_c_reset}"
  fi
  if [[ -n $_install_date ]]; then
    print "  ${_c_dim}   ${_install_date}${_c_reset}"
  fi
  if [[ -n $_install_size ]]; then
    print "  ${_c_dim}   ${_install_size}${_c_reset}"
  fi
  print ""
fi

if [[ -n $_from ]]; then
  print "  ${_c_dim}From: ${_from}${_c_reset}"
  print ""
fi

if (( $#_deps )); then
  print "  ${_c_bold}Dependencies${_c_reset}"
  for _line in "${_deps[@]}"; do
    print "  ${_c_dim}├─${_c_reset} ${_line}"
  done
  print ""
fi

if (( $#_requirements )); then
  print "  ${_c_bold}Requirements${_c_reset}"
  for _line in "${_requirements[@]}"; do
    print "  ${_c_dim}├─${_c_reset} ${_line}"
  done
  print ""
fi

if (( $#_artifacts )); then
  print "  ${_c_bold}Artifacts${_c_reset}"
  for _line in "${_artifacts[@]}"; do
    print "  ${_c_dim}├─${_c_reset} ${_line}"
  done
  print ""
fi

if (( $#_analytics )); then
  print "  ${_c_dim}Popularity${_c_reset}"
  for _line in "${_analytics[@]}"; do
    if [[ $_line == install:* ]]; then
      print "  ${_c_magenta}▼${_c_reset} ${_line#install: }"
    fi
  done
fi

return 0
