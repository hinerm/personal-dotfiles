# Personal dotfiles

Fast, minimal zsh configuration for macOS on Apple Silicon.

## Repository layout

| File | Symlink target | Role |
|---|---|---|
| `zprofile` | `~/.zprofile` | Login environment (`HOMEBREW_*`, `PATH`, `fpath`) without spawning `brew` |
| `zshrc` | `~/.zshrc` | Interactive completion, zero-fork prompt, Java, conda, mamba, and Ruby setup |
| `condarc` | `~/.condarc` | Conda-forge channel configuration with `auto_activate_base: false` |
| `install.sh` | Run directly | Backs up existing dotfiles with a timestamp and links this repository |

## Prerequisites

Install Homebrew `git` so `/opt/homebrew/bin/git` replaces Apple's `/usr/bin/git` `xcrun` shim and provides upstream `git-completion.zsh` in `/opt/homebrew/share/zsh/site-functions/_git`:

```zsh
brew install git
```

## Install or update

Run the installer from this repository:

```zsh
./install.sh
```

`install.sh` moves any existing non-symlink `~/.zprofile`, `~/.zshrc`, or `~/.condarc` to `<file>.backup.<YYYYMMDD-HHMMSS>` before creating symlinks. Re-running `./install.sh` skips files that already link here. Pass `--refresh` to force removal of `~/.zcompdump` so the next shell rebuilds completion metadata.

Put machine-only overrides in `~/.zshrc.local`. `zshrc` sources that file when it exists.

## Roll back

Replace each symlink with its timestamped backup and start a new shell:

```zsh
mv ~/.zprofile.backup.<STAMP> ~/.zprofile
mv ~/.zshrc.backup.<STAMP> ~/.zshrc
mv ~/.condarc.backup.<STAMP> ~/.condarc
rm -f ~/.zcompdump
exec zsh -l
```

## Measured performance

Benchmarked on macOS arm64 in `/Users/hiner/code/uwloci/agent-skills` using real interactive login shells and PTY tab completion. Even `/usr/bin/true` has a 25.5 ms median spawn cost on this machine, so eliminating subprocess forks in startup, `precmd`, and git completion accounts for most of the gain.

| Metric | Before | After | Speedup |
|---|---|---|---|
| `zsh -l -i -c exit` (startup files only) | 617.8 ms | 148.5 ms | 4.2x |
| `zsh -l -i` to first prompt (startup plus `precmd`) | 873 to 1,255 ms | 172.3 ms | 5.1x to 7.3x |
| `set_prompt` (`precmd` on every Enter press) | 209 to 353 ms | 0.36 ms | ~600x |
| `git <TAB>` | 281.8 ms | 16.0 ms | 17.6x |
| `git checkout <TAB>` | 2,000.6 ms | 362.1 ms | 5.5x |
| `git add <TAB>` | 1,452.3 ms | 56.9 ms | 25.5x |
| `git diff <TAB>` | 1,361.9 ms | 160.9 ms | 8.5x |
| `git log <TAB>` | 806.6 ms | 87.2 ms | 9.3x |
| `cd ..<TAB>` | Bell (no completion) | Completes `../` in 7.8 ms | Fixed |

## Optimizations, tradeoffs, and maintenance

Each optimization trades a small amount of automatic discovery for zero-fork startup or completion. Review this section before upgrading local toolchains.

### Static Homebrew shellenv (`zprofile`)

- **Change.** `zprofile` sets `HOMEBREW_PREFIX`, `HOMEBREW_CELLAR`, `HOMEBREW_REPOSITORY`, `FPATH`, `PATH`, `MANPATH`, and `INFOPATH` directly instead of running `eval "$(/opt/homebrew/bin/brew shellenv)"`.
- **Tradeoff.** If Homebrew changes the variables `brew shellenv` emits or moves off `/opt/homebrew`, `zprofile` will not pick up the change automatically.
- **How to update.** Run `/opt/homebrew/bin/brew shellenv` and copy any changed exports into `zprofile`.

### Cached `compinit` and upstream `_git` (`zshrc`)

- **Change.** `zshrc` runs `compinit -C` when `~/.zcompdump` is newer than 24 hours, relies on Homebrew's `/opt/homebrew/share/zsh/site-functions/_git` (upstream `git-completion.zsh`, which spawns 1 to 4 `git` subprocesses instead of 7 to 13 from zsh's built-in `_git`), and points `zstyle ':completion:*:*:git:*' script` directly at `git-completion.bash` to skip `pkg-config` and `dirname` forks.
- **Tradeoff.** Newly installed CLI completions are not picked up until `~/.zcompdump` ages past 24 hours, and upstream `git-completion.zsh` prints shorter flag and commit descriptions than zsh's built-in `_git`.
- **How to update.** Run `rm -f ~/.zcompdump && exec zsh -l` after installing a new Homebrew package with completions. To revert to zsh's built-in `_git`, remove the `zstyle ':completion:*:*:git:*' script` block and place `/usr/share/zsh/5.9/functions` ahead of `/opt/homebrew/share/zsh/site-functions` in `fpath` (or uninstall Homebrew `git`).

