#!/usr/bin/env bash
# Tests for what the installer does with the files a person already has: scripts/symlink.sh,
# scripts/uninstall.sh, ide/install.sh and install.sh itself. Each case gets a throwaway home and a
# throwaway copy of the project, both with spaces and symbols in their path, and the scripts see nothing
# of the real environment. Nothing is installed or downloaded: brew, apt, sudo, curl, `git clone` and
# the rest are stubs. Runs under bash 3.2: /bin/bash tests/install-test.sh
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SH="${BASH:-bash}"
GIT="$(command -v git)"
HOST_OS="$(uname -s)"

if [ -z "$GIT" ]; then
  echo "install-test: git is required" >&2
  exit 2
fi

# macOS ends TMPDIR in a slash; the scripts under test print their paths without a double one
TMP="${TMPDIR:-/tmp}"
TMP="$(mktemp -d "${TMP%/}/vt-install-test.XXXXXX")" || exit 2
trap 'command rm -rf "$TMP"' EXIT

PASS=0
FAIL=0
OUT=""
RC=0

ok() {
  PASS=$((PASS + 1))
  printf 'ok    %s\n' "$1"
}

not_ok() {
  FAIL=$((FAIL + 1))
  printf 'FAIL  %s\n' "$1"
  if [ -n "${2:-}" ]; then
    printf '%s\n' "$2" | sed 's/^/        /'
  fi
}

# --------------------------------------------------------------------------
# Stubs, throwaway homes and expectations
# --------------------------------------------------------------------------

STUBS="$TMP/stubs"
mkdir -p "$STUBS"

# stub <dir> <name>: a command made from stdin
stub() {
  mkdir -p "$1"
  cat >"$1/$2"
  chmod +x "$1/$2"
}

for name in sudo apt apt-cache dnf pacman snap dpkg wget unzip fc-cache chsh \
  zed claude npx uv delta glow dust lazygit lazydocker ghostty yazi; do
  printf '#!/bin/sh\nexit 0\n' | stub "$STUBS" "$name"
done
stub "$STUBS" uname <<'EOF'
#!/bin/sh
echo "$TEST_OS"
EOF
stub "$STUBS" fc-list <<'EOF'
#!/bin/sh
echo "JetBrains Mono, JetBrainsMono Nerd Font"
EOF
stub "$STUBS" brew <<EOF
#!/bin/sh
if [ "\$1" = --prefix ]; then echo "$TMP/no-brew"; fi
EOF
# A clone only makes the folder; everything else is the real git.
stub "$STUBS" git <<EOF
#!/bin/sh
if [ "\$1" = clone ]; then
  for last; do :; done
  exec mkdir -p "\$last"
fi
exec "$GIT" "\$@"
EOF
# Oh My Zsh's installer, as far as ~/.zshrc goes: it moves the old one away unless told to keep it.
stub "$STUBS" curl <<'EOF'
#!/bin/sh
case "$*" in
  *ohmyzsh*)
    cat <<'OMZ'
mkdir -p "$HOME/.oh-my-zsh"
if [ -f "$HOME/.zshrc" ] || [ -h "$HOME/.zshrc" ]; then
  case " $* " in *" --keep-zshrc "*) exit 0 ;; esac
  mv "$HOME/.zshrc" "$HOME/.zshrc.pre-oh-my-zsh"
fi
echo "# Oh My Zsh template" >"$HOME/.zshrc"
OMZ
    ;;
