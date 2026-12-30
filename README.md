# Git Commit Prefixer (Zsh Plugin)

A lightweight, dependency-free **Zsh plugin** to add **consistent commit prefixes**, **scopes**, **breaking change markers**, **ticket references**, **footers**, and optional **icons** to your Git commit messages.

Includes **short default shortcuts (`gcmp` & `git prefix`)**, **interactive selection** (`fzf` or numbered menu), **smart Zsh tab completion**, **Git hooks (`prepare-commit-msg` & `commit-msg`)**, a **commit linter**, **per-project configuration**, an optional **ZLE keybinding widget**, and opt-in **per-type aliases (`gfeat`, `gfix`, ...)**.

---

## ⚡ Quick Start

```bash
# Short default alias (`gcmp`) or Git subcommand (`git prefix`)
gcmp feat "add dark mode toggle"
# ✨ [feat]: add dark mode toggle

git prefix --preset conventional "feat(auth)!" "switch to OAuth2 PKCE" --closes 42
# feat(auth)!: switch to OAuth2 PKCE
#
# Closes #42

# Interactive commit wizard (checks staged changes, prompts, previews & confirms)
gcmp

# Install Git hooks so plain `git commit` gets interactive prefixing + lint enforcement
gcmp hook install
```

---

## ✨ Features

- **Multiple prefix styles:** `brackets` (`[feat]:`), `labels` (`Feature:`), and `conventional` (`feat:`).
- **Icon themes:** `classic` (emojis), `minimal` (Unicode symbols), or `none`.
- **Presets & custom templates:** one-command presets (`brackets`, `conventional`, `gitmoji`, `minimal`, `labels`) plus customizable `{icon}`, `{prefix}`, `{message}`, `{ticket}` format strings.
- **Scopes, breaking changes & footers:** inline (`feat(auth)!`) or via flags (`-s`, `-b`, `--breaking-desc`, `--closes`, `--footer`, `--body`).
- **Automatic branch ticket detection:** extract Jira/Linear/GitHub ticket IDs from the current Git branch into `footer`, `scope`, or `subject` (works in both CLI and `prepare-commit-msg` hook).
- **Git hooks & commit linter:** `hook install|uninstall|status` for `prepare-commit-msg` and `commit-msg`, plus `lint` (single message, `--file`, `stdin`, `--range`, or `--last N` for CI/PRs).
- **Team & workflow tools:** `init` interactive repo setup, `changelog` Markdown generator from Git history, and `doctor` health check.
- **Interactive commit & setup wizards:** `-i` checks staged files, guides type/scope/breaking description/message/body/closes, and confirms `[Y/n/e]`; `config wizard` sets up global defaults and `init` sets up per-project repos.
- **Smart Zsh tab completion:** completes built-in & project custom types, inline scopes (`feat(<TAB>`), `-s` scopes (from `.git-commit-prefixer` + recent `git log`), `git commit-prefix <TAB>`, subcommands, and `git commit` flags after `--`.
- **Modular & fast startup:** lazy-loaded `lib/*.zsh` subcommand modules, namespaced variables, associative arrays, and `emulate -L zsh` isolation.

---

## 📦 Installation

### Oh My Zsh
1. Clone the plugin into your Oh My Zsh custom plugins folder:
   ```bash
   git clone https://github.com/dvigo/git-commit-prefixer.git "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins/git-commit-prefixer"
   ```
2. Enable it in `~/.zshrc`:
   ```zsh
   plugins=(... git-commit-prefixer)
   ```
3. Reload Zsh:
   ```zsh
   source ~/.zshrc
   ```

### Zinit
```zsh
zinit light dvigo/git-commit-prefixer
```

### Sheldon
```toml
[plugins.git-commit-prefixer]
github = "dvigo/git-commit-prefixer"
```

### Zap
```zsh
plug "dvigo/git-commit-prefixer"
```

### Antigen
```zsh
antigen bundle dvigo/git-commit-prefixer
```

### Manual
```bash
git clone https://github.com/dvigo/git-commit-prefixer.git ~/.zsh/git-commit-prefixer
```
Add to `~/.zshrc`:
```zsh
source ~/.zsh/git-commit-prefixer/git-commit-prefixer.plugin.zsh
```

---

## 🎥 Demo & Interactive Docs

![Git Commit Prefixer Demo](assets/commit-prefixer.svg)

Open [docs/index.html](docs/index.html) directly in your browser (or publish `/docs` via **GitHub Pages**) for an interactive commit playground, config builder, and searchable command reference.

