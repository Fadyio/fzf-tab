# Changelog

All notable changes to this project will be documented in this file.

## [Unreleased]

First public release. fzf-tab replaces Zsh's completion menu with
[fzf](https://github.com/junegunn/fzf). It is based on
[Aloxaf/fzf-tab](https://github.com/Aloxaf/fzf-tab).

### Features
- fzf (0.77+) as the completion picker, inline below the prompt or in a
  tmux/Zellij popup (`popup` zstyle)
- Cables: context-aware preview commands for `aws`, `brew`, `docker`,
  `export`, `file`, `find`, `gh`, `git`, `go`, `kubectl`, `make`, `man`,
  `npm`, `pnpm`, `rg`, `ssh`, `stat`, `sudo`, `sysctl`, `terraform`, `uv`
  and `which`, plus user cables from a `config-directory`
- Secondary preview pane with fzf's `--preview2` (`@cable2` directives,
  `TTB_PANE=2`), toggled with Alt-P
- Group switching with F1/F2, multi-select with Ctrl-Space
- `command-hop` and `option-hop` for smoother single-Tab navigation
- zstyles: `fzf-command`, `fzf-flags`, `fzf-preview`, `fzf-preview2`,
  `fzf-min-height`, `fzf-bindings`, `switch-group`, `use-fzf-default-opts`
- Optional C module (`build-fzf-tab-module`) for fast file colorizing
- Warnings when `fzf` is not in `$PATH` or `compinit` has not run
- Tag-based release workflow (`v*` tags)

### Performance
- Few process spawns per Tab press (no `stty`, `git rev-parse`, `mktemp`/`rm`
  or subshells around the picker); one `zstat` per file with cached mode
  colors and `*.ext` suffix lookup; array-based candidate building. A
  3,200-file directory completes in ~220 ms, a small one in ~29 ms.
- Startup in ~16 ms: cached `fzf --version`, lazy `sort -k` probe, faster
  cable header parsing.

### Security
- Private (0700) per-shell scratch directory, removed on shell exit
- C module uses `strtol()` with bounds checks for group indexes
