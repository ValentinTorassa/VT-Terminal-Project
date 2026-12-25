# shellcheck shell=bash
# Sourced by symlink.sh, uninstall.sh and ide/install.sh: how they treat the files in the home folder.
# Needs DOTFILES_DIR. Nothing that belongs to the person is deleted or overwritten.

# each_link <function>: calls it once per link, with the file in this project and its place in the home.
each_link() {
  "$1" "$DOTFILES_DIR/zsh/.zshrc" "$HOME/.zshrc"
  "$1" "$DOTFILES_DIR/zsh/.p10k.zsh" "$HOME/.p10k.zsh"
  if [[ "$(uname -s)" == "Darwin" ]]; then
    "$1" "$DOTFILES_DIR/ghostty/config" "$HOME/Library/Application Support/com.mitchellh.ghostty/config"
  else
    "$1" "$DOTFILES_DIR/ghostty/config" "$HOME/.config/ghostty/config"
  fi
  "$1" "$DOTFILES_DIR/scripts/vt-term" "$HOME/.local/bin/vt-term"
  "$1" "$DOTFILES_DIR/scripts/claude-resume" "$HOME/.local/bin/claude-resume"
  "$1" "$DOTFILES_DIR/scripts/vt" "$HOME/.local/bin/vt"
}

# ---------- Backups ----------
# <name>.backup.<timestamp>, with a number after it if that name is taken
new_backup_name() {
  local base name n=1
  base="$1.backup.$(date +%Y%m%d%H%M%S)"
  name="$base"
  while [[ -e "$name" || -L "$name" ]]; do
    name="$base.$n"
    n=$((n + 1))
  done
  printf '%s\n' "$name"
}

# list_backups <path>: the ones the installer made, oldest first
list_backups() {
  local file name='\.backup\.[0-9]{14}(\.[0-9]+)?$'
  # 1.1.0 and earlier made <name>.backup, and only for these
  case "$1" in */.zshrc | */.p10k.zsh | *ghostty/config) name="\\.backup\$|$name" ;; esac
  for file in "$1".backup*; do
    if [[ (-e "$file" || -L "$file") && "$file" =~ $name ]]; then printf '%s\n' "$file"; fi
  done
}

# backup_and_link <file in this project> <place in the home>: a file or a link that is in the way is
# renamed, so a link stays the same link.
backup_and_link() {
  local src="$1" dest="$2" backup=""

  if [[ "$dest" -ef "$src" ]]; then
    echo "  -> $dest is already linked"
    return
  fi

  mkdir -p "$(dirname "$dest")"
  if [[ -e "$dest" || -L "$dest" ]]; then
    backup="$(new_backup_name "$dest")"
    mv "$dest" "$backup"
    echo "  [!] Your $dest is now $backup"
  fi
  if ! ln -s "$src" "$dest"; then
    if [[ -n "$backup" ]]; then mv "$backup" "$dest" && echo "  [!] Your $dest is back in its place"; fi
    exit 1
  fi
  echo "  -> $src => $dest"
}

# ---------- Git ----------
# The files git reads as the person's, in that order. It keeps the last value it reads, so the project's
# settings are included at the top of the first one: anything set there or in ~/.gitconfig wins.
GIT_SRC="$DOTFILES_DIR/git/.gitconfig"
# shellcheck disable=SC2034  # used by the scripts that source this one
if [[ -n "${GIT_CONFIG_GLOBAL:-}" ]]; then
  GIT_FILES=("$GIT_CONFIG_GLOBAL")
else
  GIT_FILES=("${XDG_CONFIG_HOME:-$HOME/.config}/git/config" "$HOME/.gitconfig")
fi

# is_project_include <include.path value>
is_project_include() {
  case "$1" in
    \~/*) [[ "$HOME/${1#\~/}" -ef "$GIT_SRC" ]] ;;
    *) [[ "$1" -ef "$GIT_SRC" ]] ;;
  esac
}

# starts_with_project <file>: is the project's include the first thing git reads in it?
starts_with_project() {
  local first=""
  [[ -f "$1" ]] || return 1
  IFS= read -r first < <(git config --file "$1" --list) || true
  [[ "$first" == include.path=* ]] && is_project_include "${first#include.path=}"
}

# project_includes <file>: its include.path values that lead to the project's settings, as written there
project_includes() {
  local value
  [[ -f "$1" ]] || return 0
  { git config --file "$1" --get-all include.path || true; } | sort -u | while IFS= read -r value; do
    if is_project_include "$value"; then printf '%s\n' "$value"; fi
  done
}

# remove_project <file>: takes the project's settings out of a git config file. Every other line stays.
remove_project() {
  local file="$1" value copy
  if [[ -L "$file" && "$file" -ef "$GIT_SRC" ]]; then
    # 1.1.0 and earlier linked ~/.gitconfig to the project's file when there was none, and from then on
    # `git config --global` wrote into the project. What was saved that way stays, in a file of its own.
    if git -C "$DOTFILES_DIR" ls-files --error-unmatch git/.gitconfig &>/dev/null &&
      git -C "$DOTFILES_DIR" diff --quiet HEAD -- git/.gitconfig; then
      rm "$file"
      echo "  -> Removed symlink $file"
    else
      copy="$(mktemp "$file.XXXXXX")"
      cp "$GIT_SRC" "$copy"
      mv -f "$copy" "$file"
      echo "  [!] $file was a link to $GIT_SRC, where git config --global saved your settings:"
      echo "      it is now a file of yours with a copy of them"
    fi
  elif [[ -n "$(project_includes "$file")" ]]; then
    project_includes "$file" | while IFS= read -r value; do
      git config --file "$file" --unset-all include.path \
        "^$(printf '%s' "$value" | sed 's/[][\\.*^$+?(){}|]/\\&/g')\$"
    done
    echo "  -> Took the project's git settings out of $file"
  fi
}