esac
while [ $# -gt 0 ]; do
  if [ "$1" = -o ]; then echo downloaded >"$2"; fi
  shift
done
EOF

# The project as a clone has it
PROJECT="$TMP/project"
mkdir -p "$PROJECT"
for part in install.sh install-linux.sh install-macos.sh scripts git ghostty zsh ide; do
  cp -R "$ROOT/$part" "$PROJECT/"
done
project_git() {
  env -i HOME="$TMP" PATH="/usr/bin:/bin" GIT_CONFIG_NOSYSTEM=1 "$GIT" "$@"
}
project_git -C "$PROJECT" init -q
project_git -C "$PROJECT" add -A
project_git -C "$PROJECT" -c user.name=Test -c user.email=test@example.org commit -qm project

# start <name> [Darwin|Linux]: a new home (H), a new copy of the project (DOTS), and an empty folder
# for stubs of this case only (BIN).
start() {
  OS="${2:-$HOST_OS}"
  H="$TMP/$1/home of ana & co"
  DOTS="$TMP/$1/my (dots) #1+"
  BIN="$TMP/$1/bin"
  EXTRA=()
  mkdir -p "$H" "$BIN"
  cp -R "$PROJECT" "$DOTS"
  if [ "$OS" = Darwin ]; then
    GHOSTTY="$H/Library/Application Support/com.mitchellh.ghostty/config"
  else
    GHOSTTY="$H/.config/ghostty/config"
  fi
}

# inside <command...>: runs a command in the current throwaway home
inside() {
  env -i HOME="$H" PATH="$BIN:$STUBS:/usr/bin:/bin" TMPDIR="$TMP" GIT_CONFIG_NOSYSTEM=1 \
    TEST_OS="$OS" ${EXTRA[@]+"${EXTRA[@]}"} "$@"
}

# run <script>: runs one of the project's scripts; stdout+stderr go to OUT, the exit code to RC
run() {
  OUT=$(inside "$SH" "$DOTS/$1" 2>&1 </dev/null)
  RC=$?
}

# own <path>: a file of the person's, from stdin
own() {
  mkdir -p "$(dirname "$1")"
  cat >"$1"
}

mode() { stat -c %a "$1" 2>/dev/null || stat -f %Lp "$1"; }

# snapshot: every file and link in the home, with its mode and checksum, or its target
snapshot() {
  (cd "$H" && find . \( -type f -o -type l \) | LC_ALL=C sort | while IFS= read -r p; do
    if [ -L "$p" ]; then
      printf 'link %s -> %s\n' "$p" "$(readlink "$p")"
    else
      printf 'file %s %s %s\n' "$p" "$(mode "$p")" "$(cksum <"$p")"
    fi
  done)
}

expect_rc() {
  if [ "$RC" = "$1" ]; then
    ok "$2"
  else
    not_ok "$2: expected exit $1, got $RC" "$OUT"
  fi
}

expect_failure() {
  if [ "$RC" != 0 ]; then ok "$1"; else not_ok "$1: it exited 0" "$OUT"; fi
}

expect_out() {
  case "$OUT" in
    *"$1"*) ok "$2" ;;
    *) not_ok "$2: output lacks '$1'" "$OUT" ;;
  esac
}

expect_same() {
  if [ "$1" = "$2" ]; then
    ok "$3"
  else
    not_ok "$3" "$(diff <(printf '%s\n' "$1") <(printf '%s\n' "$2"))"
  fi
}

# expect_git <key> <value> <label>: what git answers in this home, wherever the value comes from
expect_git() {
  expect_same "$2" "$(inside git -C / config "$1" 2>&1)" "$3"
}

expect_linked() {
  expect_same "$DOTS/$2" "$(readlink "$1")" "$3"
}

# backups <path>: its backups, one per line
backups() {
  local f
  for f in "$1".backup*; do
    if [ -e "$f" ] || [ -L "$f" ]; then printf '%s\n' "$f"; fi
  done
}

# expect_kept <path> <content> <label>: exactly one of the backups of <path> has that content
expect_kept() {
  local f n=0
  while IFS= read -r f; do
    if [ "$(cat "$f" 2>/dev/null)" = "$2" ]; then n=$((n + 1)); fi
  done < <(backups "$1")
  if [ "$n" = 1 ]; then ok "$3"; else not_ok "$3: $n backups have it" "$(backups "$1")"; fi
}

expect_once() {
  expect_same 1 "$(inside git -C / config --list | grep -cxF "include.path=$DOTS/git/.gitconfig")" "$1"
}

ana_gitconfig() {
  own "$H/work.inc" <<'EOF'
[user]
  email = ana@work.example
  signingkey = ABC123
EOF
  own "$H/.gitconfig" <<'EOF'
# Ana's own settings
[user]
  name = Ana
  email = ana@home.example
[core]
  editor = nano
[pull]
  rebase = false
[alias]
  undo = checkout --
[include]
  path = ~/work.inc
EOF
}

