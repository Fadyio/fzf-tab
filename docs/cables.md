# Writing Cables for fzf-tab

Cables are context-aware preview scripts that show rich information in the fzf preview pane during Tab completion. For example, the bundled `brew` cable displays `brew info` output when you Tab-complete `brew install`.

This guide covers everything you need to write your own cable and contribute it to fzf-tab.

## How Cables Fit Into fzf-tab

When you press Tab in Zsh, fzf-tab intercepts the completion system and launches fzf as a fuzzy finder. fzf has a preview pane on the side — cables control what appears there for specific commands.

At shell startup, the cable loader scans the `cables/` directory, reads each cable's `# @cable` directives, and registers them as `zstyle` preview commands. When you later Tab-complete a matching command, the cable script runs and its output fills the preview pane.

```
Shell startup → Cable loader parses directives → Registers zstyle previews
     ...later...
User presses Tab → fzf launches → Cable script runs → Preview pane shows output
```

No caching, no compilation — just a `.zsh` file that produces output.

## File Format

A cable file is a `.zsh` script with two parts:

1. **Header** — `# @cable` directives (and optional comments) at the top
2. **Body** — Executable Zsh code that produces preview output

```zsh
# @cable :fzf-tab:complete:brew-install:*
# @cable :fzf-tab:complete:brew-uninstall:*
#
# Optional comments describing what this cable does.

# Body: your preview logic
brew info "$word" 2>/dev/null
```

**Rules:**
- One file per command (e.g., `brew.zsh` handles all brew subcommands)
- Place cable files in the `cables/` directory
- Use the `.zsh` extension — the loader only discovers `*.zsh` files

## Directive Syntax

The `# @cable` directive tells the loader which completion contexts your cable handles.

```
# @cable <context_pattern>
```

**Format rules:**

- Directives must appear in the **header** — the consecutive block of comment and blank lines at the top of the file
- The loader stops parsing at the first non-comment, non-blank line
- Each directive goes on its own line
- The context pattern **must** start with `:fzf-tab:` (directives without this prefix are silently skipped)
- You can have multiple `# @cable` directives in one file

**Example:**

```zsh
# @cable :fzf-tab:complete:brew-install:*
# @cable :fzf-tab:complete:brew-uninstall:*
#
# This comment is still in the header (it's a comment line).

# This line is ALSO still in the header.

brew info "$word" 2>/dev/null   # ← First non-comment line; header ends above
```

### Context Pattern Format

Context patterns follow the zstyle pattern format used by Zsh's completion system. The general structure is:

```
:fzf-tab:complete:<command>-<subcommand>:<argument-type>
```

For example:
- `:fzf-tab:complete:brew-install:*` — matches `brew install` completions
- `:fzf-tab:complete:brew-uninstall:*` — matches `brew uninstall` completions
- `:fzf-tab:complete:git-checkout:*` — matches `git checkout` completions
- `:fzf-tab:complete:ssh:*` — matches `ssh` completions (no subcommand)

The trailing `*` is a wildcard that matches any argument type (files, options, etc.).

### Secondary preview (`@cable2`)

fzf 0.77+ supports a second preview pane (`--preview2`). Register one with a
`# @cable2` directive using the same pattern format. The loader registers it as
the `fzf-preview2` zstyle, running the same cable file with `TTB_PANE=2`. Branch
on `$TTB_PANE` in the cable body to show different content in the second pane:

```zsh
# @cable :fzf-tab:complete:git-checkout:*
# @cable2 :fzf-tab:complete:git-checkout:*

if [[ ${TTB_PANE:-1} == 2 ]]; then
  git diff --stat --color=always HEAD..."$word" 2>/dev/null
  return 0
fi
# ...primary preview logic...
```

Press `Alt-p` to toggle the secondary pane in the picker.

## Available Variables

When your cable script runs, these variables are already set by the preview template (`lib/-ttb-preview.tpl`):

