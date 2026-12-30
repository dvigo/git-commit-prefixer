# git-commit-prefixer - Zsh plugin to add commit prefixes with optional icons
# Copyright (C) 2025 David Vigo
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program. If not, see <https://www.gnu.org/licenses/>.

# Isolate Zsh options while sourcing without affecting the caller's shell
emulate -L zsh

typeset -g _GCP_VERSION="2.1.0"

# Resolve plugin directory safely regardless of how the plugin is sourced
typeset -g _GCP_PLUGIN_DIR="${0:A:h}"
typeset -g _GCP_DEFAULT_CONFIG="${_GCP_PLUGIN_DIR}/icons.conf"
typeset -gA _GCP_LOADED_LIBS=()

# Preserve environment overrides set before sourcing the plugin
typeset -g _gcp_had_env_icons=${+GIT_COMMIT_PREFIXER_USE_ICONS}
typeset -g _gcp_had_env_style=${+GIT_COMMIT_PREFIXER_PREFIX_STYLE}
typeset -g _gcp_had_env_theme=${+GIT_COMMIT_PREFIXER_ICON_STYLE}
typeset -g _gcp_had_env_format=${+GIT_COMMIT_PREFIXER_FORMAT}
typeset -g _gcp_had_env_ticket_pat=${+GIT_COMMIT_PREFIXER_TICKET_PATTERN}
typeset -g _gcp_had_env_ticket_pos=${+GIT_COMMIT_PREFIXER_TICKET_POSITION}
typeset -g _gcp_had_env_max_len=${+GIT_COMMIT_PREFIXER_MAX_LENGTH}
typeset -g _gcp_had_env_type_aliases=${+GIT_COMMIT_PREFIXER_TYPE_ALIASES}

typeset -g _gcp_env_icons="${GIT_COMMIT_PREFIXER_USE_ICONS:-}"
typeset -g _gcp_env_style="${GIT_COMMIT_PREFIXER_PREFIX_STYLE:-}"
typeset -g _gcp_env_theme="${GIT_COMMIT_PREFIXER_ICON_STYLE:-}"
typeset -g _gcp_env_format="${GIT_COMMIT_PREFIXER_FORMAT:-}"
typeset -g _gcp_env_ticket_pat="${GIT_COMMIT_PREFIXER_TICKET_PATTERN:-}"
typeset -g _gcp_env_ticket_pos="${GIT_COMMIT_PREFIXER_TICKET_POSITION:-}"
typeset -g _gcp_env_max_len="${GIT_COMMIT_PREFIXER_MAX_LENGTH:-}"
typeset -g _gcp_env_type_aliases="${GIT_COMMIT_PREFIXER_TYPE_ALIASES:-}"

# Load built-in defaults and tables
if [[ -r "$_GCP_DEFAULT_CONFIG" ]]; then
  source "$_GCP_DEFAULT_CONFIG"
else
  print -u2 "git-commit-prefixer: configuration file not found: $_GCP_DEFAULT_CONFIG"
  return 1
fi

# Lazy-load an internal plugin module from lib/<name>.zsh
_gcp_load_lib() {
  emulate -L zsh
  local mod="$1"
  [[ -n "${_GCP_LOADED_LIBS[$mod]:-}" ]] && return 0
  local file="${_GCP_PLUGIN_DIR}/lib/${mod}.zsh"
  if [[ -r "$file" ]]; then
    source "$file" || return 1
    _GCP_LOADED_LIBS[$mod]=1
  else
    print -u2 "git-commit-prefixer: missing module '$file'"
    return 1
  fi
}

# Register or override a custom commit type.
# Usage:
#   git-commit-prefixer-add-type <name> <classic_icon> <minimal_icon> <brackets> <labels> <conventional> [description]
git-commit-prefixer-add-type() {
  emulate -L zsh

  if (( $# < 6 )); then
    print -u2 "Usage: git-commit-prefixer-add-type <name> <classic_icon> <minimal_icon> <brackets> <labels> <conventional> [description]"
    return 1
  fi

  local name="$1"
  if [[ ! "$name" =~ '^[a-zA-Z0-9_-]+$' ]]; then
    print -u2 "git-commit-prefixer: invalid type name '$name' (allowed: letters, digits, '-' and '_')"
    return 1
  fi

  if (( ${_GCP_TYPES[(Ie)$name]} == 0 )); then
    _GCP_TYPES+=("$name")
  fi

  _GCP_ICONS_CLASSIC[$name]="$2"
  _GCP_ICONS_MINIMAL[$name]="$3"
  _GCP_PREFIX_BRACKETS[$name]="$4"
  _GCP_PREFIX_LABELS[$name]="$5"
  _GCP_PREFIX_CONVENTIONAL[$name]="$6"
  _GCP_DESCRIPTIONS[$name]="${7:-Custom commit type}"

  if [[ "${GIT_COMMIT_PREFIXER_TYPE_ALIASES:-false}" == true ]]; then
    local type_alias="g${name}"
    if (( ! $+aliases[$type_alias] && ! $+commands[$type_alias] && ! $+functions[$type_alias] )); then
      alias "${type_alias}=git-commit-prefixer ${name}"
    fi
  fi
}

# Resolve path to user configuration file (XDG compliant)
_gcp_user_config_file() {
  emulate -L zsh
  if [[ -n "${GIT_COMMIT_PREFIXER_CONFIG_FILE:-}" ]]; then
    REPLY="$GIT_COMMIT_PREFIXER_CONFIG_FILE"
  else
    REPLY="${XDG_CONFIG_HOME:-$HOME/.config}/git-commit-prefixer/config.zsh"
  fi
}

# Load user configuration if present (after git-commit-prefixer-add-type is available)
_gcp_load_user_config() {
  emulate -L zsh
  local REPLY
  _gcp_user_config_file
  if [[ -r "$REPLY" ]]; then
    source "$REPLY"
  fi
}

_gcp_load_user_config

# Re-apply explicit environment overrides set before plugin load
(( _gcp_had_env_icons ))      && GIT_COMMIT_PREFIXER_USE_ICONS="$_gcp_env_icons"
(( _gcp_had_env_style ))      && GIT_COMMIT_PREFIXER_PREFIX_STYLE="$_gcp_env_style"
(( _gcp_had_env_theme ))      && GIT_COMMIT_PREFIXER_ICON_STYLE="$_gcp_env_theme"
(( _gcp_had_env_format ))     && GIT_COMMIT_PREFIXER_FORMAT="$_gcp_env_format"
(( _gcp_had_env_ticket_pat )) && GIT_COMMIT_PREFIXER_TICKET_PATTERN="$_gcp_env_ticket_pat"
(( _gcp_had_env_ticket_pos )) && GIT_COMMIT_PREFIXER_TICKET_POSITION="$_gcp_env_ticket_pos"
(( _gcp_had_env_max_len ))    && GIT_COMMIT_PREFIXER_MAX_LENGTH="$_gcp_env_max_len"
(( _gcp_had_env_type_aliases )) && GIT_COMMIT_PREFIXER_TYPE_ALIASES="$_gcp_env_type_aliases"

unset _gcp_had_env_icons _gcp_had_env_style _gcp_had_env_theme \
      _gcp_had_env_format _gcp_had_env_ticket_pat _gcp_had_env_ticket_pos _gcp_had_env_max_len \
      _gcp_had_env_type_aliases \
      _gcp_env_icons _gcp_env_style _gcp_env_theme \
      _gcp_env_format _gcp_env_ticket_pat _gcp_env_ticket_pos _gcp_env_max_len \
      _gcp_env_type_aliases

# Validation helpers
_gcp_validate_style() {
  emulate -L zsh
  case "$1" in
    brackets|labels|conventional) return 0 ;;
    *)
      print -u2 "git-commit-prefixer: invalid style '$1' (expected: brackets, labels, or conventional)"
      return 1
      ;;
  esac
}

