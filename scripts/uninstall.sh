#!/usr/bin/env bash
# Takes this project's links and git settings out of the home folder and puts the newest backup of each
# file back. A file, link or include that is not the project's stays as it is.
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=scripts/home-files.sh disable=SC1091
source "$DOTFILES_DIR/scripts/home-files.sh"

trap '[[ $? -eq 0 ]] || echo "[!] Stopped before the end. Only what is listed above was done." >&2' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

echo "[*] Removing symlinks and restoring backups..."

restore() {
  local src="$1"
  local dest="$2"
  local backup="" dead="" file

  # The newest one. A link that leads nowhere only counts if there is nothing else: after moving this
  # folder and installing again, the newest backup is the link to the old place.
  while IFS= read -r file; do
    if [[ -e "$file" ]]; then backup="$file"; else dead="$file"; fi
  done < <(list_backups "$dest")
  backup="${backup:-$dead}"

  if [[ -L "$dest" && "$dest" -ef "$src" ]]; then
    rm "$dest"
    echo "  -> Removed symlink $dest"
  elif [[ -e "$dest" || -L "$dest" ]]; then
    echo "  [!] $dest is not a link to this project, leaving it as it is${backup:+ (backup: $backup)}"
    return
  fi

  if [[ -n "$backup" ]]; then
    mv "$backup" "$dest"
    echo "  -> Restored $backup => $dest"
    list_backups "$dest" | sed 's/^/     another backup, left where it is: /'
  fi
}

each_link restore

# Linked by ide/install.sh
if [[ "$(uname)" == "Linux" && -n "${XDG_CONFIG_HOME:-}" ]]; then
  ZED_CONFIG_DIR="$XDG_CONFIG_HOME/zed"
else
  ZED_CONFIG_DIR="$HOME/.config/zed"
fi
restore "$DOTFILES_DIR/ide/zed/settings.json" "$ZED_CONFIG_DIR/settings.json"
restore "$DOTFILES_DIR/ide/zed/keymap.json" "$ZED_CONFIG_DIR/keymap.json"
for script in "$DOTFILES_DIR"/ide/scripts/vt-*; do
  restore "$script" "$HOME/.local/bin/$(basename "$script")"
done

# Git
for file in "${GIT_FILES[@]}"; do
  if [[ -s "$file" ]]; then
    remove_project "$file"
    # If that was all it had, the installer made it
    if [[ ! -L "$file" && ! -s "$file" ]]; then rm -f "$file"; fi
  fi
done

echo "[*] Uninstall complete. Restart your terminal."
