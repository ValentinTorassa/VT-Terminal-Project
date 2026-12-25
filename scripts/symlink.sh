#!/usr/bin/env bash
# Links this project's files into the home folder and includes its git settings. Whatever is in the way is
# renamed to <name>.backup.<timestamp>, and git settings of yours win over the project's. Everything is
# checked before the first change, and running it again changes nothing. To go back: scripts/uninstall.sh
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=scripts/home-files.sh disable=SC1091
source "$DOTFILES_DIR/scripts/home-files.sh"

# ---------- Checks ----------
PROBLEMS=""

# can_create <path>: looks at the nearest folder above it that exists
can_create() {
  local dir
  dir="$(dirname "$1")"
  while [[ ! -e "$dir" && ! -L "$dir" ]]; do dir="$(dirname "$dir")"; done
  if [[ ! -d "$dir" || ! -w "$dir" ]]; then
    PROBLEMS+="      $1: $dir is not a folder you can write in"$'\n'
  fi
}

check_link() {
  if [[ ! -f "$1" ]]; then PROBLEMS+="      $1 is missing"$'\n'; fi
  if [[ ! "$2" -ef "$1" ]]; then can_create "$2"; fi
}

if ! (cd / && git config --list >/dev/null); then
  PROBLEMS+="      git cannot read your settings (its own message is above)"$'\n'
fi
if ! starts_with_project "${GIT_FILES[0]}"; then
  can_create "${GIT_FILES[0]}"
  if [[ -e "${GIT_FILES[0]}" && ! -w "${GIT_FILES[0]}" ]]; then
    PROBLEMS+="      ${GIT_FILES[0]} is read-only"$'\n'
  fi
fi
each_link check_link

if [[ -n "$PROBLEMS" ]]; then
  printf '[!] None of your files was changed. Fix this and run it again:\n%s' "$PROBLEMS" >&2
  exit 1
fi

# ---------- From here on, a failure says what was done and what was not ----------
NEW_GIT=""

say_state() {
  if [[ "$2" -ef "$1" ]]; then echo "      done      $2"; else echo "      not done  $2"; fi
}

on_exit() {
  local status=$?
  if [[ -n "$NEW_GIT" ]]; then rm -f "$NEW_GIT"; fi
  if [[ "$status" -ne 0 ]]; then
    {
      echo "[!] Stopped before the end. This is how it was left:"
      if starts_with_project "${GIT_FILES[0]}"; then
        echo "      done      git settings, in ${GIT_FILES[0]}"
      else
        echo "      not done  git settings, in ${GIT_FILES[0]}"
      fi
      each_link say_state
      echo "    The lines above it say which files of yours were renamed. Run it again to finish, or"
      echo "    go back with: bash \"$DOTFILES_DIR/scripts/uninstall.sh\""
    } >&2
  fi
}
trap on_exit EXIT
# On a signal the status above would be 0
trap 'exit 130' INT
trap 'exit 143' TERM

# ---------- Git ----------
# For a file that is edited instead of replaced
keep_copy() {
  local copy
  copy="$(new_backup_name "$1")"
  cp -p "$1" "$copy"
  echo "  [!] A copy of your $1 is in $copy"
}

include_git_settings() {
  local first="${GIT_FILES[0]}" file

  if starts_with_project "$first"; then
    echo "  -> git settings are already included in $first"
  else
    NEW_GIT="$(mktemp "${TMPDIR:-/tmp}/vt-gitconfig.XXXXXX")"
    git config --file "$NEW_GIT" include.path "$GIT_SRC"
    mkdir -p "$(dirname "$first")"
    if [[ -f "$first" ]]; then
      keep_copy "$first"
      remove_project "$first"
    fi
    if [[ -f "$first" ]]; then cat "$first" >>"$NEW_GIT"; fi
    git config --file "$NEW_GIT" --list >/dev/null
    cat "$NEW_GIT" >"$first"
    echo "  -> $GIT_SRC => included at the top of $first, so your own settings win"
  fi

  # 1.1.0 and earlier included it in ~/.gitconfig, after the person's settings, so it won over them
  for file in "${GIT_FILES[@]:1}"; do
    if [[ -n "$(project_includes "$file")" ]]; then keep_copy "$file"; fi
    remove_project "$file"
  done
}

echo "[*] Creating symlinks..."
include_git_settings
each_link backup_and_link
echo "[*] Symlinks created!"