_gcp_validate_theme() {
  emulate -L zsh
  case "$1" in
    classic|minimal|none) return 0 ;;
    *)
      print -u2 "git-commit-prefixer: invalid icon theme '$1' (expected: classic, minimal, or none)"
      return 1
      ;;
  esac
}

_gcp_validate_bool() {
  emulate -L zsh
  case "$1" in
    true|false) return 0 ;;
    *)
      print -u2 "git-commit-prefixer: invalid boolean '$1' (expected: true or false)"
      return 1
      ;;
  esac
}

_gcp_validate_ticket_position() {
  emulate -L zsh
  case "$1" in
    footer|scope|subject) return 0 ;;
    *)
      print -u2 "git-commit-prefixer: invalid ticket position '$1' (expected: footer, scope, or subject)"
      return 1
      ;;
  esac
}

_gcp_validate_max_length() {
  emulate -L zsh
  if [[ "$1" =~ '^[0-9]+$' ]]; then
    return 0
  fi
  print -u2 "git-commit-prefixer: invalid max length '$1' (expected a non-negative integer)"
  return 1
}

# Apply a named preset into caller's local use_icons, prefix_style, icon_style, subject_format
_gcp_apply_preset() {
  emulate -L zsh
  case "$1" in
    brackets)
      use_icons="true"
      prefix_style="brackets"
      icon_style="classic"
      subject_format='{icon} {prefix} {message}'
      ;;
    conventional)
      use_icons="false"
      prefix_style="conventional"
      icon_style="none"
      subject_format='{icon} {prefix} {message}'
      ;;
    gitmoji)
      use_icons="true"
      prefix_style="conventional"
      icon_style="classic"
      subject_format='{icon} {prefix} {message}'
      ;;
    minimal)
      use_icons="true"
      prefix_style="conventional"
      icon_style="minimal"
      subject_format='{icon} {prefix} {message}'
      ;;
    labels)
      use_icons="true"
      prefix_style="labels"
      icon_style="classic"
      subject_format='{icon} {prefix} {message}'
      ;;
    *)
      print -u2 "git-commit-prefixer: unknown preset '$1' (expected: brackets, conventional, gitmoji, minimal, or labels)"
      return 1
      ;;
  esac
}

