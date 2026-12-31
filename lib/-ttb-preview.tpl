emulate -L zsh -o no_aliases
zmodload zsh/mapfile
local -a _ttb_compcap=("${(@f)mapfile[__TTB_COMPCAP__]}")
local -a _ttb_groups=("${(@f)mapfile[__TTB_GROUPS__]}")
local bs=$'\2'

# fzf passes the hidden index field ({1}) as argument 1; it is a 1-based
# position in _ttb_compcap. Pane 2 (preview2) is selected with $TTB_PANE_OFFSET.
local -i _ttb_index=${1:-0}
local _match=''
(( _ttb_index >= 1 && _ttb_index <= $#_ttb_compcap )) && _match=$_ttb_compcap[_ttb_index]

local -A ctxt=("${(@0)${_match#*$bs}}")
# get description (first field of the compcap entry)
export desc=${_match%%$bs*}
# get group
if (( $+ctxt[group] )); then
  export group=$_ttb_groups[$ctxt[group]]
else
  export group=''
fi
# get original word
export word=${(Q)ctxt[word]-}
# get real path if it is file
if (( $+ctxt[realdir] )); then
  export realpath=${ctxt[realdir]}$word
else
  export realpath=''
fi
__TTB_WORDS_DUMP__
export TTB_PANE=${TTB_PANE_OFFSET:-1}
