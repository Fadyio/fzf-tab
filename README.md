<div align="center">
  <img alt="Logo" src="https://raw.githubusercontent.com/Fadyio/Fadyio.com/main/public/static/logo.svg" height="200"/>
</div>

<p align="center">
  <a href="https://github.com/Fadyio/fzf-tab/stargazers">
    <img
      alt="Stargazers"
      src="https://img.shields.io/github/stars/Fadyio/fzf-tab?style=for-the-badge&logo=starship&color=c678dd&logoColor=d9e0ee&labelColor=282a36"
    />
  </a>
  <a href="https://github.com/Fadyio/fzf-tab/issues">
    <img
      alt="Issues"
      src="https://img.shields.io/github/issues/Fadyio/fzf-tab?style=for-the-badge&logo=gitbook&color=f0c062&logoColor=d9e0ee&labelColor=282a36"
    />
  </a>
  <a href="https://github.com/Fadyio/fzf-tab/contributors">
    <img
      alt="Contributors"
      src="https://img.shields.io/github/contributors/Fadyio/fzf-tab?style=for-the-badge&logo=opensourceinitiative&color=abcf84&logoColor=d9e0ee&labelColor=282a36"
    />
  </a>
    <a href="https://github.com/Fadyio/fzf-tab">
    <img src="https://img.shields.io/github/repo-size/Fadyio/fzf-tab?color=%23DDB6F2&label=SIZE&logo=codesandbox&style=for-the-badge&logoColor=D9E0EE&labelColor=302D41" alt="Repo Size">
  </a>

  <img src="https://img.shields.io/github/last-commit/Fadyio/fzf-tab?&style=for-the-badge&color=C9CBFF&logoColor=D9E0EE&labelColor=302D41" alt="Last Commit">
</p>

# What is fzf-tab?