# Escape POSIX ERE metacharacters into REPLY
_gcp_escape_ere() {
  emulate -L zsh
  local s="$1"
  local out="" ch
  local -i i
  for (( i = 1; i <= ${#s}; i++ )); do
    ch="${s[i]}"
    case "$ch" in
      \\|\.|\[|\]|\*|\+|\?|\^|\$|\(|\)|\{|\}|\|) out+="\\${ch}" ;;
      *) out+="$ch" ;;
    esac
  done
  REPLY="$out"
}

# Safely parse a per-project .git-commit-prefixer file (KEY=VALUE only, no eval/source).
# Mutates caller's local config variables.
_gcp_load_project_config() {
  emulate -L zsh
  local repo_root
  repo_root=$(command git rev-parse --show-toplevel 2>/dev/null) || return 0
  local cfg="${repo_root}/.git-commit-prefixer"
  [[ -f "$cfg" && -r "$cfg" ]] || return 0

  project_config_path="$cfg"

  local line key val type_name s
  local -a parts raw_scopes
  while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line#"${line%%[![:space:]]*}"}"
    line="${line%"${line##*[![:space:]]}"}"
    [[ -z "$line" || "$line" == \#* ]] && continue
    [[ "$line" != *=* ]] && continue

    key="${line%%=*}"
    val="${line#*=}"
    key="${key%"${key##*[![:space:]]}"}"
    val="${val#"${val%%[![:space:]]*}"}"

    # Strip matching surrounding quotes
    if [[ ( "$val" == \"*\" && ${#val} -ge 2 ) || ( "$val" == \'*\' && ${#val} -ge 2 ) ]]; then
      val="${val:1:-1}"
    fi

    case "$key" in
      USE_ICONS|GIT_COMMIT_PREFIXER_USE_ICONS)
        [[ "$val" == "true" || "$val" == "false" ]] && use_icons="$val"
        ;;
      PREFIX_STYLE|GIT_COMMIT_PREFIXER_PREFIX_STYLE)
        [[ "$val" == "brackets" || "$val" == "labels" || "$val" == "conventional" ]] && prefix_style="$val"
        ;;
      ICON_STYLE|GIT_COMMIT_PREFIXER_ICON_STYLE)
        [[ "$val" == "classic" || "$val" == "minimal" || "$val" == "none" ]] && icon_style="$val"
        ;;
      FORMAT|GIT_COMMIT_PREFIXER_FORMAT)
        [[ -n "$val" ]] && subject_format="$val"
        ;;
      TICKET_PATTERN|GIT_COMMIT_PREFIXER_TICKET_PATTERN)
        ticket_pattern="$val"
        ;;
      TICKET_POSITION|GIT_COMMIT_PREFIXER_TICKET_POSITION)
        [[ "$val" == "footer" || "$val" == "scope" || "$val" == "subject" ]] && ticket_position="$val"
        ;;
      MAX_LENGTH|GIT_COMMIT_PREFIXER_MAX_LENGTH)
        [[ "$val" =~ '^[0-9]+$' ]] && max_length="$val"
        ;;
      SCOPES)
        raw_scopes=("${(@s:,:)val}")
        for s in "${raw_scopes[@]}"; do
          s="${s#"${s%%[![:space:]]*}"}"
          s="${s%"${s##*[![:space:]]}"}"
          [[ -n "$s" ]] && (( ${project_scopes[(Ie)$s]} == 0 )) && project_scopes+=("$s")
        done
        ;;
      TYPE:*)
        type_name="${key#TYPE:}"
        if [[ "$type_name" =~ '^[a-zA-Z0-9_-]+$' ]]; then
          parts=("${(@s:|:)val}")
          if (( ${#parts} >= 5 )); then
            (( ${types[(Ie)$type_name]} == 0 )) && types+=("$type_name")
            icons_classic[$type_name]="${parts[1]}"
            icons_minimal[$type_name]="${parts[2]}"
            prefix_brackets[$type_name]="${parts[3]}"
            prefix_labels[$type_name]="${parts[4]}"
            prefix_conventional[$type_name]="${parts[5]}"
            descriptions[$type_name]="${parts[6]:-Project commit type}"
          fi
        fi
        ;;
    esac
  done < "$cfg"
}

# Initialize local config & type tables in caller scope
_gcp_init_local_state() {
  use_icons="${GIT_COMMIT_PREFIXER_USE_ICONS:-true}"
  prefix_style="${GIT_COMMIT_PREFIXER_PREFIX_STYLE:-brackets}"
  icon_style="${GIT_COMMIT_PREFIXER_ICON_STYLE:-classic}"
  subject_format="${GIT_COMMIT_PREFIXER_FORMAT:-}"
  [[ -z "$subject_format" ]] && subject_format='{icon} {prefix} {message}'
  ticket_pattern="${GIT_COMMIT_PREFIXER_TICKET_PATTERN:-}"
  ticket_position="${GIT_COMMIT_PREFIXER_TICKET_POSITION:-footer}"
  max_length="${GIT_COMMIT_PREFIXER_MAX_LENGTH:-72}"
  project_config_path=""
  project_scopes=()

  types=("${_GCP_TYPES[@]}")
  icons_classic=("${(@kv)_GCP_ICONS_CLASSIC}")
  icons_minimal=("${(@kv)_GCP_ICONS_MINIMAL}")
  prefix_brackets=("${(@kv)_GCP_PREFIX_BRACKETS}")
  prefix_labels=("${(@kv)_GCP_PREFIX_LABELS}")
  prefix_conventional=("${(@kv)_GCP_PREFIX_CONVENTIONAL}")
  descriptions=("${(@kv)_GCP_DESCRIPTIONS}")

  _gcp_load_project_config
}

# Extract a ticket ID from the current Git branch using a POSIX ERE pattern into REPLY
_gcp_detect_ticket() {
  emulate -L zsh
  local pattern="$1"
  REPLY=""
  [[ -z "$pattern" ]] && return 0

  local branch
  branch=$(command git symbolic-ref --short HEAD 2>/dev/null) || return 0
  [[ -z "$branch" ]] && return 0

  local MATCH="" MBEGIN=0 MEND=0
  local -a match mbegin mend
  if [[ "$branch" =~ "$pattern" ]]; then
    if (( ${#match} > 0 )) && [[ -n "${match[1]:-}" ]]; then
      REPLY="${match[1]}"
    else
      REPLY="$MATCH"
    fi
  fi
}

# Resolve icon and formatted prefix parts into caller's variables `out_icon` and `out_prefix`
_gcp_resolve_parts() {
  emulate -L zsh
  local type="$1"
  local scope="$2"
  local breaking="$3"
  local use_icons="$4"
  local prefix_style="$5"
  local icon_style="$6"

  local raw_prefix=""
  case "$prefix_style" in
    brackets)     raw_prefix="${prefix_brackets[$type]:-}" ;;
    labels)       raw_prefix="${prefix_labels[$type]:-}" ;;
    conventional) raw_prefix="${prefix_conventional[$type]:-}" ;;
    *)
      print -u2 "git-commit-prefixer: invalid style '$prefix_style'"
      return 1
      ;;
  esac

  if [[ -z "$raw_prefix" ]]; then
    print -u2 "git-commit-prefixer: unknown commit type '$type'"
    print -u2 "Run 'git-commit-prefixer --list' to see available types."
    return 1
  fi

  local base="${raw_prefix%:}"
  local has_colon=false
  [[ "$raw_prefix" == *: ]] && has_colon=true

  [[ -n "$scope" ]] && base="${base}(${scope})"
  [[ "$breaking" == true ]] && base="${base}!"

  out_prefix="$base"
  [[ "$has_colon" == true ]] && out_prefix="${base}:"

  out_icon=""
  if [[ "$use_icons" == true && "$icon_style" != "none" ]]; then
    case "$icon_style" in
      classic) out_icon="${icons_classic[$type]:-}" ;;
      minimal) out_icon="${icons_minimal[$type]:-}" ;;
    esac
  fi
}

