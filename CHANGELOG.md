# Changelog

Releases follow [Semantic Versioning](https://semver.org). Each release is a git tag; its notes are
the section below with the same version.

## [1.1.1] - 2026-12-25

### Install
- Your git settings win over the project's, which are now included at the top of `~/.config/git/config`:
  git reads that file before `~/.gitconfig`, which stays as it is. The installer used to set
  `include.path` in `~/.gitconfig`: that replaced an include of yours, stopped halfway if there were two,
  and won over your own `core.editor` or `pull.rebase`.
- With no git settings yet, `git config --global` no longer writes into the clone, and running the
  installer twice no longer leaves git failing with "exceeded maximum include depth".
- Whatever is in the way of a link is renamed to `<name>.backup.<timestamp>`: an earlier backup is never
  overwritten and a link stays a link. This now covers the commands in `~/.local/bin` too, and a
  `~/.zshrc` that Oh My Zsh's installer would have moved first.
- Downloads come first, and everything is checked before the first change to your files. If something
  still fails, the installer says what was done and what was not. A second run changes nothing.
- `scripts/uninstall.sh` only takes out this project's links and include, now with the commands and the
  Zed files, and puts the newest backup of each file back.
- `.zshrc` no longer exports `GIT_PAGER`, so a `core.pager` of yours works. The default is still delta,
  from `git/.gitconfig`.

### If you installed 1.1.0 or earlier
- Running the installer again moves its include out of `~/.gitconfig` and keeps a copy of that file. Values
  of yours that it was overriding apply again.
- An `[include]` of yours that the installer replaced in `~/.gitconfig` cannot be recovered.
  `git config --global --get-all include.path` lists the ones you have: if a file of yours is missing (a
  work identity, a signing key), add it with `git config --global --add include.path <your file>`.
- If you had no `~/.gitconfig` then, it is a link to `git/.gitconfig` in the clone, and
  `git config --global` saved your settings there: `git -C ~/.dotfiles diff git/.gitconfig` shows them.
  To keep them in a file of your own and leave the clone clean for the update:
  `cp ~/.gitconfig ~/.gitconfig.mine && mv -f ~/.gitconfig.mine ~/.gitconfig && git -C ~/.dotfiles checkout git/.gitconfig`
- If every git command fails with "exceeded maximum include depth", first delete the `[include]` lines at
  the end of `git/.gitconfig` in the clone.
- If the installer also installed Oh My Zsh, your own zsh settings are in `~/.zshrc.pre-oh-my-zsh`:
  `~/.zshrc.backup` is Oh My Zsh's template.

### `vt`: one command vocabulary
- `vt each` visits a checkout once when the workspace also has a symlink to it. Clones and linked
  worktrees still count on their own.

### Zed IDE (`ide/`)
- `vt-conflict` picks the file itself only when there is a single one, refuses an empty answer or one that
  still has conflict markers, and keeps the original as `<file>.vt-bak`.
- `vt-diff` takes file names with spaces.
- The installer checks for what the setup really uses (Node.js and uv, no longer gh and jq) and follows
  `XDG_CONFIG_HOME` on Linux.
- Edit predictions use Zed's current settings keys, and `~/.local/bin/vt-browser-mcp` is registered as a
  local MCP server.

## [1.1.0] - 2026-11-10

### Terminal and shell
- Ghostty keeps 10 MB of scrollback per terminal, allocated lazily: `scrollback-limit` is in bytes,
  so the old 50000 kept only a few hundred lines.
- Ghostty copies its terminfo and `TERM` to ssh hosts, and notifies (bell, desktop notification and a
  border on the split) when a command of 30 s or more finishes in a terminal that is not focused.
- On Linux, Ghostty uses the epoll backend: with io_uring every idle terminal showed up as iowait.
- Shells run by coding agents (`CLAUDECODE`, `CODEX_THREAD_ID` or `CODEX_SANDBOX` set) stay plain: no
  eza/bat replacements and no `rm`/`cp`/`mv -i` prompts, which stalled chained commands.
  `_vt_human_shell` lets `~/.zshrc.local` do the same for its own wrappers.
- Bun completions load when bun is installed.

### AI in the shell
- `aiexplain`'s output capture is opt-in (`VT_CAPTURE_OUTPUT=1`). The preexec hook piped every
  command through `tee`, so commands lost their terminal: no delta or pager in `git diff`, no colour
  in bat and eza, plain Markdown from `cheat`. When it is on, the file is mode 600 under `$TMPDIR`
  instead of world-readable under `/tmp`.

### Zed IDE (`ide/`)
- Zig and Swift enabled, with ZLS from Homebrew.

### Git guard hooks
- `guard.denyEmail`: `pre-commit` refuses a commit whose author or committer email matches it, and
  `pre-push` refuses to publish one that skipped the check (rebase, `--no-verify`, another machine).
  Off unless the key is set; tested in CI on Linux and macOS.

### Security
- Ghostty's `clipboard-read` is back to `ask`: with `allow`, any program, including a remote one over
  ssh through OSC 52, could read the clipboard silently.

### Install
- The one-line install and `vt --version` point at 1.1.0. The README shows a terminal demo GIF.

## [1.0.0] - 2026-10-19

First tagged release: six months of the setup in daily use on macOS and Linux.

### Terminal and shell
- Zsh with Oh My Zsh and Powerlevel10k, Ghostty with Catppuccin Mocha.
- Modern CLI tools wired in: eza, bat, fzf, ripgrep, zoxide, delta (git pager with styled diffs and
  git aliases), dust, thefuck, tldr, plus lazygit and lazydocker.
- Fuzzy, searchable cheatsheets (`cheat`), including the start/close session routine.
- `wt <task>` creates an isolated branch and worktree; Ctrl+T searches from the current directory and
  `ffall` across the whole machine.
- `vt-term` banner on install.

### AI in the shell
- `ai`, `aiexplain`, `aicommit` and Alt+A completion, enabled with `VT_ANTHROPIC_KEY`.
- `cr` searches Claude history by account, date and project; `cl` resumes the latest conversation.
- Interactive agents (Codex, Gemini) keep their TTY: the output-capture hook skips them.

### `vt`: one command vocabulary
- The same five commands in any repository, read from what the repository already declares; it
  never invents a command and adds no files to the repositories.

### Zed IDE (`ide/`)
- Settings and keymap (Linux-friendly), Catppuccin Frappé, language extensions and three MCP servers.
- `vt-diff`, `vt-review` and `vt-conflict`, Claude-backed review scripts that hold up on large diffs.
- VT-IDE-Project merged in with its full history.

### Git guard hooks
- `git/hooks/`, installed per folder through `core.hooksPath`: `commit-msg` strips Claude
  attribution lines, `pre-push` refuses commits that still carry them, and every other hook runs the
  repository's own.

### Install and CI
- One-line install: `bootstrap.sh` clones a fixed release and runs `install.sh`.
- Linux installer with verified downloads in a temporary directory, Ghostty from apt or snap.
- CI: ShellCheck on the installers and scripts, Zed JSONC validation, `vt` tests on Linux and on
  macOS's Bash 3.2, CodeQL, actions pinned by SHA, Ubuntu image pinned to 24.04.
- GPL-3.0 license.

[1.1.1]: https://github.com/ValentinTorassa/VT-Terminal-Project/compare/v1.1.0...v1.1.1
[1.1.0]: https://github.com/ValentinTorassa/VT-Terminal-Project/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/ValentinTorassa/VT-Terminal-Project/releases/tag/v1.0.0
