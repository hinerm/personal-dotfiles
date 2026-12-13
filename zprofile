typeset -U path fpath

# Static equivalent of `eval "$(/opt/homebrew/bin/brew shellenv)"`.
if [[ -d /opt/homebrew ]]; then
  export HOMEBREW_PREFIX="/opt/homebrew"
  export HOMEBREW_CELLAR="/opt/homebrew/Cellar"
  export HOMEBREW_REPOSITORY="/opt/homebrew"
  fpath=("/opt/homebrew/share/zsh/site-functions" $fpath)
  export FPATH
  path=("/opt/homebrew/bin" "/opt/homebrew/sbin" $path)
  if [[ -n "${MANPATH-}" ]]; then
    export MANPATH="${MANPATH%"${MANPATH##*[!:]}"}"
    export MANPATH=":${MANPATH#"${MANPATH%%[!:]*}"}"
  fi
  export INFOPATH="/opt/homebrew/share/info:${INFOPATH:-}"
fi

if [[ -d /opt/local/bin ]]; then
  path=("/opt/local/bin" "/opt/local/sbin" $path)
fi

if [[ -d "$HOME/Library/Application Support/JetBrains/Toolbox/scripts" ]]; then
  path+=("$HOME/Library/Application Support/JetBrains/Toolbox/scripts")
fi