# Render subject line using template `{icon}`, `{prefix}`, `{message}`, `{ticket}` into REPLY.
_gcp_render_template() {
  emulate -L zsh
  local tmpl="$1"
  local icon="$2"
  local prefix="$3"
  local message="$4"
  local ticket="$5"
  local keep_trailing_space="${6:-false}"

  local sentinel=$'\x1f'
  local rendered="$tmpl"
  rendered="${rendered//\{icon\}/$icon}"
  rendered="${rendered//\{prefix\}/$prefix}"
  rendered="${rendered//\{ticket\}/$ticket}"
  rendered="${rendered//\{message\}/$sentinel}"

  while [[ "$rendered" == *"  "* ]]; do
    rendered="${rendered//  / }"
  done
  rendered="${rendered# }"

  if [[ -n "$message" ]]; then
    rendered="${rendered//$sentinel/$message}"
    rendered="${rendered% }"
  else
    rendered="${rendered//$sentinel/}"
    if [[ "$keep_trailing_space" != true ]]; then
      rendered="${rendered% }"
    fi
  fi

  REPLY="$rendered"
}

# Build preview prefix (without message) into REPLY
_gcp_format_prefix() {
  emulate -L zsh
  local out_icon="" out_prefix=""
  _gcp_resolve_parts "$1" "$2" "$3" "$4" "$5" "$6" || return 1
  local tmpl="${7:-}"
  [[ -z "$tmpl" ]] && tmpl='{icon} {prefix} {message}'
  _gcp_render_template "$tmpl" "$out_icon" "$out_prefix" "" "" "false"
}

# Print usage information
_gcp_print_help() {
  emulate -L zsh
  cat <<EOF
git-commit-prefixer v${_GCP_VERSION}

Usage:
  git-commit-prefixer [options] <type[(scope)][!]> <message> [-- <git-commit-args...>]
  git-commit-prefixer [options] -e <type[(scope)][!]> [-- <git-commit-args...>]
  git-commit-prefixer [-i | --interactive]
  git-commit-prefixer config <wizard|show|preset|style|theme|icons|format|ticket-pattern|ticket-position|max-length|reset> [value]
  git-commit-prefixer lint [options] [<message> | --file <path> | --range <rev> | --last <n>]
  git-commit-prefixer hook <install|uninstall|status> [--type prepare-commit-msg|commit-msg|both] [--force]
  git-commit-prefixer init [--force]
  git-commit-prefixer changelog [range] [--since <ref>] [--title <text>] [--include-other]
  git-commit-prefixer doctor

Options:
  -h, --help                Show this help message
  -V, --version             Show version number
  -l, --list                List available commit types with active prefix preview
  -i, --interactive         Prompt interactively for type, scope, and message
  -n, --dry-run             Print the generated commit without committing
  --preset <name>           Apply a preset (brackets | conventional | gitmoji | minimal | labels)
  -s, --scope <scope>       Add an optional commit scope (e.g. auth, api)
  -b, --breaking            Mark commit as a breaking change (!)
  --breaking-desc <text>    Add BREAKING CHANGE footer (implies --breaking)
  --closes <ref>            Add Closes footer (e.g. 42 -> 'Closes #42', repeatable)
  --footer <text>           Add a custom commit footer trailer (repeatable)
  --ticket <id>             Attach a ticket ID (overrides branch detection)
  --no-ticket               Disable automatic branch ticket detection for this commit
  -e, --edit                Open \$EDITOR with the generated prefix prefilled
  --style <style>           Override prefix style (brackets | labels | conventional)
  --theme <theme>           Override icon theme (classic | minimal | none)
  --format <template>       Override subject format (e.g. '{prefix} {icon} {message}')
  --icons / --no-icons      Enable or disable icons for this commit
  --body <text>             Add a commit body paragraph (repeatable)
  -a, --all                 Stage modified/deleted files (passed to git commit)
  --amend                   Amend previous commit (passed to git commit)
  --no-verify               Bypass git hooks (passed to git commit)
  --signoff                 Add Signed-off-by trailer (passed to git commit)
  -S, --gpg-sign            GPG-sign commit (passed to git commit)
  -v, --verbose             Show unified diff in editor (passed to git commit)
  --                        Forward all following arguments directly to git commit

Examples:
  git-commit-prefixer feat "add dark mode toggle"
  git-commit-prefixer --preset conventional "feat(auth)!" "switch to OAuth2" --closes 42
  git-commit-prefixer init
  git-commit-prefixer lint --range origin/main..HEAD
  git-commit-prefixer changelog
  git-commit-prefixer doctor
EOF
}

# Print available commit types using caller's local config
_gcp_print_list() {
  emulate -L zsh
  local use_icons="$1"
  local prefix_style="$2"
  local icon_style="$3"
  local subject_format="$4"
  local t REPLY
  printf "%-12s %-20s %s\n" "TYPE" "PREVIEW" "DESCRIPTION"
  printf "%-12s %-20s %s\n" "----" "-------" "-----------"
  for t in "${types[@]}"; do
    _gcp_format_prefix "$t" "" "false" "$use_icons" "$prefix_style" "$icon_style" "$subject_format" || continue
    printf "%-12s %-20s %s\n" "$t" "$REPLY" "${descriptions[$t]:-}"
  done
}

