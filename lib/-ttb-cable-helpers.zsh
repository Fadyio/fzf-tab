# Cable Helpers — Runtime utility wrappers for cable scripts.
#
# Sourced automatically before each cable executes. Provides graceful-fallback
# wrappers for optional preview and utility commands so that cable scripts can
# rely on a consistent interface regardless of which tools are installed.
# If a tool is unavailable, a sensible fallback is used (e.g., bat → cat).

# bat: Syntax-highlighted file viewer (with fallback to cat)
if (( $+commands[bat] )); then
  bat() { command bat --color=always -p "$@" }
elif (( $+commands[batcat] )); then
  bat() { command batcat --color=always -p "$@" }
else
  bat() {
    # Strip bat-specific flags that cat doesn't understand
    local -a _args=()
    local _a _skip_next=0
    for _a in "$@"; do
      if (( _skip_next )); then _skip_next=0; continue; fi
      case $_a in
        -l|--language|--style|--line-range|--wrap|--theme|--decorations|--paging|--tabs)
          _skip_next=1 ;;
        -l*|--language=*|--style=*|--line-range=*|--wrap=*|--theme=*|--color=*|--decorations=*|--paging=*|-p|-pp|--plain|--tabs=*)
          ;;
        *)
          _args+=("$_a") ;;
      esac
    done
    command cat "${_args[@]}"
  }
fi

if (( ! $+commands[mdcat] )); then
  if (( $+commands[paper] )); then
    mdcat() { command paper "$@" }
  elif (( $+commands[mdless] )); then
    mdcat() { command mdless "$@" }
  elif (( $+commands[glow] )); then
    mdcat() { command glow "$@" }
  else
    mdcat() { bat -lmarkdown "$@" }
  fi
fi

if (( ! $+commands[finger] )); then
  if (( $+commands[pinky] )); then
    finger() { command pinky "$@" }
  else
    finger() { id "${@[-1]}" 2>/dev/null || command whoami }
  fi
fi

(( $+commands[pandoc] )) || pandoc() { command cat "${@[-1]}" ;}
(( $+commands[grc] )) || grc() {
  (( $# >= 2 )) || return 0
  "${(@)@[2,-1]}"
}

if (( $+commands[less] )) && [[ -x ~/.lessfilter ]]; then
  less() { ~/.lessfilter "$@" || command less "$@" ;}
else
  (( $+commands[less] )) || less() { command cat "$@" ;}
fi

# https://bixense.com/clicolors/
export CLICOLOR_FORCE=1
export SYSTEMD_COLORS=1

# Portable ls with color support (macOS uses -G, GNU uses --color=always)
_ttb_ls() {
  if [[ $OSTYPE == (darwin|freebsd)* ]]; then
    command ls -G "$@"
  else
    command ls --color=always "$@" 2>/dev/null || command ls "$@"
  fi
}

# Common cable color variables (avoids repetition in every cable file)
export _ttb_c_reset=$'\033[0m'
export _ttb_c_bold=$'\033[1m'
export _ttb_c_cyan=$'\033[36m'
export _ttb_c_green=$'\033[32m'
export _ttb_c_yellow=$'\033[33m'
export _ttb_c_magenta=$'\033[35m'
export _ttb_c_white=$'\033[37m'
export _ttb_c_dim=$'\033[2m'