---

## ⚙️ Configuration

Avoid editing `icons.conf` directly inside the plugin directory so future `git pull` updates never conflict. Configuration is resolved in the following order (highest precedence last):

1. **Built-in defaults** (`icons.conf`)
2. **User config file:** `${XDG_CONFIG_HOME:-$HOME/.config}/git-commit-prefixer/config.zsh` (managed via `git-commit-prefixer config`)
3. **Environment variables in `~/.zshrc`:**
   ```zsh
   export GIT_COMMIT_PREFIXER_USE_ICONS=true                  # true | false
   export GIT_COMMIT_PREFIXER_PREFIX_STYLE=brackets           # brackets | labels | conventional
   export GIT_COMMIT_PREFIXER_ICON_STYLE=classic              # classic | minimal | none
   export GIT_COMMIT_PREFIXER_FORMAT="{icon} {prefix} {message}"
   export GIT_COMMIT_PREFIXER_TICKET_PATTERN="[A-Z]+-[0-9]+"  # Regex for branch ticket extraction
   export GIT_COMMIT_PREFIXER_TICKET_POSITION=footer          # footer | scope | subject
   export GIT_COMMIT_PREFIXER_MAX_LENGTH=72                   # 0 disables subject length warning

   # Short alias defaults to `gcmp` (only if not already taken, avoiding Oh My Zsh's `gcp` = `git cherry-pick`)
   # Override or disable it if you prefer:
   export GIT_COMMIT_PREFIXER_ALIAS="gcpx"
   # export GIT_COMMIT_PREFIXER_NO_DEFAULT_ALIAS=true

   # Opt-in per-type shorthand aliases: gfeat, gfix, gbuild, gchore, gci, gdocs, gstyle, grefactor, gperf, gtest, grevert
   export GIT_COMMIT_PREFIXER_TYPE_ALIASES=true

   # Optional ZLE keybinding widget (e.g. Ctrl+G opens type picker and fills the prompt)
   export GIT_COMMIT_PREFIXER_KEYBIND="^G"
   ```
4. **Per-project `.git-commit-prefixer`** at your Git repository root (see [.git-commit-prefixer.example](.git-commit-prefixer.example), safely parsed as `KEY=VALUE`, never executed):
   ```ini
   PREFIX_STYLE=conventional
   ICON_STYLE=none
   USE_ICONS=false
   FORMAT="{icon} {prefix} {message}"
   TICKET_PATTERN="[A-Z]+-[0-9]+"
   TICKET_POSITION=footer
   MAX_LENGTH=72
   SCOPES="auth,api,ui,cli"
   TYPE:wip=🚧|…|[wip]:|WIP:|wip:|Work in progress
   ```
5. **Per-command CLI flags** (`--style`, `--theme`, `--format`, `--icons`, `--no-icons`, `--ticket`, `--no-ticket`).

### Manage Configuration & Presets from the CLI

```bash
git-commit-prefixer config wizard                 # Interactive global setup wizard
git-commit-prefixer config show
git-commit-prefixer config preset conventional   # brackets | conventional | gitmoji | minimal | labels
git-commit-prefixer config style conventional
git-commit-prefixer config theme minimal
git-commit-prefixer config icons false
git-commit-prefixer config format "{prefix} {icon} {message}"
git-commit-prefixer config ticket-pattern "[A-Z]+-[0-9]+"
git-commit-prefixer config ticket-position footer
git-commit-prefixer config max-length 72
git-commit-prefixer config type-aliases true      # Enable gfeat, gfix, gdocs...
git-commit-prefixer config reset
```

### Quick Per-Project Setup (`init`)

```bash
git-commit-prefixer init
```
Interactively generates `.git-commit-prefixer` at the repository root and optionally installs the Git hooks.

### Custom Commit Types

Add custom types globally in `~/.config/git-commit-prefixer/config.zsh` or `~/.zshrc`:

```zsh
# git-commit-prefixer-add-type <name> <classic> <minimal> <brackets> <labels> <conventional> [description]
git-commit-prefixer-add-type wip "🚧" "…" "[wip]:" "WIP:" "wip:" "Work in progress"
```

---

## 🪝 Git Hooks & Linting

Keep commit conventions consistent across terminal commands, IDEs, and CI:

```bash
# Install both prepare-commit-msg and commit-msg hooks in the current repo
git-commit-prefixer hook install

# Or install a single hook
git-commit-prefixer hook install --type commit-msg
git-commit-prefixer hook install --type prepare-commit-msg

# Check status or uninstall safely (never removes unmanaged custom hooks)
git-commit-prefixer hook status
git-commit-prefixer hook uninstall

# Lint a single message, a file, or an entire PR range in CI
git-commit-prefixer lint "✨ [feat]: add login form"
git-commit-prefixer lint --file .git/COMMIT_EDITMSG
git-commit-prefixer lint --range origin/main..HEAD
git-commit-prefixer lint --last 5
```

---

## 📋 Changelog & Diagnostics

```bash
# Generate a grouped Markdown changelog since the last tag (or for a custom range)
git-commit-prefixer changelog
git-commit-prefixer changelog v1.0.0..HEAD --title "v2.1.0"

# Verify Zsh/Git environment, config syntax, project file, and hooks
git-commit-prefixer doctor
```

---

## 🖊️ Usage

```bash
gcmp [options] <type[(scope)][!]> <message> [-- <git-commit-args...>]
git prefix [options] <type[(scope)][!]> <message> [-- <git-commit-args...>]
git-commit-prefixer [options] <type[(scope)][!]> <message> [-- <git-commit-args...>]
gcmp [-i | --interactive]

# With GIT_COMMIT_PREFIXER_TYPE_ALIASES=true:
gfeat "add dark mode"
gfix -s auth "handle expired token"
```

### Options

| Flag | Description |
|------|-------------|
| `-h, --help` | Show help message |
| `-V, --version` | Show version number |
| `-l, --list` | List available commit types with active prefix preview |
| `-i, --interactive` | Prompt interactively (checks staged files, confirms `[Y/n/e]`) |
| `-n, --dry-run` | Preview the generated commit without committing |
| `--preset <name>` | Apply a preset (`brackets` \| `conventional` \| `gitmoji` \| `minimal` \| `labels`) |
| `-s, --scope <scope>` | Add an optional scope (alternative to `type(scope)`) |
| `-b, --breaking` | Mark as a breaking change `!` (alternative to `type!`) |
| `--breaking-desc <text>` | Add `BREAKING CHANGE: <text>` footer (implies `--breaking`) |
| `--closes <ref>` | Add `Closes #<ref>` footer (repeatable) |
| `--footer <text>` | Add any custom commit footer trailer (repeatable) |
| `--ticket <id>` | Attach a ticket ID (overrides branch detection) |
| `--no-ticket` | Disable automatic branch ticket detection for this commit |
| `-e, --edit` | Open `$EDITOR` with the generated prefix prefilled |
| `--style <style>` | Override prefix style (`brackets` \| `labels` \| `conventional`) |
| `--theme <theme>` | Override icon theme (`classic` \| `minimal` \| `none`) |
| `--format <template>` | Override subject template (`{icon}`, `{prefix}`, `{message}`, `{ticket}`) |
| `--icons` / `--no-icons` | Enable or disable icons for this commit |
| `--body <text>` | Add a commit body paragraph (repeatable) |
| `-a`, `--amend`, `--no-verify`, `--signoff`, `-S`, `-v` | Common `git commit` flags |
| `-- <args...>` | Forward any additional arguments directly to `git commit` |

---

## 🎨 Styles & Icon Themes

| Type | Classic | Minimal | Brackets | Labels | Conventional |
|------|---------|---------|----------|--------|--------------|
| `feat` | ✨ | ✦ | `[feat]:` | `Feature:` | `feat:` |
| `fix` | 🐛 | ✖ | `[fix]:` | `Fix:` | `fix:` |
| `build` | 🏗️ | ▲ | `[build]:` | `Build:` | `build:` |
| `chore` | 🧹 | • | `[chore]:` | `Chore:` | `chore:` |
| `ci` | ⚙️ | ⚙ | `[ci]:` | `CI:` | `ci:` |
| `docs` | 📝 | ✎ | `[docs]:` | `Docs:` | `docs:` |
| `style` | 🎨 | ■ | `[style]:` | `Style:` | `style:` |
| `refactor` | ♻️ | ↻ | `[refactor]:` | `Refactor:` | `refactor:` |
| `perf` | ⚡ | ➠ | `[perf]:` | `Performance:` | `perf:` |
| `test` | ✅ | ✓ | `[test]:` | `Test:` | `test:` |
| `revert` | ⏪ | ↶ | `[revert]:` | `Revert:` | `revert:` |

---

## 🧪 Testing

Run the automated test suite locally:

```bash
zsh tests/run_tests.zsh
```

---

## 📜 License
GNU General Public License v3.0 — See [LICENSE](LICENSE) for details.