# Read a line from the user (uses vared on interactive TTY, falls back to read when piped)
_gcp_prompt() {
  emulate -L zsh
  local prompt_text="$1"
  REPLY=""
  if [[ -t 0 && -t 1 ]]; then
    vared -p "$prompt_text" -c REPLY
  else
    print -n -u2 -- "$prompt_text"
    IFS= read -r REPLY
  fi
}

# Interactive type/scope/breaking selection (sets caller's raw_type, scope, breaking)
_gcp_select_prefix_interactive() {
  emulate -L zsh
  local use_icons="$1"
  local prefix_style="$2"
  local icon_style="$3"
  local subject_format="$4"

  local chosen=""
  local t REPLY
  if (( $+commands[fzf] )) && [[ -t 0 && -t 1 ]]; then
    local -a fzf_items=()
    for t in "${types[@]}"; do
      _gcp_format_prefix "$t" "" "false" "$use_icons" "$prefix_style" "$icon_style" "$subject_format" || continue
      fzf_items+=("$(printf "%-12s  %-18s  %s" "$t" "$REPLY" "${descriptions[$t]:-}")")
    done
    local selection
    selection=$(print -r -l -- "${fzf_items[@]}" | command fzf --prompt="Commit type > " --height=40% --reverse) || return 1
    chosen="${selection%%[[:space:]]*}"
  else
    local -i idx=1
    for t in "${types[@]}"; do
      _gcp_format_prefix "$t" "" "false" "$use_icons" "$prefix_style" "$icon_style" "$subject_format" || continue
      printf " %2d) %-10s %-18s %s\n" "$idx" "$t" "$REPLY" "${descriptions[$t]:-}" >&2
      (( idx++ ))
    done
    local selection=""
    while true; do
      _gcp_prompt "Select commit type (number or name): " || return 1
      selection="$REPLY"
      if [[ "$selection" =~ '^[0-9]+$' ]] && (( selection >= 1 && selection <= ${#types} )); then
        chosen="${types[$selection]}"
        break
      elif (( ${types[(Ie)$selection]} > 0 )); then
        chosen="$selection"
        break
      fi
      [[ ! -t 0 ]] && return 1
      print -u2 "Invalid selection. Enter a number (1-${#types}) or type name."
    done
  fi

  [[ -z "$chosen" ]] && return 1
  raw_type="$chosen"

  if [[ -z "$scope" ]]; then
    local scope_prompt="Scope (optional, Enter to skip): "
    if (( ${#project_scopes} > 0 )); then
      scope_prompt="Scope [${(j:,:)project_scopes}] (optional, Enter to skip): "
    fi
    _gcp_prompt "$scope_prompt" || return 1
    scope="$REPLY"
  fi

  if [[ "$breaking" != true ]]; then
    _gcp_prompt "Breaking change? [y/N]: " || return 1
    if [[ "$REPLY" == [yY]* ]]; then
      breaking=true
    fi
  fi
  return 0
}

# Interactive prompt for full commit flow.
_gcp_run_interactive() {
  emulate -L zsh
  local use_icons="$1"
  local prefix_style="$2"
  local icon_style="$3"
  local subject_format="$4"

  # Check for staged changes before making the user fill out the commit form
  if [[ "$dry_run" != true ]] && (( ${git_args[(Ie)-a]} == 0 && ${git_args[(Ie)--amend]} == 0 )); then
    if command git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
      if command git diff --cached --quiet 2>/dev/null; then
        print -u2 "git-commit-prefixer: no staged changes found."
        local REPLY=""
        _gcp_prompt "Action: [a] stage all (-a), [p] git add -p, [c] continue anyway, [q] abort: " || return 1
        case "$REPLY" in
          a|A) git_args+=(-a) ;;
          p|P) command git add -p || return 1 ;;
          c|C) ;;
          *)
            print -u2 "Aborted."
            return 1
            ;;
        esac
      fi
    fi
  fi

  _gcp_select_prefix_interactive "$use_icons" "$prefix_style" "$icon_style" "$subject_format" || return 1

  local REPLY=""
  if [[ "$breaking" == true ]]; then
    _gcp_prompt "Breaking change description (optional, Enter to skip): " || return 1
    if [[ -n "$REPLY" ]]; then
      footers+=("BREAKING CHANGE: $REPLY")
    fi
  fi

  if [[ -z "$msg" && "$edit_mode" != true ]]; then
    _gcp_prompt "Commit message (leave empty to open editor): " || return 1
    if [[ -z "$REPLY" ]]; then
      edit_mode=true
    else
      msg="$REPLY"
    fi
  fi

  if [[ "$edit_mode" != true ]]; then
    _gcp_prompt "Commit body (optional, Enter to skip): " || return 1
    if [[ -n "$REPLY" ]]; then
      body_paragraphs+=("$REPLY")
    fi

    _gcp_prompt "Closes issue (e.g. 42, optional, Enter to skip): " || return 1
    if [[ -n "$REPLY" ]]; then
      if [[ "$REPLY" =~ '^[0-9]+$' ]]; then
        footers+=("Closes #${REPLY}")
      else
        footers+=("Closes ${REPLY}")
      fi
    fi
  fi
}

# Main command
git-commit-prefixer() {
  emulate -L zsh

  # Dispatch subcommands to lazy-loaded modules
  case "${1:-}" in
    config)
      shift
      _gcp_load_lib config || return 1
      _gcp_cmd_config "$@"
      return $?
      ;;
    lint)
      shift
      _gcp_load_lib lint || return 1
      _gcp_cmd_lint "$@"
      return $?
      ;;
    hook)
      shift
      _gcp_load_lib hook || return 1
      _gcp_cmd_hook "$@"
      return $?
      ;;
    init)
      shift
      _gcp_load_lib extras || return 1
      _gcp_cmd_init "$@"
      return $?
      ;;
    changelog)
      shift
      _gcp_load_lib extras || return 1
      _gcp_cmd_changelog "$@"
      return $?
      ;;
    doctor)
      shift
      _gcp_load_lib extras || return 1
      _gcp_cmd_doctor "$@"
      return $?
      ;;
    --prepare-commit-msg)
      shift
      _gcp_load_lib hook || return 1
      _gcp_prepare_commit_msg "$@"
      return $?
      ;;
  esac

  # Local working copies of configuration and type tables
  local use_icons prefix_style icon_style subject_format ticket_pattern ticket_position max_length project_config_path
  local -a types project_scopes
  local -A icons_classic icons_minimal prefix_brackets prefix_labels prefix_conventional descriptions
  _gcp_init_local_state

  local list_only=false
  local dry_run=false
  local interactive=false
  local used_interactive=false
  local print_prefix_interactive=false
  local edit_mode=false
  local breaking=false
  local no_ticket=false
  local scope=""
  local ticket=""
  local raw_type=""
  local msg=""
  local -a msg_parts=()
  local -a git_args=()
  local -a body_paragraphs=()
  local -a footers=()
  local cref=""

  # Unified single-pass option & positional parser
  while (( $# > 0 )); do
    case "$1" in
      -h|--help)
        _gcp_print_help
        return 0
        ;;
      -V|--version)
        print "git-commit-prefixer ${_GCP_VERSION}"
        return 0
        ;;
      -l|--list)
        list_only=true
        shift
        ;;
      -n|--dry-run)
        dry_run=true
        shift
        ;;
      -i|--interactive)
        interactive=true
        shift
        ;;
      --print-prefix-interactive)
        print_prefix_interactive=true
        shift
        ;;
      --preset)
        if (( $# < 2 )); then
          print -u2 "git-commit-prefixer: option '$1' requires a value"
          return 1
        fi
        _gcp_apply_preset "$2" || return 1
        shift 2
        ;;
      --preset=*)
        _gcp_apply_preset "${1#--preset=}" || return 1
        shift
        ;;
      --icons)
        use_icons=true
        shift
        ;;
      --no-icons)
        use_icons=false
        shift
        ;;
      --style)
        if (( $# < 2 )); then
          print -u2 "git-commit-prefixer: option '$1' requires a value"
          return 1
        fi
        prefix_style="$2"
        shift 2
        ;;
      --style=*)
        prefix_style="${1#--style=}"
        shift
        ;;
      --theme)
        if (( $# < 2 )); then
          print -u2 "git-commit-prefixer: option '$1' requires a value"
          return 1
        fi
        icon_style="$2"
        shift 2
        ;;
      --theme=*)
        icon_style="${1#--theme=}"
        shift
        ;;
      --format)
        if (( $# < 2 )); then
          print -u2 "git-commit-prefixer: option '$1' requires a value"
          return 1
        fi
        subject_format="$2"
        shift 2
        ;;
      --format=*)
        subject_format="${1#--format=}"
        shift
        ;;
      -s|--scope)
        if (( $# < 2 )); then
          print -u2 "git-commit-prefixer: option '$1' requires a value"
          return 1
        fi
        scope="$2"
        shift 2
        ;;
      --scope=*)
        scope="${1#--scope=}"
        shift
        ;;
      -b|--breaking)
        breaking=true
        shift
        ;;
      --breaking-desc)
        if (( $# < 2 )); then
          print -u2 "git-commit-prefixer: option '$1' requires a value"
          return 1
        fi
        breaking=true
        footers+=("BREAKING CHANGE: $2")
        shift 2
        ;;
      --breaking-desc=*)
        breaking=true
        footers+=("BREAKING CHANGE: ${1#--breaking-desc=}")
        shift
        ;;
      --closes)
        if (( $# < 2 )); then
          print -u2 "git-commit-prefixer: option '$1' requires a value"
          return 1
        fi
        if [[ "$2" =~ '^[0-9]+$' ]]; then
          footers+=("Closes #$2")
        else
          footers+=("Closes $2")
        fi
        shift 2
        ;;
      --closes=*)
        cref="${1#--closes=}"
        if [[ "$cref" =~ '^[0-9]+$' ]]; then
          footers+=("Closes #${cref}")
        else
          footers+=("Closes ${cref}")
        fi
        shift
        ;;
      --footer)
        if (( $# < 2 )); then
          print -u2 "git-commit-prefixer: option '$1' requires a value"
          return 1
        fi
        footers+=("$2")
        shift 2
        ;;
      --footer=*)
        footers+=("${1#--footer=}")
        shift
        ;;
      --ticket)
        if (( $# < 2 )); then
          print -u2 "git-commit-prefixer: option '$1' requires a value"
          return 1
        fi
        ticket="$2"
        shift 2
        ;;
      --ticket=*)
        ticket="${1#--ticket=}"
        shift
        ;;
      --no-ticket)
        no_ticket=true
        shift
        ;;
      -e|--edit)
        edit_mode=true
        shift
        ;;
      -a|--all)
        git_args+=(-a)
        shift
        ;;
      --amend)
        git_args+=(--amend)
        shift
        ;;
      --no-verify)
        git_args+=(--no-verify)
        shift
        ;;
      --signoff)
        git_args+=(--signoff)
        shift
        ;;
      -S|--gpg-sign)
        git_args+=(-S)
        shift
        ;;
      -v|--verbose)
        git_args+=(-v)
        shift
        ;;
      --body)
        if (( $# < 2 )); then
          print -u2 "git-commit-prefixer: option '$1' requires a value"
          return 1
        fi
        body_paragraphs+=("$2")
        shift 2
        ;;
      --body=*)
        body_paragraphs+=("${1#--body=}")
        shift
        ;;
      --)
        shift
        git_args+=("$@")
        break
        ;;
      -*)
        if [[ -z "$raw_type" ]]; then
          print -u2 "git-commit-prefixer: unknown option '$1' (use '--' to pass extra flags to git commit)"
          return 1
        fi
        msg_parts+=("$1")
        shift
        ;;
      *)
        if [[ -z "$raw_type" ]]; then
          raw_type="$1"
        else
          msg_parts+=("$1")
        fi
        shift
        ;;
    esac
  done

  msg="${(j: :)msg_parts}"

  # Validate effective configuration
  _gcp_validate_bool "$use_icons" || return 1
  _gcp_validate_style "$prefix_style" || return 1
  _gcp_validate_theme "$icon_style" || return 1
  _gcp_validate_ticket_position "$ticket_position" || return 1
  _gcp_validate_max_length "$max_length" || return 1

  if [[ "$list_only" == true ]]; then
    _gcp_print_list "$use_icons" "$prefix_style" "$icon_style" "$subject_format"
    return 0
  fi

  # Standalone interactive prefix printer
  if [[ "$print_prefix_interactive" == true ]]; then
    _gcp_select_prefix_interactive "$use_icons" "$prefix_style" "$icon_style" "$subject_format" || return 1
    local REPLY=""
    _gcp_format_prefix "$raw_type" "$scope" "$breaking" "$use_icons" "$prefix_style" "$icon_style" "$subject_format" || return 1
    print -r -- "$REPLY"
    return 0
  fi

  # Launch interactive mode when requested or invoked with no arguments on a TTY
  if [[ "$interactive" == true || ( -z "$raw_type" && -t 0 && -t 1 ) ]]; then
    if [[ -z "$raw_type" ]]; then
      _gcp_run_interactive "$use_icons" "$prefix_style" "$icon_style" "$subject_format" || return 1
      used_interactive=true
    fi
  elif [[ -z "$raw_type" ]]; then
    print -u2 "Usage: git-commit-prefixer <type> \"message\""
    print -u2 "Example: git-commit-prefixer feat \"add login page\""
    print -u2 "Run 'git-commit-prefixer --help' for all options."
    return 1
  fi

  # Parse optional inline scope and breaking indicator: type(scope)!
  local type="$raw_type"
  local -a match mbegin mend
  if [[ "$raw_type" =~ '^([a-zA-Z0-9_-]+)(\(([^)]+)\))?(!)?$' ]]; then
    type="${match[1]}"
    if [[ -n "${match[3]}" && -z "$scope" ]]; then
      scope="${match[3]}"
    fi
    if [[ -n "${match[4]}" ]]; then
      breaking=true
    fi
  fi

  # Automatic ticket detection from current branch if enabled and not explicitly overridden
  local REPLY=""
  if [[ -z "$ticket" && "$no_ticket" != true && -n "$ticket_pattern" ]]; then
    _gcp_detect_ticket "$ticket_pattern"
    ticket="$REPLY"
  fi

  # Apply ticket placement
  local ticket_used=false
  if [[ -n "$ticket" ]]; then
    if [[ "$subject_format" == *"{ticket}"* ]]; then
      ticket_used=true
    elif [[ "$ticket_position" == "scope" && -z "$scope" ]]; then
      scope="$ticket"
      ticket_used=true
    fi
  fi

  local out_icon="" out_prefix=""
  _gcp_resolve_parts "$type" "$scope" "$breaking" "$use_icons" "$prefix_style" "$icon_style" || return 1

  if [[ -z "$msg" && "$edit_mode" != true ]]; then
    print -u2 "git-commit-prefixer: commit message is required."
    print -u2 "Provide a message or pass '-e' / '--edit' to open your editor."
    return 1
  fi

  local effective_msg="$msg"
  if [[ -n "$ticket" && "$ticket_used" != true && "$ticket_position" == "subject" && -n "$effective_msg" ]]; then
    effective_msg="${effective_msg} (${ticket})"
    ticket_used=true
  fi

  if [[ -n "$ticket" && "$ticket_used" != true ]]; then
    footers+=("Refs: ${ticket}")
    ticket_used=true
  fi

  _gcp_render_template "$subject_format" "$out_icon" "$out_prefix" "$effective_msg" "$ticket" "$edit_mode"
  local full_subject="$REPLY"

  # Non-blocking subject length warning
  if (( max_length > 0 && ${#full_subject} > max_length )); then
    print -u2 "git-commit-prefixer: warning: subject is ${#full_subject} characters (recommended max: ${max_length})"
  fi

  # Assemble commit paragraphs (body + footers)
  local -a extra_paragraphs=("${body_paragraphs[@]}")
  if (( ${#footers} > 0 )); then
    extra_paragraphs+=("${(pj:\n:)footers}")
  fi

  # Preview & confirmation prompt in interactive mode
  if [[ "$used_interactive" == true && "$dry_run" != true ]]; then
    print -u2 ""
    print -u2 "Preview (${#full_subject} chars):"
    print -u2 "  ${full_subject}"
    local p
    for p in "${extra_paragraphs[@]}"; do
      print -u2 ""
      print -u2 "  ${p//$'\n'/$'\n'  }"
    done
    print -u2 ""
    _gcp_prompt "Proceed? [Y/n/e(dit)]: " || return 1
    case "$REPLY" in
      n|N|no|NO)
        print -u2 "Aborted."
        return 1
        ;;
      e|E|edit)
        edit_mode=true
        ;;
    esac
  fi

  local -a cmd=(git commit)
  (( ${#git_args} > 0 )) && cmd+=("${git_args[@]}")
  [[ "$edit_mode" == true ]] && cmd+=(-e)
  cmd+=(-m "$full_subject")

  local paragraph
  for paragraph in "${extra_paragraphs[@]}"; do
    cmd+=(-m "$paragraph")
  done

  if [[ "$dry_run" == true ]]; then
    print -r -- "$full_subject"
    if (( ${#extra_paragraphs} > 0 )); then
      for paragraph in "${extra_paragraphs[@]}"; do
        print -r -- ""
        print -r -- "$paragraph"
      done
    fi
    if (( ${#git_args} > 0 )) || [[ "$edit_mode" == true ]]; then
      print -r -- "Command: ${(j: :)${(@q-)cmd}}"
    fi
    return 0
  fi

  command "${cmd[@]}"
}

# Optional ZLE widget (bind via GIT_COMMIT_PREFIXER_KEYBIND, e.g. export GIT_COMMIT_PREFIXER_KEYBIND='^G')
git-commit-prefixer-widget() {
  emulate -L zsh
  local chosen=""
  if (( $+commands[fzf] )); then
    local -a items=()
    local t icon desc
    local use_icons="${GIT_COMMIT_PREFIXER_USE_ICONS:-true}"
    local icon_style="${GIT_COMMIT_PREFIXER_ICON_STYLE:-classic}"
    for t in "${_GCP_TYPES[@]}"; do
      icon=""
      if [[ "$use_icons" == true && "$icon_style" != "none" ]]; then
        [[ "$icon_style" == "classic" ]] && icon="${_GCP_ICONS_CLASSIC[$t]:-}"
        [[ "$icon_style" == "minimal" ]] && icon="${_GCP_ICONS_MINIMAL[$t]:-}"
      fi
      desc="${_GCP_DESCRIPTIONS[$t]:-}"
      items+=("$(printf "%-12s  %-4s  %s" "$t" "$icon" "$desc")")
    done
    local selection
    selection=$(print -r -l -- "${items[@]}" | command fzf --prompt="Commit type > " --height=40% --reverse)
    chosen="${selection%%[[:space:]]*}"
  fi

  local cmd_name="${_GCP_ACTIVE_ALIAS:-git-commit-prefixer}"
  if [[ -n "$chosen" ]]; then
    LBUFFER="${cmd_name} ${chosen} \""
    RBUFFER="\""
  else
    LBUFFER="${cmd_name} "
    RBUFFER=""
  fi
  zle redisplay
}

if [[ -o interactive ]] && (( $+builtins[zle] )); then
  zle -N git-commit-prefixer-widget
  if [[ -n "${GIT_COMMIT_PREFIXER_KEYBIND:-}" ]]; then
    bindkey "$GIT_COMMIT_PREFIXER_KEYBIND" git-commit-prefixer-widget
  fi
fi

# Helper to register opt-in per-type aliases (gfeat, gfix, gdocs, ...) without clobbering existing commands
_gcp_register_type_aliases() {
  emulate -L zsh
  local t type_alias
  for t in "${_GCP_TYPES[@]}"; do
    type_alias="g${t}"
    if (( ! $+aliases[$type_alias] && ! $+commands[$type_alias] && ! $+functions[$type_alias] )); then
      alias "${type_alias}=git-commit-prefixer ${t}"
    fi
  done
}

# Register short alias: custom GIT_COMMIT_PREFIXER_ALIAS if set, otherwise safe default `gcmp`
# (disable default via GIT_COMMIT_PREFIXER_NO_DEFAULT_ALIAS=true)
typeset -g _GCP_ACTIVE_ALIAS=""
if [[ -n "${GIT_COMMIT_PREFIXER_ALIAS:-}" ]]; then
  alias "${GIT_COMMIT_PREFIXER_ALIAS}=git-commit-prefixer"
  _GCP_ACTIVE_ALIAS="$GIT_COMMIT_PREFIXER_ALIAS"
elif [[ "${GIT_COMMIT_PREFIXER_NO_DEFAULT_ALIAS:-false}" != true ]]; then
  if (( ! $+aliases[gcmp] && ! $+commands[gcmp] && ! $+functions[gcmp] )); then
    alias "gcmp=git-commit-prefixer"
    _GCP_ACTIVE_ALIAS="gcmp"
  fi
fi

# Register optional per-type aliases (gfeat, gfix, ...) when opted in
if [[ "${GIT_COMMIT_PREFIXER_TYPE_ALIASES:-false}" == true ]]; then
  _gcp_register_type_aliases
fi

# Expose completion directory in fpath and bin/ in PATH (for `git prefix` / `git commit-prefix`)
typeset -U fpath path
if [[ -d "${_GCP_PLUGIN_DIR}" && ${fpath[(Ie)${_GCP_PLUGIN_DIR}]} -eq 0 ]]; then
  fpath=("${_GCP_PLUGIN_DIR}" $fpath)
fi
if [[ -d "${_GCP_PLUGIN_DIR}/bin" && ${path[(Ie)${_GCP_PLUGIN_DIR}/bin]} -eq 0 ]]; then
  path+=("${_GCP_PLUGIN_DIR}/bin")
fi

# Register completions immediately if compinit has already run
if (( $+functions[compdef] )); then
  autoload -Uz _git-commit-prefixer _git-prefix _git-commit-prefix
  compdef _git-commit-prefixer git-commit-prefixer
  compdef _git-prefix git-prefix
  compdef _git-commit-prefix git-commit-prefix
  if [[ -n "${_GCP_ACTIVE_ALIAS:-}" ]]; then
    compdef _git-commit-prefixer "${_GCP_ACTIVE_ALIAS}"
  fi
fi
