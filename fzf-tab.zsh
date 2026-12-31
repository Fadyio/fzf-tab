# temporarily change options
'builtin' 'local' '-a' '_ttb_opts'
[[ ! -o 'aliases'         ]] || _ttb_opts+=('aliases')
[[ ! -o 'sh_glob'         ]] || _ttb_opts+=('sh_glob')
[[ ! -o 'no_brace_expand' ]] || _ttb_opts+=('no_brace_expand')
'builtin' 'setopt' 'no_aliases' 'no_sh_glob' 'brace_expand'

# Aliases are not expanded while this file is parsed (no_aliases above), and
# helpers are autoloaded with -U, so there is no need to remove and re-create
# the user's aliases (that cost a subshell on every shell start).

# Expand a completion directory prefix without forking; result in $REPLY.
-ttb-safe-realdir() {
  emulate -L zsh -o no_aliases

  local expanded=${(Q)1}

  case $expanded in
    '~')         REPLY="$HOME/" ;;
    '~/'*)       REPLY="$HOME/${expanded#~/}" ;;
    '~+')        REPLY=$PWD ;;
    '~+'/*)      REPLY="$PWD${expanded#\~+}" ;;
    '$PWD')      REPLY=$PWD ;;
    '$PWD/'*)    REPLY="$PWD/${expanded#\$PWD/}" ;;
    '${PWD}')    REPLY=$PWD ;;
    '${PWD}/'*)  REPLY="$PWD/${expanded#\$\{PWD\}/}" ;;
    '~-')        [[ -n ${OLDPWD-} ]] && REPLY=$OLDPWD || REPLY=$expanded ;;
    '~-/'*)      [[ -n ${OLDPWD-} ]] && REPLY="$OLDPWD/${expanded#~-/}" || REPLY=$expanded ;;
    *)           REPLY=$expanded ;;
  esac
}

# thanks Valodim/zsh-capture-completion
-ttb-compadd() {
  if (( ! ${IN_FZF_TAB:-0} )); then
    builtin compadd "$@"
    return
  fi

  # parse all options
  local -A apre hpre dscrs _oad _mesg
  local -a isfile _opts __ expl
  zparseopts -a _opts P:=apre p:=hpre d:=dscrs X+:=expl O:=_oad A:=_oad D:=_oad f=isfile \
             i: S: s: I: x:=_mesg r: R: W: F: M+: E: q e Q n U C \
             J:=__ V:=__ a=__ l=__ k=__ o::=__ 1=__ 2=__

  # store $curcontext for further usage
  _ttb_curcontext=${curcontext#:}

  # just delegate and leave if any of -O, -A or -D are given or fzf-tab is not enabled
  # or fzf-tab is disabled in the current context
  if (( $#_oad != 0 || ! IN_FZF_TAB )) \
    || { -ttb-zstyle -m disabled-on "any" } \
    || { -ttb-zstyle -m disabled-on "files" && [[ -n $isfile ]] }; then
    builtin compadd "$@"
    return
  fi

  # store matches in $__hits and descriptions in $__dscr
  local -a __hits __dscr
  if (( $#dscrs == 1 )); then
    __dscr=( "${(@P)${(v)dscrs}}" )
  fi
  builtin compadd -A __hits -D __dscr "$@"
  local ret=$?
  if (( $#__hits == 0 )); then
    # The -x option for compadd was added in Zsh 5.9; guard against older versions
    # Also guard against is-at-least being unavailable (though unlikely after autoload)
    if (( $+functions[is-at-least] )) && is-at-least 5.9 && (( $#_mesg != 0 )); then
      builtin compadd -x $_mesg
    fi
    return $ret
  fi

  # only store the first `-X`
  expl=$expl[2]

  # keep order of group description
  [[ -n $expl ]] && _ttb_groups+=$expl

  # store these values in _ttb_compcap
  local -a _ttb_compcap_keys=(apre hpre PREFIX SUFFIX IPREFIX ISUFFIX)
  local key expanded __tmp_value=$'<\0>' # placeholder

  # Shadow PREFIX locally so we can modify it for fzf-tab capture
  # without permanently affecting the shell state for the final compadd.
  local PREFIX="$PREFIX"
  local PREFIX_ORIG="$PREFIX"

  # Sanitize PREFIX locally before capture.
  # We restrict this to approximate/correct contexts to avoid false positives.
  # _approximate injects internal glob flags like (#a1) into PREFIX.
  # Check "14.8.5 Approximate Matching" in Zsh docs (https://zsh.sourceforge.io/Doc/Release/Expansion.html).
  if [[ $_ttb_curcontext == (*approximate*|*correct*) ]]; then
    # 1. Strip (#a1) from start
    PREFIX=${PREFIX/#\(\#a[0-9]##\)/}
    # 2. Strip (#a1) after leading tilde (e.g. ~(#a1)/foo -> ~/foo)
    PREFIX=${PREFIX/#\~\(\#a[0-9]##\)/~}

    # If the prefix changed, we know this was a fuzzy match for which we stripped the glob.
    if [[ $PREFIX_ORIG != $PREFIX ]]; then
      # The sanitized prefix (e.g. "docn") won't strictly match the result (e.g. "docker").
      # We must force -U (Unmatched) into fzf-tab's capture options so that *later*,
      # when fzf-tab tries to insert the result, it uses -U to bypass checks.
      # This aligns with standard Zsh behavior for complex completers (and how _approximate
      # itself handles the 'original' group) to bypass strict prefix validation.
      if [[ ${_opts[(I)-U]} -eq 0 ]]; then
        _opts+=(-U)
      fi
    fi
  fi

  for key in $_ttb_compcap_keys; do
    # (P)key fetches the value of the variable named by $key.
    # Since we declared 'local PREFIX' above, this fetches the sanitized version of PREFIX.
    expanded=${(P)key}
    if [[ -n $expanded ]]; then
      __tmp_value+=$'\0'$key$'\0'$expanded
    fi
  done

  # Restore original fuzzy prefix so the `builtin compadd` below succeeds.
  # (Standard compadd needs the fuzzy glob to validate the candidates).
  PREFIX="$PREFIX_ORIG"

  if [[ -n $expl ]]; then
    # store group index (ie returns count+1 if not found; only store valid index)
    local -i _grp_idx=$_ttb_groups[(ie)$expl]
    (( _grp_idx <= $#_ttb_groups )) && __tmp_value+=$'\0group\0'$_grp_idx
  fi
  if [[ -n $isfile ]]; then
    local REPLY
    -ttb-safe-realdir "$IPREFIX$hpre"
    __tmp_value+=$'\0realdir\0'$REPLY
  fi
  _opts+=("${(@kv)apre}" "${(@kv)hpre}" $isfile)
  __tmp_value+=$'\0args\0'${(pj:\1:)_opts}

  if (( $+builtins[tv-tab-compcap-generate] )); then
    tv-tab-compcap-generate __hits __dscr __tmp_value
  else
    # dscr - the string to show to users
    # word - the string to be inserted
    local dscr word i sep=$'\2' nul=$'\0' joined
    local -a dscrs
    # Vectorized fast paths (no per-match zsh loop) when every match has a
    # description, or none has one (display = unquoted word).
    if (( ! ${#${(@)__dscr:#}} )); then
      dscrs=("${(@Q)__hits}")
    elif (( $#__dscr == $#__hits && ! ${#${(@M)__dscr:#}} )); then
      dscrs=("${(@)__dscr//$'\n'}")
    fi
    if (( $#dscrs == $#__hits )) && (( ! ${#${(M)__hits:#*$'\4'*}} )); then
      # entry = dscr SEP meta NUL word NUL word; printf zips the arrays
      local -a _pre=("${(@)^dscrs}${sep}${__tmp_value}${nul}word${nul}")
      printf -v joined '%s%s\4' "${(@)_pre:^__hits}"
      _ttb_compcap+=("${(@ps:\4:)${joined%$'\4'}}")
    else
      for i in {1..$#__hits}; do
        word=$__hits[i] dscr=$__dscr[i]
        if [[ -n $dscr ]]; then
          dscr=${dscr//$'\n'}
        elif [[ -n $word ]]; then
          dscr=${(Q)word}
        fi
        _ttb_compcap+=("${dscr}${sep}${__tmp_value}${nul}word${nul}${word}")
      done
    fi
  fi

  # tell zsh that the match is successful
  builtin compadd "$@"
}

-ttb-zstyle() {
  zstyle "$1" ":fzf-tab:$_ttb_curcontext" "${@:2}"
}

-ttb-generate-complist() {
  emulate -L zsh -o extended_glob -o typeset_silent +o err_return

  local dsuf dpre k _v entry filepath first_word show_group default_color prefix bs=$'\b' soh=$'\2'
  local -a list_colors group_colors tcandidates reply match mbegin mend
  local -i  same_word=1 colorful=0 has_idx=0
  local -Ua duplicate_groups=()
  local -A word_map=()

  if (( $#_ttb_compcap == 0 )); then
    typeset -gUa _ttb_complist=()
    typeset -ga _ttb_complist_idx=()
  else

  -ttb-zstyle -s show-group show_group || show_group=full
  -ttb-zstyle -s default-color default_color || default_color=''
  -ttb-zstyle -s prefix prefix || {
    zstyle -m ':completion:*:descriptions' format '*' && prefix='·'
  }
  -ttb-zstyle -a group-colors group_colors || group_colors=($_ttb_group_colors)
  zstyle -a ":completion:$_ttb_curcontext" list-colors list_colors

  # init colorize
  if (( $+builtins[tv-tab-candidates-generate] )); then
    tv-tab-candidates-generate -i list_colors
    # Use external sort for module candidates to keep ordering stable.
    colorful=1
  elif (( $#list_colors )); then
    local -A namecolors=(${(@s:=:)${(@s.:.)list_colors}:#[[:alpha:]][[:alpha:]]=*})
    local -A modecolors=(${(@Ms:=:)${(@s.:.)list_colors}:#[[:alpha:]][[:alpha:]]=*})
    (( $#namecolors == 0 && $#modecolors == 0 )) && list_colors=()
  fi

  if (( $#_ttb_groups == 1 )); then
    -ttb-zstyle -m single-group prefix || prefix=''
    -ttb-zstyle -m single-group color || group_colors=("$default_color")
  fi

  if (( $+builtins[tv-tab-candidates-generate] )); then
    tv-tab-candidates-generate
  else
    # Per-completion caches for the pure-zsh colorizer:
    #  mode_cache: st_mode -> SGR from the file-type colors (deterministic).
    #  ext_colors: LS_COLORS '*.ext' entries keyed by 'ext', looked up by the
    #              file name suffixes instead of pattern-matching every key.
    #  other_colors: the remaining name patterns, matched with (k).
    local -A mode_cache=() ext_colors=() other_colors=() v=()
    local -a fstat
    local REPLY ncolor fname suf color word
    local -i fmode ftype has_lc=$#list_colors list_types=1
    [[ $options[list_types] == off ]] && list_types=0
    if (( has_lc )); then
      local pk globchars='*[][*?#~^()|<>/\\]*'
      for pk in ${(k)namecolors}; do
        if [[ $pk == '*.'?* && ${pk#'*.'} != ${~globchars} ]]; then
          ext_colors[${pk#'*.'}]=$namecolors[$pk]
        else
          other_colors[$pk]=$namecolors[$pk]
        fi
      done
    fi
    # Every candidate carries its _ttb_compcap index after \3 so the picker
    # input can be built without mapping display lines back (see -ttb-fzf).
    has_idx=1
    local -i ci=0
    for entry in "${_ttb_compcap[@]}"; do
      (( ci++ ))
      k=${entry%%$soh*}
      _v=${entry#*$soh}
      v=("${(@0)_v}")
      word=$v[word]
      [[ $word == ${first_word:=$word} ]] || same_word=0

      # add character and color to describe the type of the files
      dsuf='' dpre=''
      if (( $+v[realdir] )); then
        filepath=$v[realdir]${(Q)word}
        if (( ! has_lc )); then
          if [[ -d $filepath ]]; then
            dsuf=/
          elif [[ -L $filepath ]]; then
            dsuf=@
          fi
        # one lstat per file; symlinks take the full (rare) path
        # detail: http://zsh.sourceforge.io/Doc/Release/Zsh-Modules.html#The-zsh_002fcomplist-Module
        elif zstat -L -A fstat +mode -- "$filepath"; then
          colorful=1
          fmode=$fstat[1]
          ftype=$(( fmode & 0xF000 ))
          if (( ftype == 0xA000 )); then
            [[ -d $filepath ]] && dsuf=/
            -ttb-colorize "$filepath"
          else
            (( ftype == 0x4000 )) && dsuf=/
            if (( $+mode_cache[$fmode] )); then
              REPLY=$mode_cache[$fmode]
            else
              fzf-tab-lscolors::from-mode "$filepath" "$fmode"
              mode_cache[$fmode]=$REPLY
            fi
            if [[ -z $REPLY ]]; then
              # name colors: '*.ext' via suffix lookup (longest first)
              fname=${filepath:t} ncolor=''
              suf=$fname
              while [[ -z $ncolor && $suf == *.* ]]; do
                suf=${suf#*.}
                ncolor=${ext_colors[$suf]-}
              done
              [[ -z $ncolor && $#other_colors -gt 0 ]] && ncolor=${other_colors[(k)$filepath]-}
              REPLY=$ncolor
            fi
            dpre=$'\033[0m\033['$REPLY'm'
            dsuf=$'\033[0m'$dsuf
          fi
        fi
        (( list_types )) || dsuf=''
      fi

      # add color to description if they have group index
      if (( $+v[group] )); then
        color="$group_colors[$v[group]]"
        # add a hidden group index at start of string to keep group order when sorting
        # first group index is for builtin sort, sencond is for GNU sort
        tcandidates+=$v[group]$'\b'$color$prefix$dpre$'\0'$v[group]$'\b'$k$'\0'$dsuf$'\3'$ci
      else
        tcandidates+=$default_color$dpre$'\0'$k$'\0'$dsuf$'\3'$ci
      fi

      # check group with duplicate member
      if [[ $show_group == brief ]]; then
        if (( $+word_map[$word] && $+v[group] )); then
          duplicate_groups+=$v[group]          # add this group
          duplicate_groups+=$word_map[$word]   # add previous group
        fi
        word_map[$word]=$v[group]
      fi
    done 2>/dev/null  # zstat errors for missing files; one redirect, not one per file
  fi

  (( same_word )) && tcandidates[2,-1]=()

  # sort and remove sort group or other index
  zstyle -T ":completion:$_ttb_curcontext" sort
  if (( $? != 1 )); then
    if (( colorful )); then
      # if enable list_colors, we should skip the first field
      # probe `sort -k` support once, on first use (not at shell start)
      if (( ! $+_ttb_sort_has_k )); then
        typeset -gi _ttb_sort_has_k=0
        command sort -t ' ' -k 1,1 <<< $'b\na' &>/dev/null && _ttb_sort_has_k=1
      fi
      if (( _ttb_sort_has_k )); then
        # this is faster but doesn't work if `find` is from busybox
        tcandidates=(${(f)"$(command sort -u -t '\0' -k 2 <<< ${(pj:\n:)tcandidates})"})
      else
        # slower but portable
        tcandidates=(${(@o)${(@)tcandidates:/(#b)([^$'\0']#)$'\0'(*)/$match[2]$'\0'$match[1]}})
        tcandidates=(${(@)tcandidates/(#b)(*)$'\0'([^$'\0']#)/$match[2]$'\0'$match[1]})
      fi
    else
      tcandidates=("${(@o)tcandidates}")
    fi
  fi
  if (( has_idx )); then
    # strip the hidden group-order markers only when there are any
    (( ${#${(M)tcandidates:#*$bs*}} )) && tcandidates=("${(@)tcandidates//[0-9]#$bs}")
    local -a _disp=("${(@)tcandidates%$'\3'*}")
    local -a _ix=("${(@)tcandidates##*$'\3'}")
    local -aU _uq=("${_disp[@]}")  # (typeset -U is far faster than ${(u)...})
    if (( $#_uq != $#_disp )); then
      # duplicate display lines: keep the first, as the unique array did
      local -A _seen=()
      local -a _d2=() _i2=()
      local -i _j
      for (( _j = 1; _j <= $#_disp; _j++ )); do
        (( $+_seen[${_disp[_j]}] )) && continue
        _seen[${_disp[_j]}]=1
        _d2+=("${_disp[_j]}") _i2+=("${_ix[_j]}")
      done
      _disp=("${_d2[@]}") _ix=("${_i2[@]}")
    fi
    typeset -ga _ttb_complist=("${_disp[@]}") _ttb_complist_idx=("${_ix[@]}")
  else
    typeset -gUa _ttb_complist=("${(@)tcandidates//[0-9]#$bs}")
    typeset -ga _ttb_complist_idx=()
  fi

  # hide needless group
  if (( $#_ttb_groups )); then
    local i to_hide indexs=({1..$#_ttb_groups})
    case $show_group in
      brief) to_hide=(${indexs:|duplicate_groups}) ;;
      none) to_hide=($indexs) ;;
    esac
    for i in "${to_hide[@]}"; do
      [[ -n $i ]] || continue
      # NOTE: _ttb_groups is unique array
      _ttb_groups[i]="__hide__$i"
    done
  fi

  fi
}

-ttb-generate-query() {
  emulate -L zsh -o extended_glob -o typeset_silent +o err_return

  if (( ! ${+_ttb_has_pcre} )); then
    typeset -gi _ttb_has_pcre=0
    zmodload -s zsh/pcre && _ttb_has_pcre=1
  fi
  if (( _ttb_has_pcre )); then
    setopt localoptions rematch_pcre
  fi

  local key qtype tmp query_string
  typeset -g _ttb_query=
  -ttb-zstyle -a query-string query_string || query_string=(prefix input first)
  for qtype in $query_string; do
    if [[ $qtype == prefix ]]; then
      # find the longest common prefix among descriptions
      local -a keys=(${_ttb_compcap%%$'\2'*})
      tmp=$keys[1]
      local MATCH match mbegin mend prefix=(${(s::)tmp})
      # all descriptions share the first one as prefix: no per-key loop
      (( ${#${(@)keys:#${(b)tmp}*}} )) || keys=()
      for key in ${keys:1}; do
        (( $#tmp )) || break
        [[ $key == $tmp* ]] && continue
        # interpose characters from the current common prefix and $key and see how
        # many pairs of equal characters we get at the start of the resulting string
        [[ ${(j::)${${(s::)key[1,$#tmp]}:^prefix}} =~ '^(((.)\3)*)' ]]
        # truncate common prefix and maintain loop invariant: ${(s::)tmp} == $prefix
        tmp[$#MATCH/2+1,-1]=""
        prefix[$#MATCH/2+1,-1]=()
      done
    elif [[ $qtype == input ]]; then
      local fv=${_ttb_compcap[1]#*$'\2'}
      local -A v=("${(@0)fv}")
      tmp=$v[PREFIX]
      if [[ -n $v[SUFFIX] ]] && (( $RBUFFER[(i)${(b)v[SUFFIX]}] != 1 )); then
        tmp=${tmp/%$v[SUFFIX]}
      fi
      tmp=${${tmp#$v[hpre]}#$v[apre]}
    fi
    if (( $query_string[(I)longest] )); then
      (( $#tmp > $#_ttb_query )) && _ttb_query=$tmp
    elif [[ -n $tmp ]]; then
      _ttb_query=$tmp && break
    fi
  done
}

-ttb-generate-header() {
  emulate -L zsh -o extended_glob -o typeset_silent +o err_return

  typeset -ga _ttb_headers=()
  local i tmp
  local -a group_colors
  local -i mlen=0 len=0

  # Keep ${group} value for preview, binds, etc without displaying group headers
  if { -ttb-zstyle -m show-group "quiet" }; then
    :
  elif (( $#_ttb_groups == 1 )) && { ! -ttb-zstyle -m single-group "header" }; then
    :
  else
    # Clean up group names first (strip 'Completing' and punctuation)
    for (( i=1; i<=$#_ttb_groups; i++ )); do
      local g=$_ttb_groups[i]
      # 1. Strip any existing ANSI codes
      g=${g//$'\033'\[[0-9;]*[mK]/}
      # 2. Strip "Completing " (case-insensitive)
      g=${g#(#i)completing[[:space:]]##}
      # 3. Strip any leading/trailing non-alphanumeric characters (like the dot)
      g=${g##[^[:alnum:]]##}
      g=${g%%[^[:alnum:]]##}

      # 4. If the group is empty or just a single character that isn't a letter/digit, skip it
      if [[ -n $g && $g == [[:alnum:]]* ]]; then
        _ttb_groups[i]=$g
        (( $#g > mlen )) && mlen=$#g
      else
        _ttb_groups[i]="__hide__$i"
      fi
    done

    (( $#_ttb_groups == 0 )) && return 0

    mlen+=1

    for (( i=1; i<=$#_ttb_groups; i++ )); do
      [[ $_ttb_groups[i] == "__hide__"* ]] && continue

      if (( len + $#_ttb_groups[i] > COLUMNS - 5 )); then
        _ttb_headers+=$tmp
        tmp='' && len=0
      fi
      if (( len + mlen > COLUMNS - 5 )); then
        _ttb_headers+=$tmp$_ttb_groups[i]
        tmp='' && len=0
      else
        tmp+=${(r:$mlen:)_ttb_groups[i]}
        len+=$mlen
      fi
    done
    (( $#tmp )) && _ttb_headers+=$tmp
  fi
  # Remove empty header entries to avoid empty header lines
  _ttb_headers=("${(@)_ttb_headers:#}")
}


-ttb-complete() {
  local -Ua _ttb_groups
  local choice choices _ttb_curcontext continuous_trigger print_query accept_line bs=$'\2' nul=$'\0'
  local ret=0

  # must run with user options; don't move `emulate -L zsh` above this line
  (( $+builtins[tv-tab-compcap-generate] )) && tv-tab-compcap-generate -i
  # zle keeps LINES/COLUMNS in sync with the terminal; save them before
  # COLUMNS is overridden for _main_complete (no `stty size` fork).
  local _ttb_orig_lines=$LINES
  local _ttb_orig_columns=$COLUMNS
  COLUMNS=500 _ttb__main_complete "$@" || ret=$?
  (( $+builtins[tv-tab-compcap-generate] )) && tv-tab-compcap-generate -o

  emulate -L zsh -o extended_glob +o err_return
  setopt no_err_return

  local _ttb_query _ttb_complist=() _ttb_complist_idx=() _ttb_headers=()
  -ttb-generate-complist # sets `_ttb_complist`
  bs=$'\2' nul=$'\0'

  -ttb-zstyle -s continuous-trigger continuous_trigger || {
    [[ $OSTYPE == cygwin ]] && continuous_trigger=// || continuous_trigger=/
  }

  local -A _ttb_first_cap=()
  local -i _ttb_first_is_option=0
  if (( $#_ttb_compcap )); then
    _ttb_first_cap=("${(@0)${_ttb_compcap[1]#*$bs}}")
    if [[ ${_ttb_first_cap[word]-} == -* ]] \
      || [[ ${_ttb_first_cap[PREFIX]-} == -* ]] \
      || [[ ${_ttb_first_cap[IPREFIX]-} == -* ]]; then
      _ttb_first_is_option=1
    fi
  fi

  local -i _ttb_candidate_count=$#_ttb_compcap
  (( _ttb_candidate_count == 0 )) && _ttb_candidate_count=$#_ttb_complist

  case $_ttb_candidate_count in
    0)
      # Some completion stacks fully resolve an exact command token on the first
      # pass and return no candidates. Hop to the argument position immediately
      # so one TAB still opens completion UI for command arguments.
      local command_hop
      -ttb-zstyle -b command-hop command_hop || command_hop=yes
      if [[ $command_hop == yes ]] && (( ! _ttb_command_hop_done )) \
        && [[ $_ttb_curcontext == *:-command-:* ]] \
        && [[ $RBUFFER != ' '* ]]; then
        local -a _ttb_cmd_words=(${(z)LBUFFER})
        local _ttb_cmd_word=${_ttb_cmd_words[-1]-}
        if [[ -n $_ttb_cmd_word ]] && {
          (( $+commands[$_ttb_cmd_word] )) \
            || (( $+aliases[$_ttb_cmd_word] )) \
            || (( $+functions[$_ttb_cmd_word] ))
        }; then
          builtin compadd -Q -- "$_ttb_cmd_word"
          compstate[list]=
          compstate[insert]='1 '
          typeset -gi _ttb_command_hop_done=1
          typeset -gi _ttb_continue=1
          typeset -gi _ttb_continue_last=0
          _ttb_finish=1
          return 0
        fi
      fi
      return 1
      ;;
    1)
      # Convenience hop: when there is a single option candidate and user
      # hasn't typed a trailing space yet (e.g. `ps -U<Tab>`), advance to
      # the option argument completion in the same keypress.
      local option_hop
      -ttb-zstyle -b option-hop option_hop || option_hop=yes
      if [[ $option_hop == yes ]] && (( ! _ttb_option_hop_done )) \
        && [[ $RBUFFER != ' '* ]] && (( _ttb_first_is_option )); then
        # Let zsh finish the unambiguous value insertion first, then immediately
        # run one more completion pass in the same keypress for the value argument.
        typeset -gi _ttb_option_hop_done=1
        typeset -gi _ttb_continue=1
        typeset -gi _ttb_continue_last=0
        _ttb_finish=1
        return 0
      fi

      choices=("EXPECT_KEY" "${_ttb_compcap[1]}")
      if (( _ttb_continue_last )); then
        choices[1]=$continuous_trigger
      fi
      ;;
    *)
      # Check for 'force' in compstate[list]:
      # _approximate sets compstate[list] to "force" when showing corrections.
      # If we don't check for this, fzf-tab sees an "unambiguous" prefix and exits early,
      # which falls back to the standard Zsh menu.
      if (( ! _ttb_continue_last )) \
        && [[ $compstate[insert] == *"unambiguous" ]] \
        && [[ -n $compstate[unambiguous] ]] \
        && [[ "$compstate[unambiguous]" != "$compstate[quote]$IPREFIX$PREFIX$compstate[quote]" ]] \
        && [[ $compstate[list] != *"force"* ]]; then
        compstate[list]=
        compstate[insert]=unambiguous
        _ttb_finish=1
        return 0
      fi

      -ttb-generate-query      # sets `_ttb_query`
      local -a _ttb_orig_groups=("${_ttb_groups[@]}")
      -ttb-generate-header     # sets `_ttb_headers` (modifies `_ttb_groups`)
      -ttb-zstyle -s print-query print_query || print_query=alt-enter
      -ttb-zstyle -s accept-line accept_line

      # Convenience hop: when current word is an exact command name (e.g. `ps`)
      # and user pressed TAB without a trailing space, jump directly to argument
      # completion in the same keypress.
      local command_hop
      -ttb-zstyle -b command-hop command_hop || command_hop=yes
      if [[ $command_hop == yes ]] \
        && [[ $_ttb_curcontext == *:-command-:* ]] \
        && [[ -n $_ttb_query && $_ttb_query == [[:alpha:]_][[:alnum:]_.-]# ]] \
        && (( $+commands[$_ttb_query] )) \
        && [[ $RBUFFER != ' '* ]]; then
        builtin compadd -Q -- "$_ttb_query"
        compstate[list]=
        compstate[insert]='1 '
        typeset -gi _ttb_command_hop_done=1
        typeset -gi _ttb_continue=1
        typeset -gi _ttb_continue_last=0
        _ttb_finish=1
        return 0
      fi

      # -ttb-fzf fills reply=(<query> <key> <selections...>); selections are
      # indices into _ttb_compcap (fzf --accept-nth=1) or, via debug-command,
      # raw display text. _fzf-tab-index-map translates either form.
      # Called directly (no command substitution): no fork per Tab.
      local -a reply=()
      -ttb-fzf
      ret=$?
      # same shape as the old $(-ttb-fzf) output: trailing empty lines dropped
      while (( $#reply )) && [[ -z $reply[-1] ]]; do reply[-1]=(); done
      choices=("${reply[@]:-}")
      # choices=(query_string expect_key returned_index_or_word...)

      # Handle the "print-query" action (e.g., Alt-Enter)
      # or what the user manually typed in the fzf search bar, for which there is no match
      # among the available options
      #
      # The next block allows the user to insert the raw text typed into the fzf prompt
      # instead of selecting a generated match from the list.
      #
      # Logic:
      # 1. Restore the original completion context (PREFIX, IPREFIX, etc.) from _ttb_compcap
      #    so Zsh knows exactly which part of the command line to replace.
      # 2. Use `builtin compadd` to insert the raw query string ($choices[1]) as the match.
      if [[ $choices[2] == $print_query ]] || [[ -n $choices[1] && $#choices == 1 ]] ; then
        local -A v=("${(@0)${_ttb_compcap[1]#*$bs}}")
        local -a args=("${(@ps:\1:)v[args]}")
        [[ -z $args[1] ]] && args=()  # don't pass an empty string
        IPREFIX=$v[IPREFIX] PREFIX=$v[PREFIX] SUFFIX=$v[SUFFIX] ISUFFIX=$v[ISUFFIX]
        # NOTE: should I use `-U` here?, ../f\tabcd -> ../abcd
        builtin compadd "${args[@]:--Q}" -Q -- "$choices[1]"

        compstate[list]=
        compstate[insert]=
        if (( $#choices[1] > 0 )); then
            compstate[insert]='1'
            [[ $RBUFFER == ' '* ]] || compstate[insert]+=' '
        fi
        _ttb_finish=1
        return $ret
      fi
      choices[1]=()

      # Map returned indices (multi-select) back to _ttb_compcap entries.
      # Debug-command selections are display text; _fzf-tab-index-map
      # handles both (see its definition).
      local _picked_key=${choices[1]}
      reply=()
      _fzf-tab-index-map "${choices[@]:1}"
      choices=("$_picked_key" "${reply[@]:-}")

      unset CTXT
      ;;
  esac

  if [[ -n $choices[1] && $choices[1] == $continuous_trigger ]]; then
    typeset -gi _ttb_continue=1
    typeset -gi _ttb_continue_last=1
  fi

  if [[ -n $choices[1] && $choices[1] == $accept_line ]]; then
    typeset -gi _ttb_accept=1
  fi
  choices[1]=()

  _ttb_choices=("${(@)choices}")

  compstate[list]=
  compstate[insert]=

  return $ret
}

# Translate fzf selections to _ttb_compcap entries (appended to $reply).
# Real fzf returns indices (--accept-nth=1) that index _ttb_compcap directly;
# the debug-command fake picker returns complist display lines
# (color prefix + desc + NUL + suffix), matched against the compcap
# descriptions after stripping ANSI/color markers (quotes never stripped).
_fzf-tab-index-map() {
  emulate -L zsh -o extended_glob
  local bs=$'\2' nul=$'\0' sel match clean d qsel _field _entry _edesc
  local -a __fields __clean_fields
  local -i idx
  for sel in "$@"; do
    [[ -n $sel ]] || continue
    if [[ $sel == <-> ]]; then
      idx=$sel
      (( idx >= 1 && idx <= $#_ttb_compcap )) && reply+=("$_ttb_compcap[idx]")
      continue
    fi
    # Strip ANSI escape sequences and <LC>...<RC> test markers. The
    # complist line is "colorPrefix" NUL "desc" NUL "suffix" (grouped
    # lines have an empty first field once color is stripped); split on
    # NUL and match any field against the compcap descriptions.
    clean=${sel//$'\033'\[[0-9;]*m}
    clean=${clean//$'<LC>'*<RC>}
    __fields=("${(@ps:$nul:)clean}")
    for _field in "${__fields[@]}"; do
      [[ -n $_field ]] || continue
      d=$_field
      match=${_ttb_compcap[(r)${(b)d}$bs*]}
      if [[ -z $match ]]; then
        qsel=${(q)d}
        match=${_ttb_compcap[(r)${(b)qsel}$bs*]}
      fi
      [[ -n $match ]] && break
    done
    if [[ -z $match ]]; then
      __clean_fields=("${(@ps:$nul:)clean}")
      for _entry in "${_ttb_compcap[@]}"; do
        _edesc=${_entry%%$bs*}
        for _field in "${__clean_fields[@]}"; do
          [[ $_field == "$_edesc"* || $_field == "$_edesc" ]] && { match=$_entry; break; }
        done
        [[ -n $match ]] && break
      done
    fi
    [[ -n $match ]] && reply+=("$match")
  done
}

_fzf-tab-apply() {
  local entry bs=$'\2'
  for entry in "${_ttb_choices[@]}"; do
    local match=$entry
    [[ -z $match ]] && continue
    local -A v=("${(@0)${match#*$bs}}")
    local -a args=("${(@ps:\1:)v[args]}")
    [[ -z $args[1] ]] && args=()  # don't pass an empty string
    IPREFIX=${v[IPREFIX]-} PREFIX=${v[PREFIX]-} SUFFIX=${v[SUFFIX]-} ISUFFIX=${v[ISUFFIX]-}
    builtin compadd "${args[@]:--Q}" -Q -- "$v[word]"
  done

  compstate[list]=
  if (( $#_ttb_choices == 1 )); then
    compstate[insert]='1'
    [[ $RBUFFER == ' '* ]] || compstate[insert]+=' '
  elif (( $#_ttb_choices > 1 )); then
    compstate[insert]='all'
  fi
}

fzf-tab-debug() {
  local tmp
  tmp=$(command mktemp "${TMPDIR:-/tmp}/fzf-tab-debug.XXXXXXXXXX.log") || {
    zle -M "fzf-tab-debug: failed to create trace file"
    return 1
  }
  local -i debug_fd=-1 IN_FZF_TAB=1
  {
    exec {debug_fd}>&2 2>| "$tmp"
    local -a debug_indent; debug_indent=( '%'{3..20}'(e. .)' )
    local PROMPT4 PS4="${(j::)debug_indent}+%N:%i> "
    functions -t -- -ttb-complete  _fzf-tab-apply fzf-tab-complete
    {
      print -r -- "$ZSH_NAME" "$ZSH_VERSION"
      print -r -- "fzf-tab: $(-ttb-version)"
      local picker_cmd picker_bin picker_ver
      -ttb-zstyle -s fzf-command picker_cmd || picker_cmd=fzf
      picker_bin=${${(z)picker_cmd}[1]}
      if [[ -n $picker_bin && -n $commands[$picker_bin] ]]; then
        picker_ver=$($picker_bin --version 2>/dev/null)
        echo picker: $commands[$picker_bin] $picker_ver
      else
        echo picker: "$picker_bin (not found)"
      fi
    } >&2
    zle fzf-tab-complete
    if (( debug_fd != -1 )); then
      zle -M "fzf-tab-debug: Trace output left in $tmp"
    fi
  } always {
    functions +t -- -ttb-complete _fzf-tab-apply fzf-tab-complete
    (( debug_fd != -1 )) && exec 2>&$debug_fd {debug_fd}>&-
  }
}

fzf-tab-complete() {
  # this name must be ugly to avoid clashes
  local -i _ttb_continue=1 _ttb_continue_last=0 _ttb_accept=0 _ttb_option_hop_done=0 _ttb_command_hop_done=0 ret=0
  # hide the cursor until finishing completion, so that users won't see cursor up and down
  # NOTE: MacOS Terminal doesn't support civis & cnorm
  echoti civis >/dev/tty 2>/dev/null
  while (( _ttb_continue )); do
    local _ttb_choices=() _ttb_compcap=() _ttb_finish=0
    # Ask the terminal for the cursor row (DSR, ESC[6n) so the picker can fill
    # the space below the prompt. Done here, in the main shell: reading the tty
    # from the picker's command substitution stalled later child processes.
    local -i _ttb_cursor_row=0
    local _ttb_dsr=''
    if ! zstyle -m ':fzf-tab:*' debug-command '*' \
      && { print -n -- $'\e[6n' > /dev/tty } 2>/dev/null \
      && { IFS= read -rs -t 0.2 -d R _ttb_dsr < /dev/tty } 2>/dev/null \
      && [[ $_ttb_dsr == *\[<->\;<-> ]]; then
      _ttb_cursor_row=${${_ttb_dsr##*\[}%%\;*}
    fi
    _ttb_continue=0
    local IN_FZF_TAB=1
    {
      zle .fzf-tab-orig-$_ttb_orig_widget || ret=$?
      # The original completion widget (expand-or-complete or its wrappers)
      # can return non-zero for ambiguous/list-only completions; apply choices
      # when present. Also run apply on successful no-choice runs to clear list state
      # inside the completion context (avoids duplicate warnings).
      if (( ! _ttb_finish )) && { (( $#_ttb_choices )) || (( ! ret )); }; then
        zle _fzf-tab-apply || ret=$?
      fi
    } always {
      IN_FZF_TAB=0
    }
    if (( _ttb_continue )); then
      zle .split-undo
      zle .reset-prompt
      zle -R
      zle fzf-tab-dummy
    fi
  done
  echoti cnorm >/dev/tty 2>/dev/null
  zle .redisplay
  (( _ttb_accept )) && zle .accept-line
  return $ret
}

# this function does nothing, it is used to be wrapped by other plugins like f-sy-h.
# this make it possible to call the wrapper function without causing any other side effects.
fzf-tab-dummy() { }

zle -N fzf-tab-debug
zle -N fzf-tab-complete
zle -N fzf-tab-dummy
# this is registered as a completion widget
# so that we can have a clean completion list to only insert the results user selected
zle -C _fzf-tab-apply complete-word _fzf-tab-apply

disable-fzf-tab() {
  emulate -L zsh -o extended_glob
  (( $+_ttb_orig_widget )) || return 0

  bindkey -M emacs '^I' "${_ttb_orig_emacs_widget:-$_ttb_orig_widget}"
  bindkey -M viins '^I' "${_ttb_orig_viins_widget:-$_ttb_orig_widget}"
  case $_ttb_orig_list_grouped in
    0) zstyle ':completion:*' list-grouped false ;;
    1) zstyle ':completion:*' list-grouped true ;;
    2) zstyle -d ':completion:*' list-grouped ;;
  esac
  unset _ttb_orig_widget _ttb_orig_emacs_widget _ttb_orig_viins_widget _ttb_orig_list_grouped

  # unhook compadd so that _approximate can work properly
  unfunction compadd 2>/dev/null

  functions[_main_complete]=$functions[_ttb__main_complete]
  (( $+functions[_ttb_approximate_orig] )) && functions[_approximate]=$functions[_ttb_approximate_orig]

  # Don't remove .fzf-tab-orig-$_ttb_orig_widget as we won't be able to reliably
  # create it if enable-fzf-tab is called again.
}

enable-fzf-tab() {
  emulate -L zsh -o extended_glob
  (( ! $+_ttb_orig_widget )) || disable-fzf-tab

  # make sure we can copy them
  autoload +X -Uz _main_complete
  autoload +X -Uz _approximate 2>/dev/null
  if (( ! $+functions[_main_complete] )); then
    print -P -u2 "%F{yellow}[fzf-tab] Warning: _main_complete not found. Is compinit loaded?%f"
    return 1
  fi

  # one subshell for the three lookups (was three)
  local -a _ttb_tab_binds=("${(@f)$(
    builtin bindkey -M emacs '^I' 2>/dev/null || print
    builtin bindkey -M viins '^I' 2>/dev/null || print
    builtin bindkey '^I' 2>/dev/null || print
  )}")
  typeset -g _ttb_orig_emacs_widget="${${_ttb_tab_binds[1]-}##* }"
  : ${_ttb_orig_emacs_widget:=expand-or-complete}
  typeset -g _ttb_orig_viins_widget="${${_ttb_tab_binds[2]-}##* }"
  : ${_ttb_orig_viins_widget:=expand-or-complete}
  typeset -g _ttb_orig_widget="${${_ttb_tab_binds[3]-}##* }"
  : ${_ttb_orig_widget:=$_ttb_orig_emacs_widget}
  local _ttb_orig_widget_type=${widgets[$_ttb_orig_widget]-}
  # Some plugin stacks bind TAB to non-completion wrapper widgets.
  # fzf-tab must chain to a completion widget or it will appear "dead".
  if [[ $_ttb_orig_widget_type != completion:* ]]; then
    _ttb_orig_widget=expand-or-complete
  fi

  zstyle -t ':completion:*' list-grouped false
  typeset -g _ttb_orig_list_grouped=$?

  # hook compadd
  functions[compadd]=$functions[-ttb-compadd]

  # hook _main_complete to trigger fzf-tab
  functions[_ttb__main_complete]=$functions[_main_complete]
  function _main_complete() { -ttb-complete "$@" }

  # Widgets that get replaced by compinit.
  local compinit_widgets=(
    complete-word
    delete-char-or-list
    expand-or-complete
    expand-or-complete-prefix
    list-choices
    menu-complete
    menu-expand-or-complete
    reverse-menu-complete
  )
  # Note: We prefix the name of the widget with '.' so that it doesn't get wrapped.
  if (( $compinit_widgets[(Ie)$_ttb_orig_widget] != 0 )); then
    # Create a fresh completion widget so it uses fzf-tab's _main_complete wrapper.
    # zle -A can preserve the pre-wrap completion function in some shells.
    zle -C .fzf-tab-orig-$_ttb_orig_widget .$_ttb_orig_widget _main_complete
  else
    # Copy the widget after _main_complete is wrapped, but before later plugins
    # such as autosuggestions and syntax highlighting can wrap fzf-tab itself.
    zle -A $_ttb_orig_widget .fzf-tab-orig-$_ttb_orig_widget
  fi

  zstyle ':completion:*' list-grouped false
  bindkey -M emacs '^I'  fzf-tab-complete
  bindkey -M viins '^I'  fzf-tab-complete
  bindkey -M emacs '^X.' fzf-tab-debug
  bindkey -M viins '^X.' fzf-tab-debug

  # -----------------------------------------------------------------------
  # DYNAMIC PATCH FOR _approximate
  # -----------------------------------------------------------------------

  if (( $+functions[_approximate] )); then

  # 1. Save original for disable-fzf-tab
  functions[_ttb_approximate_orig]=$functions[_approximate]

  # 2. Force load _approximate so we can see its source
  autoload +X -Uz _approximate

  # 3. Create the patched function
  #    We read the source code of _approximate and replace 'builtin compadd'
  #    with '-ttb-compadd'. The [[:space:]]## handles potential tabs/spaces.
  #    This string substitution is O(n) where n ≈ 2KB; executed once at plugin load.
  functions[_ttb_approximate_patched]="${functions[_approximate]//builtin[[:space:]]##compadd/-ttb-compadd}"

  # 4. Define the wrapper
  function _approximate() {
    # Temporarily remove fzf-tab's global compadd hook so that _approximate
    # can function correctly. Here is why this is needed:
    #
    # _approximate contains a safeguard: `if (( ! $+functions[compadd] ))`.
    # In normal zsh usage, compadd is a builtin with no user-defined function
    # shadowing it, so this check is always true and _approximate proceeds to
    # define its own local compadd wrapper — one that injects the fuzzy glob
    # flag (#a1) into PREFIX before calling builtin compadd. This is the core
    # mechanism that makes approximate matching work.
    #
    # The safeguard is meant to skip this step if the user has already defined
    # a compadd function. fzf-tab is precisely such a case: it redefines compadd
    # globally as -ttb-compadd. This causes the check to be false, preventing
    # _approximate from defining its local wrapper and breaking approximate
    # matching entirely.
    #
    # The cleanest solution is to temporarily unfunction compadd before calling
    # _approximate, making the safeguard evaluate to true again. The hook is
    # then restored in the always block below. Note that _approximate itself
    # uses the same mechanics internally: it tracks whether it defined the local
    # compadd wrapper and removes it in its own always block when done.
    unfunction compadd

    {
      if (( IN_FZF_TAB )); then
        # fzf-tab is active: call the patched version where
        # builtin compadd → -ttb-compadd, so fzf-tab can capture corrections.
        _ttb_approximate_patched "$@"
      else
        # Normal completion (fzf-tab not triggered): use the original
        # _approximate so that curcontext and zstyle rules are fully preserved.
        _ttb_approximate_orig "$@"
      fi
    } always {
      # Restore fzf-tab's global hook.
      functions[compadd]=$functions[-ttb-compadd]
    }
  }

  fi # end _approximate guard
}

toggle-fzf-tab() {
  emulate -L zsh -o extended_glob
  if (( $+_ttb_orig_widget )); then
    disable-fzf-tab
  else
    enable-fzf-tab
  fi
}

build-fzf-tab-module() {
  {
    pushd -q -- "$FZF_TAB_HOME/modules"
    if -ttb-build-module "$@"; then
      print -P "%F{green}%BThe module has been built successfully. Please restart zsh to apply it.%f%b"
    else
      print -P -u2 "%F{red}%BThe module building has failed. See the output above for details.%f%b"
      return 1
    fi
  } always {
    popd -q
  }
}

zmodload zsh/zutil
zmodload -F zsh/stat b:zstat

# Use %x which always gives the file being sourced, even inside functions
FZF_TAB_HOME=${${(%):-%x}:A:h}

typeset -ga _ttb_group_colors=(
  $'\x1b[94m' $'\x1b[32m' $'\x1b[33m' $'\x1b[35m' $'\x1b[31m' $'\x1b[38;5;27m' $'\x1b[36m'
  $'\x1b[38;5;100m' $'\x1b[38;5;98m' $'\x1b[91m' $'\x1b[38;5;80m' $'\x1b[92m'
  $'\x1b[38;5;214m' $'\x1b[38;5;165m' $'\x1b[38;5;124m' $'\x1b[38;5;120m'
)

local _ttb_fzf_available=1
typeset -gi FZF_TAB_HAS_PREVIEW2=0

# init
() {
  emulate -L zsh -o extended_glob

  # Ensure we don't keep a stale value around.
  # If the module is loaded, the variable is valid; unsetting would lose it
  # since zmodload won't reload an already-loaded module.
  if ! zmodload -e fadyio/tvtab; then
    unset FZF_TAB_MODULE_VERSION 2>/dev/null
  fi

  local ttb_lib="$FZF_TAB_HOME/lib"
  fpath=("$ttb_lib" "${(@)fpath:#$ttb_lib}")

  # Force-refresh helper functions on every source so local edits in lib/*
  # are picked up without requiring a new shell.
  if (( $+FZF_TAB_DEV )); then
    local _ttb_helper
    for _ttb_helper in "$ttb_lib"/-#ttb*(:t); do
      unfunction "$_ttb_helper" 2>/dev/null
    done
  fi

  autoload -Uz is-at-least -- "$ttb_lib"/-#ttb*(:t)

  if (( $+FZF_TAB_COMMAND || $+FZF_TAB_OPTS || $+FZF_TAB_QUERY || $+FZF_TAB_SINGLE_GROUP || $+ttb_preview_init )) \
       || zstyle -m ":fzf-tab:*" command '*' \
       || zstyle -m ":fzf-tab:*" extra-opts '*'; then
    print -P "%F{red}%B[fzf-tab] Sorry, your configuration is not supported anymore\n" \
          "See https://github.com/fadyio/fzf-tab/pull/132 for more information%f%b"
  fi

  local ttb_module_dir="$FZF_TAB_HOME/modules/Src"
  if [[ -n $ttb_module_dir/fadyio/tvtab.(so|bundle)(#qN) ]]; then
    module_path=("$ttb_module_dir" "${(@)module_path:#$ttb_module_dir}")
    zmodload fadyio/tvtab 2>/dev/null # if this fails, we fall back to ls-colors.zsh below

    if [[ -n ${FZF_TAB_MODULE_VERSION-} && $FZF_TAB_MODULE_VERSION != "0.3.0" ]]; then
      zmodload -u fadyio/tvtab 2>/dev/null
      unset FZF_TAB_MODULE_VERSION 2>/dev/null
      [[ ! -o interactive ]] || print -P -u2 "%F{yellow}[fzf-tab] Optional native module version mismatch. Run %Bbuild-fzf-tab-module%b and restart zsh to rebuild it.%f"
    fi
  fi


  # Only needed when the module is not available (or failed to load).
  [[ $FZF_TAB_MODULE_VERSION = "0.3.0" ]] || source "$FZF_TAB_HOME"/lib/zsh-ls-colors/ls-colors.zsh fzf-tab-lscolors

  # Default minimum height so the window doesn't shrink too small for few items
  zstyle ':fzf-tab:*' fzf-min-height 12

  # Load cable preview sources
  source "$FZF_TAB_HOME/lib/-ttb-load-cables"

  # Warn if the fzf binary is not available and skip enabling.
  # Detect the fzf version once: --preview2 needs fzf >= 0.77.
  if [[ -o interactive ]]; then
    local _ttb_fzf_cmd
    zstyle -s ':fzf-tab:*' fzf-command _ttb_fzf_cmd || _ttb_fzf_cmd=fzf
    local _ttb_fzf_bin=${_ttb_fzf_cmd%% *}
    if (( ! $+commands[$_ttb_fzf_bin] )); then
      print -P -u2 "%F{yellow}[fzf-tab] Warning: '$_ttb_fzf_bin' not found in \$PATH. Tab completion will fall back to default. Install fzf: https://github.com/junegunn/fzf%f"
      _ttb_fzf_available=0
      return 0
    fi
    # `fzf --version` costs a process spawn on every shell start; cache it
    # keyed by the binary's path, mtime and size.
    local _ttb_fzf_path=$commands[$_ttb_fzf_bin] _ttb_fzf_version='' _ttb_fzf_key=''
    local _ttb_fzf_cache=${XDG_CACHE_HOME:-$HOME/.cache}/fzf-tab/fzf-version
    local -A _ttb_fzf_st
    if zstat -H _ttb_fzf_st -- "$_ttb_fzf_path" 2>/dev/null; then
      _ttb_fzf_key="$_ttb_fzf_path $_ttb_fzf_st[mtime] $_ttb_fzf_st[size]"
      if [[ -r $_ttb_fzf_cache ]]; then
        local _ttb_fzf_cached=$(<$_ttb_fzf_cache)
        [[ ${_ttb_fzf_cached%$'\n'*} == "$_ttb_fzf_key" ]] && _ttb_fzf_version=${_ttb_fzf_cached##*$'\n'}
      fi
    fi
    if [[ -z $_ttb_fzf_version ]]; then
      _ttb_fzf_version=${${(z)"$($_ttb_fzf_path --version 2>/dev/null)"}[1]}
      if [[ -n $_ttb_fzf_key && $_ttb_fzf_version == <->.* ]]; then
        { [[ -d ${_ttb_fzf_cache:h} ]] || command mkdir -p -- "${_ttb_fzf_cache:h}" } 2>/dev/null \
          && print -r -- "$_ttb_fzf_key"$'\n'"$_ttb_fzf_version" >| "$_ttb_fzf_cache" 2>/dev/null
      fi
    fi
    if [[ $_ttb_fzf_version == <->.* ]]; then
      local -a _ttb_fzf_parts=(${(s:.:)_ttb_fzf_version})
      if (( _ttb_fzf_parts[1] > 0 || _ttb_fzf_parts[2] >= 77 )); then
        typeset -g FZF_TAB_HAS_PREVIEW2=1
      else
        print -P -u2 "%F{yellow}[fzf-tab] Warning: fzf 0.77+ is required for preview2; disabling it (found $_ttb_fzf_version)%f"
        typeset -g FZF_TAB_HAS_PREVIEW2=0
      fi
    fi
  fi
}

if (( _ttb_fzf_available )); then
  enable-fzf-tab
  zle -N toggle-fzf-tab
fi

# restore options
(( ${#_ttb_opts} )) && setopt "${_ttb_opts[@]}"
'builtin' 'unset' '_ttb_opts'
