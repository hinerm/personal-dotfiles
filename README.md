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

`install.sh` moves any existing non-symlink `~/.zprofile`, `~/.zshrc`, or `~/.condarc` to `<file>.backup.<YYYYMMDD-HHMMSS>` before creating symlinks. Re-running `./install.sh` skips files that already link here and leaves `~/.zcompdump` intact. Pass `--refresh` to force removal of `~/.zcompdump` so the next shell rebuilds completion metadata.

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

## Design rationale

Several decisions in this repository look more manual than typical dotfiles. Five constraints explain the structure:

- **Every subprocess fork is expensive on this machine.** Direct benchmarks measured a 25.5 ms median runtime for `/usr/bin/true` and 55.0 ms for `/bin/echo hi`. Endpoint security or macOS verification scanning may explain this floor, which is an unverified inference. Idiomatic snippets that fork `brew`, `conda`, `java`, `ruby`, `dirname`, or `git` add up to roughly 1 second on startup, 200 to 350 ms on every Enter press, and 1 to 2 seconds per git Tab press. Replacing startup and prompt forks with static exports and pure-zsh file reads removed that tax.
- **Plain zsh with no plugin framework.** Frameworks such as Oh My Zsh or zpm load dozens of scripts on every shell open and hide where time goes. Keeping a single readable `zshrc` plus Homebrew's `site-functions` makes startup fast and easy to profile.
- **Homebrew owns `git` and `_git` as one source of truth.** Apple's `/usr/bin/git` is an `xcrun` shim that adds roughly 30 to 50 ms to every git invocation. On this machine, `/usr/bin/git rev-parse --show-toplevel` takes a median of 90 to 106 ms compared to 58 to 60 ms for a direct binary. Installing Homebrew `git` removes that shim and installs upstream `git-completion.zsh` directly into `/opt/homebrew/share/zsh/site-functions/_git`. Letting Homebrew manage `_git` avoids a copied script in this repository that could drift out of sync with `git`.
- **Login environment in `zprofile`, interactive behavior in `zshrc`, and deduplication in both.** Login shells read `~/.zprofile` once for `PATH`, `fpath`, and Homebrew variables. Every interactive shell reads `~/.zshrc` for completion, prompt, aliases, and shell functions. Placing `typeset -U path fpath` in both files prevents nested subshells from accumulating duplicate entries. Before this change, `PATH` had 31 entries with 7 duplicates, and `fpath` listed Homebrew's `site-functions` twice. Directory guards (`[[ -d ... ]]`) keep missing tools such as MacPorts or JetBrains Toolbox out of `PATH` on machines where they are absent.
- **Zsh only, with machine-local escapes.** macOS sets `/bin/zsh` as the login shell (`dscl . -read ~ UserShell`), so this repository intentionally leaves `~/.bashrc` and `~/.bash_profile` untouched. Machine-specific secrets or paths belong in `~/.zshrc.local` rather than tracked files.

## Measured performance

Benchmarked on macOS arm64 in `/Users/hiner/code/uwloci/agent-skills` using fresh interactive login shells and PTY tab completion.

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

## Choices, tradeoffs, and maintenance

Each optimization trades a small amount of automatic discovery for zero-fork startup or completion. Review this section before upgrading local toolchains.

### Static Homebrew shellenv (`zprofile`)

- **Why.** Running `eval "$(/opt/homebrew/bin/brew shellenv)"` spawned `brew` on every login shell and cost 133 to 238 ms just to print static environment variables.
- **What changed.** `zprofile` exports `HOMEBREW_PREFIX`, `HOMEBREW_CELLAR`, `HOMEBREW_REPOSITORY`, `FPATH`, `PATH`, `MANPATH`, and `INFOPATH` directly when `/opt/homebrew` exists.
- **Tradeoff.** If Homebrew changes the variables `brew shellenv` emits or moves off `/opt/homebrew`, `zprofile` will not pick up the change automatically.
- **How to update.** Run `/opt/homebrew/bin/brew shellenv` and copy any changed exports into `zprofile`.

### Cached `compinit` and upstream `_git` (`zshrc`)

