# VT Terminal Project

```
 ██╗   ██╗████████╗   ████████╗███████╗██████╗ ███╗   ███╗
 ██║   ██║╚══██╔══╝   ╚══██╔══╝██╔════╝██╔══██╗████╗ ████║
 ██║   ██║   ██║         ██║   █████╗  ██████╔╝██╔████╔██║
 ╚██╗ ██╔╝   ██║         ██║   ██╔══╝  ██╔══██╗██║╚██╔╝██║
  ╚████╔╝    ██║         ██║   ███████╗██║  ██║██║ ╚═╝ ██║
   ╚═══╝     ╚═╝         ╚═╝   ╚══════╝╚═╝  ╚═╝╚═╝     ╚═╝
     Personal dotfiles & terminal setup · companion to VT IDE
```

Personal dotfiles and terminal setup for macOS and Linux. One script to bootstrap a new machine with a fully configured terminal environment.

![VT Terminal Project demo: the vt-term banner, a zoxide jump, eza, fzf with a bat preview and lazygit](docs/demo.gif)

<sub>A fresh install: `vt-term`, `z` (zoxide), `ls` (eza), <kbd>Ctrl+F</kbd> (fzf with a bat preview) and <kbd>Ctrl+G</kbd> (lazygit), with the Powerlevel10k prompt tracking git status. Catppuccin Mocha, JetBrainsMono Nerd Font.</sub>

