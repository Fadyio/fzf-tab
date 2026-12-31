# @cable :fzf-tab:complete:docker-container:argument-1
# @cable :fzf-tab:complete:docker-image:argument-1
# @cable :fzf-tab:complete:docker-inspect:*
# @cable :fzf-tab:complete:docker-run:argument-1
# @cable :fzf-tab:complete:docker-images:argument-1
# @cable :fzf-tab:complete:docker:argument-1
# @cable :fzf-tab:complete:docker-help:argument-1
# @cable :fzf-tab:complete:docker-logs:*
# @cable :fzf-tab:complete:docker-stop:*
# @cable :fzf-tab:complete:docker-start:*
# @cable :fzf-tab:complete:docker-rm:*
# @cable :fzf-tab:complete:docker-exec:*
# @cable :fzf-tab:complete:docker-ps:*
# @cable :fzf-tab:complete:docker-pull:*
# @cable :fzf-tab:complete:docker-push:*
# @cable :fzf-tab:complete:docker-build:*
# @cable :fzf-tab:complete:docker-compose:argument-1
#
# Docker Cable — Context-aware preview for Docker completions.
#
# Routes based on $group:
#   - docker subcommands → show help
#   - docker container subcommands → show container help
#   - docker image subcommands → show image help
#   - docker inspect → show JSON inspection
#   - docker run/images → show image details
#   - docker logs/stop/start/rm/exec → show container info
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

# ─── Route: docker top-level subcommand help ──────────────
if [[ $group == *command* || $group == *subcommand* ]]; then
  local _help
  _help=$(docker help "$word" 2>/dev/null)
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
  fi
  return 0
fi

# ─── Route: container operations ──────────────────────────
if [[ $group == *container* || $group == *running* || $group == *stopped* ]]; then
  local _output
  _output=$(docker inspect "$word" 2>/dev/null)
  if [[ -n $_output ]]; then
    print -r -- "$_output" | bat -l json 2>/dev/null || print -r -- "$_output"
  fi
  return 0
fi

# ─── Route: image operations ─────────────────────────────
if [[ $group == *image* || $group == *repository* ]]; then
  docker images "$word" 2>/dev/null
  return 0
fi

# ─── Fallback: try inspect, then help ────────────────────
local _output
_output=$(docker inspect "$word" 2>/dev/null)
if [[ -n $_output ]]; then
  print -r -- "$_output" | bat -l json 2>/dev/null || print -r -- "$_output"
  return 0
fi

# Last resort: try help
local _help
_help=$(docker help "$word" 2>/dev/null || docker "$word" --help 2>/dev/null)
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
fi

return 0