expect_ana_settings() {
  expect_git user.signingkey ABC123 "$1: the signing key from an included file applies"
  expect_git user.email ana@work.example "$1: so does the work identity"
  expect_git core.editor nano "$1: core.editor stays"
  expect_git pull.rebase false "$1: pull.rebase stays"
  expect_git alias.undo "checkout --" "$1: an alias with the same name stays"
  expect_git alias.unstage "reset HEAD --" "$1: the project's aliases are added"
  expect_once "$1: the project's file is included once"
}

# --------------------------------------------------------------------------
# Git settings
# --------------------------------------------------------------------------

start one-include
ana_gitconfig
before="$(cat "$H/.gitconfig")"
run scripts/symlink.sh
expect_rc 0 "one include: the installer finishes"
expect_ana_settings "one include"
expect_same "$before" "$(cat "$H/.gitconfig")" "one include: ~/.gitconfig is the same file as before"

start two-includes
ana_gitconfig
printf '[init]\n  defaultBranch = trunk\n' >"$H/more.inc"
printf '[include]\n  path = ~/more.inc\n' >>"$H/.gitconfig"
run scripts/symlink.sh
expect_rc 0 "two includes: the installer finishes"
expect_ana_settings "two includes"
expect_git init.defaultBranch trunk "two includes: the second one applies too"
expect_linked "$GHOSTTY" ghostty/config "two includes: Ghostty is set up"

start xdg-config
ana_gitconfig
mkdir -p "$H/.config/git"
mv "$H/.gitconfig" "$H/.config/git/config"
chmod 600 "$H/.config/git/config"
before="$(cat "$H/.config/git/config")"
run scripts/symlink.sh
expect_rc 0 "settings in ~/.config/git/config: the installer finishes"
expect_ana_settings "settings in ~/.config/git/config"
expect_same "$before" "$(tail -n "$(printf '%s\n' "$before" | wc -l)" "$H/.config/git/config")" \
  "settings in ~/.config/git/config: every line of it is still there"
expect_kept "$H/.config/git/config" "$before" "settings in ~/.config/git/config: a copy is kept"
expect_same "600 600" "$(mode "$H/.config/git/config") $(mode "$(backups "$H/.config/git/config")")" \
  "settings in ~/.config/git/config: both are as private as it was"

start linked-gitconfig
ana_gitconfig
mkdir -p "$H/dots" "$H/.config/git"
mv "$H/.gitconfig" "$H/dots/gitconfig"
ln -s dots/gitconfig "$H/.gitconfig"
printf '[rerere]\n  enabled = false\n' >"$H/dots/gitconfig-xdg"
ln -s ../../dots/gitconfig-xdg "$H/.config/git/config"
before="$(cat "$H/dots/gitconfig")"
run scripts/symlink.sh
expect_rc 0 "git files that are links: the installer finishes"
expect_ana_settings "git files that are links"
expect_git rerere.enabled false "git files that are links: values behind the second link stay"
expect_same dots/gitconfig "$(readlink "$H/.gitconfig")" "git files that are links: ~/.gitconfig is still the link"
expect_same ../../dots/gitconfig-xdg "$(readlink "$H/.config/git/config")" \
  "git files that are links: ~/.config/git/config is still the link"
expect_same "$before" "$(cat "$H/dots/gitconfig")" "git files that are links: the linked ~/.gitconfig is not touched"

start git-config-global
ana_gitconfig
mv "$H/.gitconfig" "$H/git settings"
EXTRA=("GIT_CONFIG_GLOBAL=$H/git settings")
run scripts/symlink.sh
expect_rc 0 "GIT_CONFIG_GLOBAL: the installer finishes"
expect_ana_settings "GIT_CONFIG_GLOBAL"