Supercharge your Zsh completions with [fzf](https://github.com/junegunn/fzf)!

`fzf-tab` replaces Zsh's default completion menu with fzf's fuzzy finder. Search
files, command options and Git branches with live, context-aware previews.

This project is based on [Aloxaf/fzf-tab](https://github.com/Aloxaf/fzf-tab). It uses
the same zstyle namespace (`:fzf-tab:*`) and widget names, so **install only one of
the two**.

**Table of Contents**

- [Install](#install)
  - [Manual](#manual)
  - [Antigen](#antigen)
  - [Zinit](#zinit)
  - [Oh-My-Zsh](#oh-my-zsh)
  - [Prezto](#prezto)
- [Usage](#usage)
  - [Configure](#configure)
  - [Tmux](#tmux)
  - [Binary module](#binary-module)
- [Cables (Tab previews)](#cables-tab-previews)
- [Difference from other plugins](#difference-from-other-plugins)
- [Compatibility with other plugins](#compatibility-with-other-plugins)
- [Related projects](#related-projects)

# Install

> [!IMPORTANT]
>
> 1. Install [fzf](https://github.com/junegunn/fzf) 0.77 or newer (`fzf` in `$PATH`). Older
>    versions work but the secondary preview pane (preview2) is disabled.
> 2. fzf-tab needs to be loaded after `compinit`, but before plugins which wrap widgets, such as [zsh-autosuggestions](https://github.com/zsh-users/zsh-autosuggestions) or [fast-syntax-highlighting](https://github.com/zdharma-continuum/fast-syntax-highlighting). If you use a plugin manager like Zinit or Antigen, make sure `compinit` runs before `fzf-tab` is loaded.
> 3. Completions should be configured before `compinit`, as stated in the [zsh-completions manual installation guide](https://github.com/zsh-users/zsh-completions#manual-installation).

Optional tools used by previews when present: [bat](https://github.com/sharkdp/bat),
[eza](https://github.com/eza-community/eza), [fd](https://github.com/sharkdp/fd).

### Manual

Clone this repository:

```zsh
git clone https://github.com/Fadyio/fzf-tab ~/somewhere
```

Then add the following lines to your `~/.zshrc`:

```zsh
autoload -U compinit; compinit
source ~/somewhere/fzf-tab.plugin.zsh
```

### Antigen

```zsh
antigen bundle Fadyio/fzf-tab
```

### Zinit

```zsh
zinit light Fadyio/fzf-tab
```

### Oh-My-Zsh

Clone this repository to your custom directory and then add `fzf-tab` to your plugin list.

```zsh
git clone https://github.com/Fadyio/fzf-tab ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/fzf-tab
```

### Prezto

Clone this repository to your contrib directory and then add `fzf-tab` to your module list in `.zpreztorc`.

```zsh
git clone https://github.com/Fadyio/fzf-tab $ZPREZTODIR/contrib/fzf-tab
```

# Usage

Press <kbd>Tab</kbd> as usual.

Keybindings inside the picker:

- <kbd>Tab</kbd>/<kbd>Shift</kbd>+<kbd>Tab</kbd>: move selection down/up
- <kbd>Ctrl</kbd>+<kbd>Space</kbd>: toggle multi-select for the current item
- <kbd>Ctrl</kbd>+<kbd>/</kbd>: toggle the preview pane
- <kbd>Alt</kbd>+<kbd>p</kbd>: toggle the secondary preview pane (preview2)
- <kbd>F1</kbd>/<kbd>F2</kbd>: switch completion group
- <kbd>Alt</kbd>+<kbd>Enter</kbd>: insert the typed query instead of a match

Shell keybindings:

- <kbd>Ctrl</kbd>+<kbd>X</kbd> <kbd>.</kbd>: run one completion with tracing (`fzf-tab-debug`) and print the trace file path

Commands:

- `disable-fzf-tab`: disable fzf-tab and fall back to compsys
- `enable-fzf-tab`: enable fzf-tab
- `toggle-fzf-tab`: toggle the state of fzf-tab. This is also a zle widget.
- `build-fzf-tab-module`: build the optional [binary module](#binary-module)

## Configure

A common configuration is:

```zsh
# disable sort when completing `git checkout`
zstyle ':completion:*:git-checkout:*' sort false
# set descriptions format to enable group support
# NOTE: don't use escape sequences (like '%F{red}%d%f') here, fzf-tab will ignore them
zstyle ':completion:*:descriptions' format '[%d]'
# set list-colors to enable filename colorizing
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}
# force zsh not to show completion menu, which allows fzf-tab to capture the unambiguous prefix
zstyle ':completion:*' menu no
# preview directory's content with eza when completing cd
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza -1 --color=always $realpath'
# override picker command (defaults to `fzf`)
zstyle ':fzf-tab:*' fzf-command fzf
# custom fzf flags
zstyle ':fzf-tab:*' fzf-flags --tiebreak=index
# make single-Tab jumps smoother for command/options (e.g. `ps<Tab>`, `ps -U<Tab>`)
zstyle ':fzf-tab:*' command-hop yes
zstyle ':fzf-tab:*' option-hop yes
# use a tmux/Zellij popup instead of the inline picker
zstyle ':fzf-tab:*' popup yes
# minimum inline height
zstyle ':fzf-tab:*' fzf-min-height 12
# extra key bindings appended to the defaults
zstyle ':fzf-tab:*' fzf-bindings 'ctrl-r:toggle-sort'
```

Preview commands see these variables: `$word` (the completion), `$desc` (the
displayed text), `$group`, `$realpath` (for files), `$words` (the command line)
and `$TTB_PANE` (1 or 2).

## Tmux

`fzf` already renders correctly in tmux. For a floating popup pane instead of the inline picker, enable `--popup`:

```zsh
zstyle ':fzf-tab:*' popup yes
```

## Binary module

By default, fzf-tab uses [zsh-ls-colors](https://github.com/xPMo/zsh-ls-colors) to parse and apply ZLS_COLORS if you have set the `list-colors` tag.

fzf-tab also ships an optional binary module that does this in C, which helps in
directories with thousands of files. Build it with `build-fzf-tab-module` (needs
`git`, `autoconf` and a C compiler); it is enabled automatically afterwards.

# Cables (Tab previews)

Cables are context-aware previews for specific commands. They fill the fzf preview
pane during <kbd>Tab</kbd> completion, for example `brew info` output when completing
`brew install`, or the log of a branch when completing `git checkout`.

Bundled cables work out of the box: `aws`, `brew`, `docker`, `export`, `file`, `find`,
`gh`, `git`, `go`, `kubectl`, `make`, `man`, `npm`, `pnpm`, `rg`, `ssh`, `stat`, `sudo`,
`sysctl`, `terraform`, `uv` and `which`.

### Custom cables

Point fzf-tab at a directory containing your own `.zsh` cable files:

```zsh
zstyle ':fzf-tab:cables' config-directory ~/.config/fzf-tab/cables
```

User cables are loaded after bundled cables, so they take precedence for overlapping contexts.

### Disabling cables

```zsh
zstyle ':fzf-tab:cables' enabled no
```

### Writing cables

Cable files use `# @cable` directives at the top to declare which completion
contexts they handle (`# @cable2` for the secondary pane). See the
[cable guide](docs/cables.md) for the file format, available variables and best
practices.

# Difference from other plugins

fzf-tab intercepts the output of Zsh's own completion system rather than
performing completions itself. So it works everywhere (variables, function names,
directory stack, in-word completion, etc.), and most of your configuration for the
default completion system still applies.

# Compatibility with other plugins

Some plugins also bind "^I" to their own widget, like [fzf/shell/completion.zsh](https://github.com/junegunn/fzf/blob/master/shell/completion.zsh) or [ohmyzsh/lib/completion.zsh](https://github.com/ohmyzsh/ohmyzsh/blob/master/lib/completion.zsh#L61-L73).

By default, fzf-tab calls the widget previously bound to "^I" to get the completion list. So there is no problem in most cases, unless fzf-tab is initialized before a plugin which doesn't handle the previous binding properly.

If fzf-tab doesn't work properly, **make sure it is the last plugin to bind "^I"** (put it at the end of your plugin list).

# Related projects

- [Aloxaf/fzf-tab](https://github.com/Aloxaf/fzf-tab), the original plugin this one is based on
- [lincheney/fzf-tab-completion](https://github.com/lincheney/fzf-tab-completion) (fzf tab completion for zsh, bash and GNU readline apps)

## License

<p align="center"><a href="https://github.com/Fadyio/fzf-tab/blob/main/LICENSE"><img src="https://img.shields.io/static/v1.svg?style=for-the-badge&label=License&message=MIT&logoColor=d9e0ee&colorA=363a4f&colorB=b7bdf8"/></a></p>

## Acknowledgements

Thanks to [Aloxaf](https://github.com/Aloxaf/fzf-tab) for the original zsh plugin this
project is based on.