| Variable | Description |
|----------|-------------|
| `$word` | The currently highlighted completion candidate (e.g., the package name, filename, or branch name) |
| `$group` | The completion group name (e.g., "formula", "cask", "local branch") — useful for routing logic |
| `$realpath` | The resolved filesystem path, if the candidate is a file. Empty otherwise. |
| `$desc` | The display description of the candidate (the text shown next to it in the completion list) |
| `$TTB_PANE` | `1` for the primary preview pane, `2` for the secondary (preview2) pane |

**`$word`** is the most commonly used variable — it's the thing the user is hovering over.

**`$group`** is useful when your cable handles multiple contexts and needs to behave differently based on what type of completion is happening.

**`$realpath`** is only populated when the completion candidate is a file path. Use it when you need to preview file contents.

**`$desc`** contains the description annotation that the completion system provides (if any).

## Available Helper Functions

Cable scripts automatically have access to graceful-fallback utility functions. These wrappers check if a tool is installed and fall back to a simpler alternative if not.

| Function | What it does | Fallback |
|----------|-------------|----------|
| `bat` | Syntax-highlighted file viewing | `batcat` → `cat` |
| `mdcat` | Render Markdown in the terminal | `paper` → `mdless` → `glow` → `bat -lmarkdown` |
| `finger` | User info lookup | `pinky` → `whoami` |
| `pandoc` | Document conversion | `cat` (just prints the last argument) |
| `grc` | Generic colorizer for command output | Runs the command without colorizing |
| `less` | File preview via lessfilter | `ls -l` |
| `_ttb_ls` | Portable `ls` with color (macOS/Linux) | Uses `-G` on macOS, `--color=always` on Linux |

These helpers also set `CLICOLOR_FORCE=1` and `SYSTEMD_COLORS=1` so that commands produce colored output even though they're not writing to a real terminal.

### Pre-defined Color Variables

The helpers export common ANSI color variables so you don't need to declare them in every cable:

| Variable | Color |
|----------|-------|
| `$_ttb_c_reset` | Reset |
| `$_ttb_c_bold` | Bold |
| `$_ttb_c_cyan` | Cyan |
| `$_ttb_c_green` | Green |
| `$_ttb_c_yellow` | Yellow |
| `$_ttb_c_magenta` | Magenta |
| `$_ttb_c_white` | White |
| `$_ttb_c_dim` | Dim |

You can still declare local color variables if you prefer shorter names, but these are available for convenience.

**You don't need to source anything** — the helpers are loaded automatically before your cable runs.

## Best Practices

1. **Handle errors silently.** Redirect stderr to `/dev/null` and let failures produce empty output rather than error messages. The preview pane should never show a stack trace.

   ```zsh
   brew info "$word" 2>/dev/null
   ```

2. **Keep output concise.** The preview pane has limited space. Show the most useful information first — users can always run the full command themselves.

3. **Don't cache.** Each preview invocation should fetch fresh data. Caching adds complexity and stale-data bugs. The preview runs fast enough without it.

4. **Test with real commands.** Try your cable with `brew info`-style commands that produce quick, informative output. Avoid commands that take seconds to run — they'll make the preview feel sluggish.

5. **Use `$word` for the lookup.** The highlighted candidate is in `$word`. Don't try to parse `$desc` or reconstruct the command line.

6. **Route with `$group` when needed.** If your cable handles multiple contexts that need different behavior, use `$group` or a `case` statement to branch.

7. **Keep it simple.** A cable is just a script that prints to stdout. No frameworks, no special APIs — just Zsh.

## Complete Example

### The Brew Cable (Simplified Example)

Here's a minimal version of the bundled brew cable (`cables/brew.zsh`). The actual implementation is more comprehensive — it parses `brew info` output into a formatted display with sections for dependencies, install status, and more. This shows the basic pattern:

```zsh
# @cable :fzf-tab:complete:brew-install:*
# @cable :fzf-tab:complete:brew-uninstall:*
#
# Brew Cable — Preview package info for Homebrew completions.
#
# Available variables (set by lib/-ttb-preview.tpl):
#   $word     — the currently highlighted completion candidate (package name)
#   $group    — the completion group name
#   $desc     — the display description of the candidate
#   $realpath — resolved filesystem path (not used here)

brew info "$word" 2>/dev/null
```