- **Why.** Uncached `compinit` rescanned `$fpath` and ran `compaudit` on every startup, taking 34 to 39 ms compared to 17 ms cached. Zsh's built-in 388 KB `/usr/share/zsh/5.9/functions/_git` spawned 7 to 13 `git` subprocesses on a single Tab press. For example, `git checkout <TAB>` made 13 calls and took 2,001 ms, and `git add <TAB>` made 9 calls and took 1,452 ms. Upstream `git-completion.zsh` cuts that count to 1 to 4 calls. Setting `zstyle ':completion:*:*:git:*' script` skips the `pkg-config` and `dirname` forks that `_git` otherwise runs to locate `git-completion.bash`.
- **What changed.** `zshrc` runs `compinit -C` when `~/.zcompdump` is newer than 24 hours, relies on Homebrew's `/opt/homebrew/share/zsh/site-functions/_git`, and points `zstyle ':completion:*:*:git:*' script` directly at `git-completion.bash` (falling back to Apple's Command Line Tools path).
- **Tradeoff.** Newly installed CLI completions are not picked up until `~/.zcompdump` ages past 24 hours, and upstream `git-completion.zsh` prints shorter flag and commit descriptions than zsh's built-in `_git`.
- **How to update.** Run `./install.sh --refresh && exec zsh -l` (or `rm -f ~/.zcompdump && exec zsh -l`) after installing a new Homebrew package with completions. To revert to zsh's built-in `_git`, remove the `zstyle ':completion:*:*:git:*' script` block and place `/usr/share/zsh/5.9/functions` ahead of `/opt/homebrew/share/zsh/site-functions` in `fpath` (or uninstall Homebrew `git`).

### `..` and bidirectional case-insensitive completion (`zshrc`)

- **Why.** The prior configuration set `setopt AUTO_PARAM_SLASH` to complete `..`. That option only appends `/` after completing a directory-valued shell variable. Zsh excludes `.` and `..` from filename completion unless `special-dirs` is set. The prior file also set `setopt nocaseglob`, `setopt nocasematch`, and `matcher-list 'm:{a-z}={A-Z}'`. Benchmarks showed `nocaseglob` and `nocasematch` did not affect git completion latency, while making normal shell wildcards and `[[ == ]]` comparisons case-insensitive. In addition, `'m:{a-z}={A-Z}'` only matched lowercase input against uppercase filenames. `setopt correct` remains enabled to preserve spelling prompts for mistyped commands.
- **What changed.** Replaced `setopt AUTO_PARAM_SLASH` with `zstyle ':completion:*' special-dirs true`, removed `setopt nocaseglob` and `setopt nocasematch`, and updated `matcher-list` to `'m:{a-zA-Z}={A-Za-z}'`.
- **Tradeoff.** Shell wildcards such as `ls *.md` and `[[ == ]]` pattern checks are case-sensitive again, matching standard zsh behavior. Tab completion matches case-insensitively in both directions.
- **How to adjust.** Change `special-dirs true` to `special-dirs ..` if you do not want `.` offered in completion menus.

### Zero-fork git and JDK prompt (`zshrc`)

- **Why.** `set_prompt` runs on every `precmd` hook (startup plus every Enter press). Previously, `current_jdk` launched a full JVM (`java -version` piped to `awk`) costing 105 to 146 ms per prompt, and `parse_git_branch` forked `git branch --show-current` costing 62 to 207 ms per prompt. Using command substitution `$(...)` inside `set_prompt` would still fork two subshells even for pure-zsh functions.
- **What changed.** `_prompt_git_branch` walks parent directories reading `.git/HEAD` (including worktree `.git` pointer files) in pure zsh. `_prompt_jdk_version` reads `JAVA_VERSION` from `"$JAVA_HOME/release"`, verified across all installed JDKs (`jdk-21`, `zulu-8`, `zulu-11`, `zulu-17`, and `zulu-21`). Both return results via `REPLY` so `set_prompt` runs in 0.36 ms with zero forks. Standalone `parse_git_branch` and `current_jdk` wrappers remain available.
- **Tradeoff.** On a detached `HEAD`, the prompt displays the 7-character commit SHA instead of hiding the branch segment. `_prompt_jdk_version` falls back to `java -version` only if `"$JAVA_HOME/release"` is missing or unreadable.
- **How to adjust.** To hide detached `HEAD` commits like `git branch --show-current`, delete the `elif [[ -n "$line" ]]` branch in `_prompt_git_branch`.

