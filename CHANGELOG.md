# Changelog

All notable changes to `git-commit-prefixer` are documented in this file.

## [2.1.0] - 2026-12-30

### Added
- **Default short shortcuts (`gcmp` & `git prefix`):** safe collision-free `gcmp` alias (disable with `GIT_COMMIT_PREFIXER_NO_DEFAULT_ALIAS=true` or override with `GIT_COMMIT_PREFIXER_ALIAS`) and `bin/git-prefix` + `_git-prefix` completion (`git prefix ...`).
- **Opt-in per-type aliases (`GIT_COMMIT_PREFIXER_TYPE_ALIASES=true` / `config type-aliases true`):** registers `gfeat`, `gfix`, `gdocs`, `gchore`, etc. (plus `g<custom>` for custom types) without clobbering existing commands.
- **Global setup wizard (`git-commit-prefixer config wizard`):** interactive first-time setup for presets/custom styles, max subject length, branch tickets, optional short alias, and optional ZLE keybinding persisted in `config.zsh`.
- **Expanded interactive commit wizard (`-i`):** optionally prompts for breaking change description (`BREAKING CHANGE: ...`), commit body, and `Closes #...` issue reference before preview & confirmation.
- **Presets (`config preset` & `--preset`):** switch style, icons, theme, and format in one command (`brackets`, `conventional`, `gitmoji`, `minimal`, `labels`).
- **Interactive repository wizard (`git-commit-prefixer init`):** creates `.git-commit-prefixer` interactively and optionally installs Git hooks.
- **Range & PR commit linting (`lint --range <rev>` & `lint --last <n>`):** validate multiple commits at once in CI or locally.
- **Changelog generator (`git-commit-prefixer changelog`):** builds a grouped Markdown changelog (including `Breaking Changes`) directly from Git history with zero external dependencies.
- **Diagnostics (`git-commit-prefixer doctor`):** verifies Zsh/Git versions, `fzf`, `fpath`, `bin/git-commit-prefix`, `config.zsh` syntax, `.git-commit-prefixer` keys, and Git hook status.
- **Native `git commit-prefix <TAB>` completion (`_git-commit-prefix`)** and **inline scope completion (`feat(<TAB>`)**.

### Changed
- Unified the duplicated option parser in `git-commit-prefixer.plugin.zsh` into a single pass and modularized subcommands (`config`, `lint`, `hook`, `init`, `changelog`, `doctor`) into lazy-loaded `lib/*.zsh` modules for faster Zsh startup.
- Enhanced `prepare-commit-msg` hook to also inject auto-detected branch tickets (`Refs: ...`, `scope`, or `subject`).

### Fixed
- Made the space before `{ticket}` optional in `lint` when a format template includes `{ticket}` and a commit omits a ticket.

## [2.0.0] - 2026-12-30

### Added
- **Conventional Commits style (`conventional`)** alongside `brackets` and `labels`, plus built-in `revert` type.
- **Scopes & breaking changes:** inline (`feat(auth)!`) and via flags (`-s`/`--scope`, `-b`/`--breaking`).
- **Conventional Commit footers:** `--breaking-desc`, `--closes`, and `--footer` (repeatable), plus `--body`.
- **Customizable subject format template (`GIT_COMMIT_PREFIXER_FORMAT` / `--format`)** supporting `{icon}`, `{prefix}`, `{message}`, and `{ticket}`.
- **Automatic branch ticket detection:** extract ticket IDs via regex (`GIT_COMMIT_PREFIXER_TICKET_PATTERN`) and place them in `footer`, `scope`, or `subject` (`--ticket` / `--no-ticket` overrides).
- **Subject length warning:** non-blocking warning when the subject exceeds `GIT_COMMIT_PREFIXER_MAX_LENGTH` (default `72`).
- **Git Hooks installer (`git-commit-prefixer hook install|uninstall|status`):** manages `prepare-commit-msg` (interactive prefixing for plain `git commit`) and `commit-msg` (automatic linting) safely without clobbering existing custom hooks.
- **Commit message linter (`git-commit-prefixer lint`):** validates commit messages (CLI, `--file`, or stdin) against active/project rules for hooks and CI.
- **Interactive mode (`-i` / `--interactive` or no args on TTY):** checks for staged changes before prompting, uses `fzf` with fallback to Zsh `select`, suggests project scopes, shows character count preview, and confirms `[Y/n/e]`.
- **Persistent XDG configuration CLI (`git-commit-prefixer config`):** manage settings without editing tracked plugin files.
- **Safe per-project `.git-commit-prefixer`:** parsed as `KEY=VALUE` (never `eval`/`source`), supporting style/theme/format/ticket overrides, `SCOPES`, and `TYPE:*` custom types.
- **Custom commit types helper:** `git-commit-prefixer-add-type`.
- **Smart Zsh completion (`_git-commit-prefixer`):** completes types (including project custom types), scopes (from `.git-commit-prefixer` and recent `git log`), options, `config`/`hook`/`lint` subcommands, and `git commit` flags after `--`.
- **Native Git subcommand (`bin/git-commit-prefix`):** usable as `git commit-prefix ...`.
- **Optional ZLE keybinding widget (`git-commit-prefixer-widget`):** opt-in via `GIT_COMMIT_PREFIXER_KEYBIND`.
- **CLI flags:** `-V`/`--version`, `-h`/`--help`, `-l`/`--list`, `-n`/`--dry-run`, `-e`/`--edit`, `--style`, `--theme`, `--icons`/`--no-icons`, and Git commit flag forwarding (`-a`, `--amend`, `--no-verify`, `--signoff`, `-S`, `-v`, `-- <args>`).
- **Automated test suite (`tests/run_tests.zsh`) and multi-OS GitHub Actions CI (`ubuntu-latest` + `macos-latest`).**

### Changed
- Namespaced all internal/public variables (`GIT_COMMIT_PREFIXER_*`, `_GCP_*`) and migrated to Zsh associative arrays (`typeset -gA`) with `emulate -L zsh` isolation.
- Updated `assets/commit-prefixer.svg` demo and `README.md` with installation instructions for Oh My Zsh, Zinit, Sheldon, Zap, Antigen, and manual setups.

### Fixed
- Fixed outdated usage message referencing `git-commit-icon`.
- Fixed `ICON_STYLE="none"` producing a leading space in commit messages.
- Added validation for unknown commit types and missing commit messages.

## [1.0.0] - 2025

### Added
- Initial release with `brackets` and `labels` styles, `classic` and `minimal` icon themes, and `icons.conf` configuration.