start no-git-settings
run scripts/symlink.sh
expect_git alias.undo "reset --soft HEAD~1" "no git settings yet: the project's apply"
inside git config --global user.email ana@home.example
expect_git user.email ana@home.example "no git settings yet: git config --global works afterwards"
expect_same "" "$(project_git -C "$DOTS" status --porcelain)" \
  "no git settings yet: git config --global does not write into the project"
run scripts/symlink.sh
expect_git user.email ana@home.example "no git settings yet: git still works after a second run"

# 1.1.0 and earlier left the include in ~/.gitconfig, after the person's settings
start from-1.1.0
ana_gitconfig
inside git config --file "$H/.gitconfig" --add include.path "$DOTS/git/.gitconfig"
before="$(cat "$H/.gitconfig")"
run scripts/symlink.sh
expect_rc 0 "after 1.1.0: the installer finishes"
expect_ana_settings "after 1.1.0"
expect_same "$(printf '%s\n' "$before" | grep -vF "$DOTS")" "$(cat "$H/.gitconfig")" \
  "after 1.1.0: ~/.gitconfig only loses the project's line"
expect_kept "$H/.gitconfig" "$before" "after 1.1.0: a copy of ~/.gitconfig is kept"

# The same line written by hand, with ~
start tilde-include
ana_gitconfig
mv "$DOTS" "$H/dotfiles"
DOTS="$H/dotfiles"
printf '[include]\n  path = ~/dotfiles/git/.gitconfig\n' >>"$H/.gitconfig"
run scripts/symlink.sh
expect_ana_settings "included by hand as ~/dotfiles"
expect_same "" "$(grep dotfiles "$H/.gitconfig")" "included by hand as ~/dotfiles: that line is gone from ~/.gitconfig"

# ...or, with no ~/.gitconfig, linked it to the project's file, where git config --global then wrote
start linked-by-1.1.0
ln -s "$DOTS/git/.gitconfig" "$H/.gitconfig"
inside git config --global user.email ana@home.example
run scripts/symlink.sh
expect_rc 0 "a ~/.gitconfig linked by 1.1.0: the installer finishes"
project_git -C "$DOTS" checkout -q -- git/.gitconfig
expect_git user.email ana@home.example "a ~/.gitconfig linked by 1.1.0: what was saved there outlives an update"
expect_git alias.unstage "reset HEAD --" "a ~/.gitconfig linked by 1.1.0: the project's settings apply"
inside git config --global user.name Ana
expect_same "" "$(project_git -C "$DOTS" status --porcelain)" \
  "a ~/.gitconfig linked by 1.1.0: git config --global no longer writes into the project"

# The same in a folder that is not a clone (a zip download), inside another repository
start linked-by-1.1.0-zip
command rm -rf "$DOTS/.git"
project_git -C "$TMP/linked-by-1.1.0-zip" init -q
project_git -C "$TMP/linked-by-1.1.0-zip" -c user.name=Test -c user.email=test@example.org \
  commit -q --allow-empty -m "another repository"
ln -s "$DOTS/git/.gitconfig" "$H/.gitconfig"
inside git config --global user.email ana@home.example
run scripts/symlink.sh
cp "$PROJECT/git/.gitconfig" "$DOTS/git/.gitconfig"
expect_git user.email ana@home.example "a ~/.gitconfig linked by 1.1.0, not a clone: what was saved there stays too"

if command -v zsh >/dev/null 2>&1; then
  start own-pager
  printf '[core]\n  pager = less -S\n' | own "$H/.gitconfig"
  run scripts/symlink.sh
  expect_same "less -S" "$(inside zsh -ic 'git var GIT_PAGER' 2>/dev/null)" \
    "a pager set in git also wins in a shell with the project's .zshrc"
else
  echo "skip  the pager in a shell with the project's .zshrc: no zsh here"
fi

# --------------------------------------------------------------------------
# Files and links that are in the way
# --------------------------------------------------------------------------