### `..` and bidirectional case-insensitive completion (`zshrc`)

- **Change.** Replaced `setopt AUTO_PARAM_SLASH` (which only appends `/` to directory-valued shell variables) with `zstyle ':completion:*' special-dirs true`. Removed `setopt nocaseglob` and `setopt nocasematch`, and changed `matcher-list` from `'m:{a-z}={A-Z}'` to `'m:{a-zA-Z}={A-Za-z}'`.
- **Tradeoff.** Shell wildcards such as `ls *.md` and `[[ == ]]` pattern checks are now case-sensitive again, matching standard zsh behavior. Tab completion matches case-insensitively in both directions.
- **How to adjust.** Change `special-dirs true` to `special-dirs ..` if you do not want `.` offered in completion menus.

### Zero-fork git and JDK prompt (`zshrc`)

- **Change.** `_prompt_git_branch` walks parent directories reading `.git/HEAD` (including worktree `.git` pointer files) instead of calling `git branch --show-current`. `_prompt_jdk_version` reads `JAVA_VERSION` from `"$JAVA_HOME/release"` instead of spawning `java -version`. Both return values via `REPLY` to avoid subshell forks inside `set_prompt`.
- **Tradeoff.** On a detached `HEAD`, the prompt displays the 7-character commit SHA instead of hiding the branch segment. `_prompt_jdk_version` falls back to `java -version` only if `"$JAVA_HOME/release"` is missing or unreadable.
- **How to adjust.** To hide detached `HEAD` commits like `git branch --show-current`, delete the `elif [[ -n "$line" ]]` branch in `_prompt_git_branch`.

### Static default JDK 21 (`zshrc`)

- **Change.** Sets `JAVA_HOME="/Library/Java/JavaVirtualMachines/jdk-21.jdk/Contents/Home"` directly when that directory exists, falling back to `/usr/libexec/java_home -v21` only if missing. Keeps `javas`, `j8`, `j11`, `j17`, `j21`, and `jlatest` aliases for interactive switching.
- **Tradeoff.** Opening a new shell no longer prints `JAVA_HOME set to ...`, and installing a newer JDK 21 in a different directory name will keep using `jdk-21.jdk` until updated.
- **How to update.** Run `javas` to list installed JDK paths and update the static path in `zshrc`.

### Static `conda.sh` and `mamba.sh` without auto-activating `base` (`zshrc`, `condarc`)

- **Change.** Sources `conda.sh` and `mamba.sh` directly instead of running `conda shell.zsh hook`, pre-sets `CONDA_SHLVL=0` and `condabin` on a fresh terminal to skip two `dirname` forks inside `conda.sh`, and sets `auto_activate_base: false` in `condarc`.
- **Tradeoff.** The `base` conda environment is not active on shell startup. Run `conda activate base` or `mamba activate <env>` when you need a conda Python environment.
- **How to revert.** Change `auto_activate_base` to `true` in `condarc` and add `conda activate base` after sourcing `conda.sh`.

### Static default Ruby 3.4.1 with lazy `chruby` (`zshrc`)

- **Change.** Exports `RUBY_ROOT`, `RUBY_ENGINE`, `RUBY_VERSION`, `GEM_ROOT`, `GEM_HOME`, `GEM_PATH`, and Ruby `PATH` entries directly instead of sourcing `chruby.sh`, `auto.sh`, and running `chruby ruby-3.4.1` (which spawned `ruby` and loaded `rubygems` on startup). Calling `chruby` loads `chruby.sh` on first use.
- **Tradeoff.** `chruby/auto.sh` is disabled, so `cd` into a directory with a `.ruby-version` file will not switch Ruby versions automatically. Upgrading default Ruby requires updating the static version and gem ABI directory in `zshrc`.
- **How to update or re-enable `auto.sh`.** After installing a new Ruby under `~/.rubies`, check its `GEM_ROOT` with `~/.rubies/<name>/bin/ruby -e 'require "rubygems"; puts Gem.default_dir'` and update `zshrc`. To re-enable automatic `.ruby-version` switching, replace the static Ruby block with:

  ```zsh
  source /opt/homebrew/opt/chruby/share/chruby/chruby.sh
  source /opt/homebrew/opt/chruby/share/chruby/auto.sh
  chruby ruby-3.4.1
  ```