### Static default JDK 21 (`zshrc`)

- **Why.** Calling `j21` on startup forked `/usr/libexec/java_home -v21` (61 to 127 ms) and printed `JAVA_HOME set to ...` on every new terminal even though the prompt already displays `{21.0.4}`.
- **What changed.** `zshrc` exports `JAVA_HOME="/Library/Java/JavaVirtualMachines/jdk-21.jdk/Contents/Home"` directly when that directory exists, falling back to `/usr/libexec/java_home -v21` only if missing. Interactive aliases (`javas`, `j8`, `j11`, `j17`, `j21`, and `jlatest`) remain unchanged for switching JDKs mid-session.
- **Tradeoff.** Opening a new shell no longer prints `JAVA_HOME set to ...`, and installing a newer JDK 21 under a different directory name keeps using `jdk-21.jdk` until updated.
- **How to update.** Run `javas` to list installed JDK paths and update the static path in `zshrc`.

### Static `conda.sh` and `mamba.sh` without auto-activating `base` (`zshrc`, `condarc`)

- **Why.** Running `conda shell.zsh hook` spawned the Python `conda` binary and auto-activated `base` on every shell open (200 to 223 ms). Testing a cold terminal with `CONDA_SHLVL` unset also showed `conda.sh` running `dirname` twice to compute `condabin`, adding 73.9 ms on startup. `condarc` keeps `conda-forge` with `channel_priority: strict` to avoid mixing `defaults` and `conda-forge` binary packages.
- **What changed.** `zshrc` pre-sets `CONDA_SHLVL=0` and prepends `condabin` when `CONDA_SHLVL` is unset, then sources `conda.sh` and `mamba.sh` directly (under 1 ms total). `condarc` sets `auto_activate_base: false` so re-running `conda init` will not re-enable startup activation.
- **Tradeoff.** The `base` conda environment is not active on shell startup. Run `conda activate base` or `mamba activate <env>` when you need a conda Python environment.
- **How to revert.** Change `auto_activate_base` to `true` in `condarc` and add `conda activate base` after sourcing `conda.sh`.

### Static default Ruby 3.4.1 with lazy `chruby` (`zshrc`)

- **Why.** Sourcing `chruby.sh` and `auto.sh` forked `ls -A`, and running `chruby ruby-3.4.1` spawned Ruby and ran `require 'rubygems'` on every shell open (60 to 209 ms total) just to compute static version and gem paths.
- **What changed.** `zshrc` exports `RUBY_ROOT`, `RUBY_ENGINE`, `RUBY_VERSION`, `GEM_ROOT`, `GEM_HOME`, `GEM_PATH`, and Ruby `PATH` entries directly (matching `chruby_use`, including Ruby's `3.4.0` gem ABI directory for Ruby `3.4.1`). A lazy `chruby` wrapper loads `chruby.sh` on first call so manual switching still works.
- **Tradeoff.** `chruby/auto.sh` is disabled, so changing into a directory with a `.ruby-version` file does not switch Ruby versions automatically. Upgrading default Ruby requires updating the static version and gem ABI directory in `zshrc`.
- **How to update or re-enable `auto.sh`.** After installing a new Ruby under `~/.rubies`, check its `GEM_ROOT` with `~/.rubies/<name>/bin/ruby -e 'require "rubygems"; puts Gem.default_dir'` and update `zshrc`. To re-enable automatic `.ruby-version` switching, replace the static Ruby block with:

  ```zsh
  source /opt/homebrew/opt/chruby/share/chruby/chruby.sh
  source /opt/homebrew/opt/chruby/share/chruby/auto.sh
  chruby ruby-3.4.1
  ```