for os in Darwin Linux; do
  start "files-$os" "$os"
  echo "my zshrc" | own "$H/.zshrc"
  echo "an older zshrc" | own "$H/.zshrc.backup"
  echo "my prompt" | own "$H/dots/p10k"
  ln -s dots/p10k "$H/.p10k.zsh"
  echo "my ghostty" | own "$GHOSTTY"
  echo "an older ghostty" | own "$GHOSTTY.backup"
  run scripts/symlink.sh
  expect_rc 0 "$os, files in the way: the installer finishes"
  expect_linked "$H/.zshrc" zsh/.zshrc "$os, files in the way: ~/.zshrc is linked"
  expect_linked "$GHOSTTY" ghostty/config "$os, files in the way: the Ghostty config is linked"
  expect_kept "$H/.zshrc" "my zshrc" "$os, files in the way: ~/.zshrc is kept"
  expect_kept "$H/.zshrc" "an older zshrc" "$os, files in the way: so is an earlier ~/.zshrc.backup"
  expect_kept "$GHOSTTY" "my ghostty" "$os, files in the way: the Ghostty config is kept"
  expect_kept "$GHOSTTY" "an older ghostty" "$os, files in the way: so is an earlier backup of it"
  expect_same dots/p10k "$(readlink "$(backups "$H/.p10k.zsh")")" \
    "$os, files in the way: a link is kept as the same link"

  before="$(snapshot)"
  run scripts/symlink.sh
  expect_rc 0 "$os, second run: the installer finishes"
  expect_same "$before" "$(snapshot)" "$os, second run: nothing changes"
done

start dangling-link
ln -s "/Volumes/not mounted/zshrc" "$H/.zshrc"
run scripts/symlink.sh
expect_same "/Volumes/not mounted/zshrc" "$(readlink "$(backups "$H/.zshrc")")" \
  "a link to something that is not there now is kept too"

start same-second
printf '#!/bin/sh\necho 20260102030405\n' | stub "$BIN" date
echo "my zshrc" | own "$H/.zshrc"
echo "earlier" | own "$H/.zshrc.backup.20260102030405"
run scripts/symlink.sh
expect_kept "$H/.zshrc" "earlier" "a backup made in the same second is not overwritten"
expect_kept "$H/.zshrc" "my zshrc" "the second one gets a name of its own"

# --------------------------------------------------------------------------
# Failures
# --------------------------------------------------------------------------

for os in Darwin Linux; do
  start "no-folder-$os" "$os"
  ana_gitconfig
  echo "my zshrc" | own "$H/.zshrc"
  echo "in the way" | own "$(dirname "$(dirname "$GHOSTTY")")"
  before="$(snapshot)"
  run scripts/symlink.sh
  expect_failure "$os, a folder that cannot be made: the installer fails"
  expect_same "$before" "$(snapshot)" "$os, a folder that cannot be made: nothing was changed"
  expect_out "None of your files was changed" "$os, a folder that cannot be made: it says so"
done

start broken-gitconfig
echo "my zshrc" | own "$H/.zshrc"
echo "[user" | own "$H/.gitconfig"
before="$(snapshot)"
run scripts/symlink.sh
expect_failure "git settings with a syntax error: the installer fails"
expect_same "$before" "$(snapshot)" "git settings with a syntax error: nothing was changed"
expect_out "None of your files was changed" "git settings with a syntax error: it says so"

start link-fails
echo "my zshrc" | own "$H/.zshrc"
echo "my ghostty" | own "$GHOSTTY"
stub "$BIN" ln <<'EOF'
#!/bin/sh
case "$*" in *ghostty*) echo "ln: no space left" >&2; exit 1 ;; esac
exec /bin/ln "$@"
EOF
run scripts/symlink.sh
expect_failure "a link that cannot be made: the installer fails"
expect_same "my ghostty" "$(cat "$GHOSTTY")" "a link that cannot be made: the file goes back to its place"
expect_same "" "$(backups "$GHOSTTY")" "a link that cannot be made: and leaves no backup behind"
expect_out "Your $GHOSTTY is back in its place" "a link that cannot be made: it says so"
expect_out "done      $H/.zshrc" "a link that cannot be made: it says what was changed"
expect_out "not done  $GHOSTTY" "a link that cannot be made: it says what was not"
rm "$BIN/ln"
run scripts/symlink.sh
expect_rc 0 "a link that cannot be made: running it again finishes the work"
expect_linked "$GHOSTTY" ghostty/config "a link that cannot be made: the rest is linked then"

