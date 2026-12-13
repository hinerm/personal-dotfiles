typeset -U path fpath

if [[ -d /opt/homebrew/share/zsh/site-functions ]]; then
  fpath=("/opt/homebrew/share/zsh/site-functions" $fpath)
fi

# Point Homebrew's upstream _git wrapper directly at git-completion.bash so
# loading _git skips spawning pkg-config and dirname on first Tab press.
if [[ -r /opt/homebrew/share/zsh/site-functions/git-completion.bash ]]; then
  zstyle ':completion:*:*:git:*' script /opt/homebrew/share/zsh/site-functions/git-completion.bash
elif [[ -r /Library/Developer/CommandLineTools/usr/share/git-core/git-completion.bash ]]; then
  zstyle ':completion:*:*:git:*' script /Library/Developer/CommandLineTools/usr/share/git-core/git-completion.bash
fi

autoload -Uz compinit
_zcompdump="${ZDOTDIR:-$HOME}/.zcompdump"
_zcompdump_stale=(${_zcompdump}(N.mh+24))
if [[ ! -f "$_zcompdump" || ${#_zcompdump_stale} -gt 0 ]]; then
  compinit
else
  compinit -C
fi
unset _zcompdump _zcompdump_stale

zstyle ':completion:*' special-dirs true
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
setopt correct

_prompt_git_branch() {
  REPLY=""
  local dir="$PWD" gitdir head_file line
  while true; do
    if [[ -d "$dir/.git" ]]; then
      head_file="$dir/.git/HEAD"
      break
    elif [[ -f "$dir/.git" ]]; then
      IFS= read -r line < "$dir/.git" || return 1
      if [[ "$line" == "gitdir: "* ]]; then
        gitdir="${line#gitdir: }"
        [[ "$gitdir" == /* ]] || gitdir="$dir/$gitdir"
        head_file="$gitdir/HEAD"
        break
      fi
    fi
    [[ "$dir" == "/" || -z "$dir" ]] && return 1
    dir="${dir:h}"
  done

  [[ -r "$head_file" ]] || return 1
  IFS= read -r line < "$head_file" || return 1
  if [[ "$line" == "ref: refs/heads/"* ]]; then
    REPLY="${line#ref: refs/heads/}"
  elif [[ -n "$line" ]]; then
    REPLY="${line[1,7]}"
  fi
}

parse_git_branch() {
  _prompt_git_branch && print -r -- "$REPLY"
}

_prompt_jdk_version() {
  REPLY=""
  [[ -n "$JAVA_HOME" ]] || return 1
  if [[ -r "$JAVA_HOME/release" ]]; then
    local line
    while IFS= read -r line; do
      if [[ "$line" == JAVA_VERSION=* ]]; then
        line="${line#JAVA_VERSION=}"
        REPLY="${line//\"/}"
        return 0
      fi
    done < "$JAVA_HOME/release"
  fi
  REPLY="$(java -version 2>&1 | awk -F '"' '/version/ {print $2}')"
}

current_jdk() {
  _prompt_jdk_version && print -r -- "$REPLY"
}

FG_GREEN="%F{green}"
FG_BLUE="%F{blue}"
FG_YELLOW="%F{yellow}"
FG_CYAN="%F{cyan}"
FG_RESET="%f"

set_prompt() {
  local user="${FG_GREEN}%n${FG_RESET}"
  local dir git_branch jdk

  if [[ "$PWD" == "$HOME" || "$PWD" == "$HOME"/* ]]; then
    dir="${FG_BLUE}~${PWD#$HOME}${FG_RESET}"
  else
    dir="${FG_BLUE}${PWD}${FG_RESET}"
  fi

  _prompt_git_branch
  git_branch="$REPLY"

  _prompt_jdk_version
  jdk="$REPLY"

  PROMPT=""
  if [[ -n "$git_branch" ]]; then
    PROMPT+="${FG_YELLOW}(${git_branch})${FG_RESET} "
  fi

  PROMPT+="${user} ${dir}"

  if [[ -n "$jdk" ]]; then
    PROMPT+=" ${FG_CYAN}{${jdk}}${FG_RESET}"
  fi

  PROMPT+=" %# "
}

autoload -Uz add-zsh-hook
add-zsh-hook precmd set_prompt

alias ll="ls -lah"
alias gs="git status"
alias up="cd .."
alias up2="cd ../.."
alias up3="cd ../../.."
alias up4="cd ../../../.."

alias javas="/usr/libexec/java_home -V"
alias j8='export JAVA_HOME=$(/usr/libexec/java_home -v1.8) && echo "JAVA_HOME set to $JAVA_HOME"'
alias j11='export JAVA_HOME=$(/usr/libexec/java_home -v11) && echo "JAVA_HOME set to $JAVA_HOME"'
alias j17='export JAVA_HOME=$(/usr/libexec/java_home -v17) && echo "JAVA_HOME set to $JAVA_HOME"'
alias j21='export JAVA_HOME=$(/usr/libexec/java_home -v21) && echo "JAVA_HOME set to $JAVA_HOME"'
alias jlatest='export JAVA_HOME=$(/usr/libexec/java_home) && echo "JAVA_HOME set to $JAVA_HOME"'

if [[ -d /Library/Java/JavaVirtualMachines/jdk-21.jdk/Contents/Home ]]; then
  export JAVA_HOME="/Library/Java/JavaVirtualMachines/jdk-21.jdk/Contents/Home"
elif [[ -x /usr/libexec/java_home ]]; then
  export JAVA_HOME="$(/usr/libexec/java_home -v21 2>/dev/null)"
fi

# Pre-setting CONDA_SHLVL=0 avoids two `dirname` forks in conda.sh on a fresh terminal.
if [[ -r /opt/homebrew/Caskroom/miniforge/base/etc/profile.d/conda.sh ]]; then
  if [[ -z "${CONDA_SHLVL+x}" ]]; then
    export CONDA_SHLVL=0
    path=("/opt/homebrew/Caskroom/miniforge/base/condabin" $path)
  fi
  source /opt/homebrew/Caskroom/miniforge/base/etc/profile.d/conda.sh
fi
if [[ -r /opt/homebrew/Caskroom/miniforge/base/etc/profile.d/mamba.sh ]]; then
  source /opt/homebrew/Caskroom/miniforge/base/etc/profile.d/mamba.sh
fi

[[ -r "$HOME/.local/bin/env" ]] && source "$HOME/.local/bin/env"
[[ -d "$HOME/.lmstudio/bin" ]] && path+=("$HOME/.lmstudio/bin")
[[ -d "$HOME/.pixi/bin" ]] && path=("$HOME/.pixi/bin" $path)

# Static equivalent of `chruby ruby-3.4.1` to avoid spawning Ruby and rubygems on startup.
if [[ -d "$HOME/.rubies/ruby-3.4.1" ]]; then
  export RUBY_ROOT="$HOME/.rubies/ruby-3.4.1"
  export RUBY_ENGINE="ruby"
  export RUBY_VERSION="3.4.1"
  export GEM_ROOT="$RUBY_ROOT/lib/ruby/gems/3.4.0"
  export GEM_HOME="$HOME/.gem/$RUBY_ENGINE/$RUBY_VERSION"
  export GEM_PATH="$GEM_HOME:$GEM_ROOT${GEM_PATH:+:$GEM_PATH}"
  if [[ -d "$GEM_ROOT/bin" ]]; then
    path=("$GEM_HOME/bin" "$GEM_ROOT/bin" "$RUBY_ROOT/bin" $path)
  else
    path=("$GEM_HOME/bin" "$RUBY_ROOT/bin" $path)
  fi
fi

if [[ -r /opt/homebrew/opt/chruby/share/chruby/chruby.sh ]]; then
  chruby() {
    unfunction chruby
    source /opt/homebrew/opt/chruby/share/chruby/chruby.sh
    chruby "$@"
  }
fi

if [[ -f "$HOME/.zshrc.local" ]]; then
  source "$HOME/.zshrc.local"
fi