This cable is simple because `brew info` handles both formulae and casks, and both `install` and `uninstall` want the same preview. The full implementation in `cables/brew.zsh` adds colored formatting, structured sections, and routing based on `$group` for different brew subcommands.

### Hypothetical Multi-Context Example

Here's a more complex cable that routes based on `$group` — imagine a `docker` cable that shows different previews for images vs. containers:

```zsh
# @cable :fzf-tab:complete:docker-run:*
# @cable :fzf-tab:complete:docker-stop:*
# @cable :fzf-tab:complete:docker-rm:*
#
# Docker Cable — Preview container/image info for Docker completions.

case $group in
  *image*)
    docker image inspect "$word" 2>/dev/null | head -40
    ;;
  *container*)
    docker container inspect "$word" 2>/dev/null | head -40
    ;;
  *)
    # Fallback: try both
    docker inspect "$word" 2>/dev/null | head -40
    ;;
esac
```

Key points:
- Multiple `# @cable` directives cover several subcommands
- `case $group` routes to different preview logic based on what's being completed
- `head -40` keeps output concise
- `2>/dev/null` suppresses errors silently
- The `*` fallback handles unexpected group names gracefully
- Use `_ttb_ls` instead of raw `ls` for cross-platform color support

## Finding Context Patterns

The trickiest part of writing a cable is figuring out the right context pattern for your command. Here are two ways to discover it:

### Method 1: Use `fzf-tab-debug`

fzf-tab ships with a debug widget bound to `Ctrl+X .` (in both emacs and vi-insert modes). To find the context for a command:

1. Type the command you want to cable (e.g., `brew install `)
2. Press `Ctrl+X .` instead of Tab
3. Complete normally — fzf-tab will write a trace log
4. Check the log file (path shown in the status message)
5. Look for `_ttb_curcontext` in the trace — that's your context pattern

The context will look something like `complete:brew-install:argument-rest`. Prepend `:fzf-tab:` and append `:*` (or use the exact pattern) for your directive:

```
# @cable :fzf-tab:complete:brew-install:*
```

### Method 2: Check `$_ttb_curcontext` Directly

If you want a quick check, you can temporarily add this to your `.zshrc`:

```zsh
zstyle ':fzf-tab:*' fzf-preview 'echo "Context: $_ttb_curcontext\nWord: $word\nGroup: $group"'
```

Then Tab-complete your target command — the preview pane will show the current context, word, and group. Remove the line when you're done.

### Context Pattern Conventions

The context string is derived from Zsh's `$curcontext` variable (with the leading `:` stripped). Common patterns:

| Command | Context Pattern |
|---------|----------------|
| `brew install` | `:fzf-tab:complete:brew-install:*` |
| `brew uninstall` | `:fzf-tab:complete:brew-uninstall:*` |
| `git checkout` | `:fzf-tab:complete:git-checkout:*` |
| `ssh` | `:fzf-tab:complete:ssh:*` |
| `docker run` | `:fzf-tab:complete:docker-run:*` |
| `systemctl start` | `:fzf-tab:complete:systemctl-start:*` |

The format is generally `:fzf-tab:complete:<command>-<subcommand>:<rest>`. Use `*` as a wildcard for the argument type portion unless you need to match only specific argument positions.

## How to Contribute

Want to add a cable for your favorite command? Here's how:

1. **Create your cable file** in `cables/` — name it after the command (e.g., `cables/docker.zsh`)
2. **Add `# @cable` directives** at the top for each completion context you want to handle
3. **Write the preview logic** in the body — keep it simple, handle errors silently
4. **Test it** by reloading your shell and Tab-completing the target command
5. **Submit a PR** with your cable file

**PR checklist:**
- [ ] File is in `cables/` with a `.zsh` extension
- [ ] Has at least one `# @cable :fzf-tab:complete:...:*` directive
- [ ] Produces useful output for the preview pane
- [ ] Handles errors silently (no visible error messages)
- [ ] Includes a comment block explaining what the cable does
- [ ] Tested with the actual command on your machine

That's it. Cables are intentionally simple — if your preview logic works in a terminal, it'll work as a cable.