The Zed setup that used to be [VT-IDE-Project](https://github.com/ValentinTorassa/VT-IDE-Project) lives in [`ide/`](./ide), with its history.

## What's included

- **Zsh** with Oh My Zsh + Powerlevel10k
- **Ghostty** terminal emulator config (catppuccin-mocha theme)
- **Modern CLI tools**: eza, bat, fzf, ripgrep, zoxide, delta, dust, thefuck, tldr
- **TUI tools**: lazygit, lazydocker
- **AI shell assistant**: command suggestions, output explanation, commit message generation
- **Fuzzy cheatsheets**: searchable keyboard shortcut reference
- **Zed editor setup** ([`ide/`](./ide)): settings + keymap, MCP servers, and the Claude-backed `vt-diff`, `vt-review`, `vt-conflict` scripts

## Quick start

One line, pinned to the latest release (read [`bootstrap.sh`](./bootstrap.sh) first: it is short):

```bash
curl -fsSL https://raw.githubusercontent.com/ValentinTorassa/VT-Terminal-Project/v1.1.0/bootstrap.sh | bash
```

It clones the repository into `~/.dotfiles` (or updates the clone that's already there) and runs
`install.sh`. `VT_TERMINAL_DIR` changes the folder, `VT_TERMINAL_REF` the version, and
`VT_TERMINAL_NO_INSTALL=1` stops after the clone. By hand:

```bash
git clone https://github.com/ValentinTorassa/vt-terminal-project.git ~/.dotfiles
cd ~/.dotfiles
./install.sh
```

What changed in each version: [CHANGELOG.md](./CHANGELOG.md) and
[Releases](https://github.com/ValentinTorassa/VT-Terminal-Project/releases).

`install.sh` also runs `ide/install.sh`, which links `~/.config/zed/settings.json` and `keymap.json` to `ide/zed/` and the `vt-*` IDE scripts into `~/.local/bin`. Run `ide/install.sh` alone to redo just the Zed part. Details: [`ide/README.md`](./ide/README.md).

### Files you already have

`install.sh` deletes nothing of yours. It links `~/.zshrc`, `~/.p10k.zsh`, the Ghostty and Zed configs and
its commands in `~/.local/bin`; what you have there, a file or a link, is first renamed to
`<name>.backup.<timestamp>`. What you want to keep from your old `~/.zshrc` goes in `~/.zshrc.local`,
which the new one loads.

Your git settings win over the project's, which are included at the top of `~/.config/git/config`: git
reads that file before `~/.gitconfig` and keeps the last value.

`bash scripts/uninstall.sh` takes out the links and the include, and puts the newest backup of each file
back. Packages, fonts and Oh My Zsh stay. Tests: `bash tests/install-test.sh` (throwaway homes in a temp
dir, nothing is installed).

## Keybindings

| Shortcut | Action |
|----------|--------|
| `Ctrl+F` | Fuzzy find file and open in editor |
| `Ctrl+G` | Launch lazygit |
| `Alt+D` | Launch lazydocker |
| `Alt+A` | AI auto-complete current command |
| `Ctrl+R` | Fuzzy search command history |
| `Ctrl+T` | Fuzzy find file |
| `Ctrl+Shift+O` | Ghostty: split horizontal |
| `Ctrl+Shift+E` | Ghostty: split vertical |

## Useful commands

| Command | Action |
|---------|--------|
| `lg` | lazygit |
| `dkl` | lazydocker |
| `dkcu` / `dkcd` | docker compose up / down |
| `dksh` | shell into container (fuzzy select) |
| `fkill` | fuzzy kill process |
| `mkcd` | create directory and cd into it |
| `serve` | quick HTTP server |
| `cheat` | browse shortcut cheatsheets |
| `z <dir>` | smart cd (zoxide) |
| `ll` | list files with icons and git status |
| `git diff` | see changes (side-by-side with delta) |
| `vt-term` | print the VT Terminal banner |
| `vt-diff` / `vt-review` | AI explanation / code review of the current diff (`--staged`, `--branch main`) |
| `vt-conflict` | AI merge-conflict resolver |
| `cr` | choose and resume any personal/team Claude conversation |
| `cl` | resume the newest Claude conversation across both accounts |
| `vt check` / `vt which` | run or explain a repo's check/test/build (see [vt](#vt-one-command-vocabulary)) |

## AI features

Set `VT_ANTHROPIC_KEY` to enable:

| Command | Action |
|---------|--------|
| `ai "question"` | Get a terminal command suggestion |
| `aiexplain [question]` | Explain piped output (`cmd \| aiexplain "why"`), or the last command's output with `VT_CAPTURE_OUTPUT=1` (capturing turns off colours and pagers) |
| `aicommit` | Generate commit message from staged changes |
| `Alt+A` | AI auto-complete current command |
| `cr` | Search Claude history by account, date, and project directory |
| `cl` | Resume the most recently active Claude conversation |

## vt: one command vocabulary

`vt` runs the same five commands in any repo, without adding files to the
repos. It reads what the repo already declares and never invents a command.

```bash
vt check            # lint + typecheck + tests, as the repo declares them
vt test             # the test suite
vt build            # the build
vt setup            # install declared dependencies (lockfile installs only)
vt doctor           # read-only: toolchain on PATH, deps installed, what resolves
vt which [cmd]      # what would run, and which file it came from
vt test --dry-run   # print instead of run (works on every command)
vt -C ~/code/repo check
```

Resolution, first match per command:

| Source | check | test | build | setup |
|--------|-------|------|-------|-------|
| `.vt` override (`name=command` lines) | `check=` | `test=` | `build=` | `setup=` |
| `package.json` scripts | `verify`, else the `lint`/`typecheck`/`test` scripts that exist | `test` | `build` | `npm ci` (or the pnpm/yarn/bun frozen install), only with a lockfile |
| `pyproject.toml` + `uv.lock` | declared ruff/mypy + tests | `uv run --locked python -m pytest` (or `unittest`) | `uv build` | `uv sync --locked` |
| `pyproject.toml` / `requirements*.txt` | declared ruff/mypy + tests | `python -m pytest` if pytest is used, else `unittest` | only if `build` is declared | `pip install` into `.venv` |
| `Cargo.toml` | `cargo test --locked` | `cargo test --locked` | `cargo build --release --locked` | `cargo fetch --locked` |
| `go.mod` | `go vet ./... && go test ./...` | `go test ./...` | `go build ./...` | `go mod download` |
| `Makefile` | `make check` | `make test` | `make build` | not used |
| no project file, nested projects | lists the subprojects, runs nothing | | | |
| no project file | `shellcheck -S warning` on tracked shell scripts + `tests/test_*.py` | `tests/test_*.py` | | |

Details that keep it honest:

- A `verify` script only counts as a check when it calls other scripts or a
  test/lint/typecheck tool; `node src/cli.js verify` (an app subcommand) does not.
- mypy runs only when its config sets `files`; `--extra dev` is added when
  `pyproject.toml` declares a `dev` extra; `--locked` only when the lockfile exists.
- `vt setup` never runs `npm install` without a lockfile, never uses a
  Makefile or package `setup` target, and never installs into the system Python.
- There is no `clean`. A denylist refuses recursive `rm`, `rimraf`,
  `find -delete`, `prune`, `down -v`, `docker rm`, `reset --hard`, `clean`,
  `push`, `deploy`, `publish`, `destroy`, dropping databases, `sudo` and
  piping into a shell. It checks the command, every npm script it calls
  (with pre/post hooks and install lifecycle scripts) and the make recipes it
  runs, and it applies to `.vt` too.

A `.vt` file is optional, for the repos whose files do not say what you mean
(`name=` with nothing after it disables a command):

```
# .vt
test=bash tests/vt-test.sh
check=
```

Across every repo of a workspace (the git repos directly under `-C`,
`$VT_WORKSPACE` or the current directory):

```bash
vt -C ~/Documents/Github/Personal each which        # table: what each repo resolves to
vt -C ~/Documents/Github/Personal each check        # pass/fail/skip table, logs in $TMPDIR
vt each setup                                       # dry run; add --run to install
```

Exit codes: 0 ok, 1 failed, 2 usage, 3 nothing to run, 4 refused.
Tests: `bash tests/vt-test.sh` (fixture repos in a temp dir; also runs on
macOS `/bin/bash` 3.2 in CI).

## Git guard hooks

`git/hooks/` keeps Claude attribution out of every repository under a folder you choose:

- `commit-msg` removes `Co-Authored-By:` lines naming Claude or `noreply@anthropic.com`,
  `Claude-Session:` lines and the "Generated with [Claude Code]" footer from the message.
- `pre-push` refuses a push that would publish a commit still carrying them, since a commit
  can also arrive through a rebase, a cherry-pick or another machine.
  `git push --no-verify` skips it on purpose.
- Optional identity guard: set `guard.denyEmail` (an extended regex, case-insensitive; repeat
  the key for more) and `pre-commit` refuses a commit whose author or committer email matches,
  while `pre-push` refuses to publish one that slipped through. Handy when a machine's global
  identity is a work address: `git config --file ~/.gitconfig-guard guard.denyEmail '@work\.example$'`.
  Tests: `sh tests/git-guard-test.sh`.
- Every other hook name links to `passthrough`, which runs the repository's own
  `.git/hooks/<name>`. Without it, `core.hooksPath` would hide those hooks.

Install it for one folder (needs `perl`, present on macOS and Debian/Ubuntu):

```bash
mkdir -p ~/.config/git
ln -sfn "$PWD/git/hooks" ~/.config/git/hooks-guard
git config --file ~/.gitconfig-guard core.hooksPath ~/.config/git/hooks-guard
git config --global 'includeIf.gitdir/i:~/code/.path' ~/.gitconfig-guard   # your folder, with the trailing /
```

## License

GPL-3.0 - see [LICENSE](./LICENSE).

## Sesiones y foco

`cheat workflow` abre la rutina de inicio/cierre y el formato de handoff. `wt <tarea>` crea una rama y worktree aislados; `VT_WORKTREE_ROOT` permite elegir dónde guardarlos. Ctrl+T busca desde el directorio actual; `ffall` es la búsqueda explícita de toda la máquina. Eliminar un worktree terminado solo después de revisar su estado y preservar/mergear su trabajo.
