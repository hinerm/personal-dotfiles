#!/usr/bin/env zsh
set -euo pipefail

REPO_DIR="${0:A:h}"
STAMP="$(date +%Y%m%d-%H%M%S)"
changed=0

link_file() {
  local src="$REPO_DIR/$1"
  local dest="$HOME/$2"

  if [[ -L "$dest" && "${dest:A}" == "${src:A}" ]]; then
    print -r -- "OK      $dest -> $src (already linked)"
    return 0
  fi

  if [[ -e "$dest" || -L "$dest" ]]; then
    local backup="${dest}.backup.${STAMP}"
    mv "$dest" "$backup"
    print -r -- "BACKUP  $dest -> $backup"
  fi

  ln -s "$src" "$dest"
  print -r -- "LINK    $dest -> $src"
  changed=1
}

link_file "zprofile" ".zprofile"
link_file "zshrc" ".zshrc"
link_file "condarc" ".condarc"

if [[ $changed -eq 1 || "${1:-}" == "--refresh" ]] && [[ -f "$HOME/.zcompdump" ]]; then
  rm -f "$HOME/.zcompdump"
  print -r -- "REFRESH Removed stale $HOME/.zcompdump (rebuilds on next shell)"
fi