# A signal (Ctrl+C is one) reaches the script and the command it is running
start stopped-by-a-signal
echo "my zshrc" | own "$H/.zshrc"
stub "$BIN" ln <<'EOF'
#!/bin/sh
kill "$PPID" $$
sleep 2
EOF
run scripts/symlink.sh
expect_failure "stopped by a signal between renaming and linking: the installer fails"
expect_kept "$H/.zshrc" "my zshrc" "stopped by a signal: the renamed file is there"
expect_out "Your $H/.zshrc is now $(backups "$H/.zshrc")" "stopped by a signal: it had said where"
expect_out "not done  $H/.zshrc" "stopped by a signal: it says that the link was not made"

start zed-folder-fails
echo "my zed settings" | own "$H/.config/zed/settings.json"
echo "in the way" | own "$H/.local/bin"
before="$(snapshot)"
run ide/install.sh
expect_failure "ide/install.sh alone, a folder that cannot be made: it fails"
expect_same "$before" "$(snapshot)" "ide/install.sh alone, a folder that cannot be made: nothing was changed"
expect_out "Stopped before the end" "ide/install.sh alone, a folder that cannot be made: it says so"

# --------------------------------------------------------------------------
# Uninstall
# --------------------------------------------------------------------------

start uninstall-1.1.0
ana_gitconfig
before="$(snapshot)"
echo "my zshrc" | own "$H/.zshrc.backup"
ln -s "$DOTS/zsh/.zshrc" "$H/.zshrc"
inside git config --file "$H/.gitconfig" --add include.path "$DOTS/git/.gitconfig"
run scripts/uninstall.sh
expect_rc 0 "uninstall after 1.1.0: it finishes with two includes"
expect_same "my zshrc" "$(cat "$H/.zshrc")" "uninstall after 1.1.0: a backup with the old name comes back"
rm "$H/.zshrc"
expect_same "$before" "$(snapshot)" "uninstall after 1.1.0: only the project's include goes"

start uninstall-linked-by-1.1.0
ln -s "$DOTS/git/.gitconfig" "$H/.gitconfig"
inside git config --global user.email ana@home.example
run scripts/uninstall.sh
expect_same "file" "$([ -L "$H/.gitconfig" ] && echo link || echo file)" \
  "uninstall with ~/.gitconfig linked by 1.1.0: the link goes"
expect_git user.email ana@home.example "uninstall with ~/.gitconfig linked by 1.1.0: what was saved there stays"

start uninstall-not-ours
ana_gitconfig
echo "my zshrc" | own "$H/dots/zshrc"
ln -s dots/zshrc "$H/.zshrc"
echo "a prompt written after the install" | own "$H/.p10k.zsh"
echo "an old prompt" | own "$H/.p10k.zsh.backup"
before="$(snapshot)"
run scripts/uninstall.sh
expect_rc 0 "uninstall with nothing of the project's: it finishes"
expect_same "$before" "$(snapshot)" "uninstall with nothing of the project's: nothing changes"

start uninstall-newest
ln -s "$DOTS/zsh/.zshrc" "$H/.zshrc"
echo "first" | own "$H/.zshrc.backup"
echo "second" | own "$H/.zshrc.backup.20260102030405"
echo "third" | own "$H/.zshrc.backup.20260203040506"
run scripts/uninstall.sh
expect_same "third" "$(cat "$H/.zshrc")" "uninstall: the newest backup comes back"
expect_kept "$H/.zshrc" "first" "uninstall: older ones stay (.backup)"
expect_kept "$H/.zshrc" "second" "uninstall: older ones stay (.backup.<timestamp>)"

# <name>.backup was only made for the zsh and Ghostty files: any other is the person's
start uninstall-own-backups
echo "my old zed settings" | own "$H/.config/zed/settings.json.backup"
echo "my old vt command" | own "$H/.local/bin/vt.backup"
before="$(snapshot)"
run ide/install.sh
run scripts/symlink.sh
run scripts/uninstall.sh
expect_same "$before" "$(snapshot)" "uninstall: a .backup that the installer did not make stays where it is"

# The project's folder was moved, and the installer run again from the new place
start moved-folder
echo "my zshrc" | own "$H/.zshrc"
run scripts/symlink.sh
mv "$DOTS" "$DOTS moved"
DOTS="$DOTS moved"
run scripts/symlink.sh
expect_linked "$H/.zshrc" zsh/.zshrc "a moved folder: installing again links the new place"
run scripts/uninstall.sh
expect_same "my zshrc" "$(cat "$H/.zshrc")" "a moved folder: uninstall brings back the file, not the dead link"
expect_out "another backup, left where it is: $H/.zshrc.backup." "a moved folder: and names the backup it leaves"

# --------------------------------------------------------------------------
# install.sh, from start to end
# --------------------------------------------------------------------------

for os in Darwin Linux; do
  start "install-$os" "$os"
  ana_gitconfig
  echo "my zshrc" | own "$H/.zshrc"
  echo "my prompt" | own "$H/dots/p10k"
  ln -s dots/p10k "$H/.p10k.zsh"
  echo "my ghostty" | own "$GHOSTTY"
  echo "my own vt command" | own "$H/.local/bin/vt"
  echo "my own vt-diff command" | own "$H/dots/vt-diff"
  ln -s ../../dots/vt-diff "$H/.local/bin/vt-diff"
  echo "my zed settings" | own "$H/dots/zed"
  mkdir -p "$H/.config/zed"
  ln -s ../../dots/zed "$H/.config/zed/settings.json"
  echo "my zed keymap" | own "$H/.config/zed/keymap.json"
  # Debian calls it batcat, and the installer links it as bat
  printf '#!/bin/sh\nexit 0\n' | stub "$BIN" batcat
  echo "my own bat, not on the PATH" | own "$H/.local/bin/bat"
  original="$(snapshot)"

  run install.sh
  expect_rc 0 "$os, install.sh: it finishes"
  expect_ana_settings "$os, install.sh"
  expect_linked "$H/.zshrc" zsh/.zshrc "$os, install.sh: ~/.zshrc is linked"
  expect_linked "$H/.local/bin/vt" scripts/vt "$os, install.sh: the vt command is linked"
  expect_linked "$H/.config/zed/settings.json" ide/zed/settings.json "$os, install.sh: the Zed settings are linked"
  expect_kept "$H/.zshrc" "my zshrc" "$os, install.sh: the backup of ~/.zshrc is the person's, not a template"
  expect_kept "$H/.local/bin/vt" "my own vt command" "$os, install.sh: a command with the same name is kept"
  expect_same "my own bat, not on the PATH" "$(cat "$H/.local/bin/bat")" "$os, install.sh: a bat command is left alone"
  expect_same ../../dots/zed "$(readlink "$(backups "$H/.config/zed/settings.json")")" \
    "$os, install.sh: Zed settings that are a link are kept as the same link"

  before="$(snapshot)"
  run install.sh
  expect_rc 0 "$os, install.sh again: it finishes"
  expect_same "$before" "$(snapshot)" "$os, install.sh again: nothing changes"

  run scripts/uninstall.sh
  expect_rc 0 "$os, uninstall: it finishes"
  rm -f "$H/.config/ghostty/themes/catppuccin-mocha"
  expect_same "$original" "$(snapshot)" "$os, uninstall: every file and link is as it was before install.sh"
done

start download-fails
echo "my zshrc" | own "$H/.zshrc"
echo "my ghostty" | own "$GHOSTTY"
# With a bat command there is no link to add: a Debian that has the real batcat would get one here.
printf '#!/bin/sh\nexit 0\n' | stub "$BIN" bat
before="$(snapshot)"
stub "$BIN" git <<EOF
#!/bin/sh
if [ "\$1" = clone ]; then echo "fatal: no network" >&2; exit 128; fi
exec "$GIT" "\$@"
EOF
run install.sh
expect_failure "a download that fails: install.sh fails"
expect_same "$before" "$(snapshot)" "a download that fails: no file of the person's was changed"

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" = 0 ]
