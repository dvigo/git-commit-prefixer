# git-commit-prefixer module: init wizard, changelog generator, and doctor diagnostics

# Handle `git-commit-prefixer init [--force]`
_gcp_cmd_init() {
  emulate -L zsh
  local force=false

  while (( $# > 0 )); do
    case "$1" in
      -h|--help)
        print "Usage: git-commit-prefixer init [--force]"
        print ""
        print "Interactively creates a per-project .git-commit-prefixer file at the repository root"
        print "and optionally installs Git commit hooks."
        return 0
        ;;
      -f|--force)
        force=true
        shift
        ;;
      *)
        print -u2 "git-commit-prefixer init: unknown option '$1'"
        return 1
        ;;
    esac
  done

  local repo_root
  repo_root=$(command git rev-parse --show-toplevel 2>/dev/null) || {
    print -u2 "git-commit-prefixer init: not inside a Git repository"
    return 1
  }

  local cfg="${repo_root}/.git-commit-prefixer"
  if [[ -e "$cfg" && "$force" != true ]]; then
    print -u2 "git-commit-prefixer init: '${cfg}' already exists (use --force to overwrite)"
    return 1
  fi

  print -u2 "Initializing git-commit-prefixer for ${repo_root:t}:"
  print -u2 "  1) brackets     (✨ [feat]: message)"
  print -u2 "  2) conventional (feat: message)"
  print -u2 "  3) gitmoji      (✨ feat: message)"
  print -u2 "  4) minimal      (✦ feat: message)"
  print -u2 "  5) labels       (✨ Feature: message)"

  local REPLY="" preset_name="brackets"
  _gcp_prompt "Choose preset [1-5, default 1]: " || return 1
  case "$REPLY" in
    ""|1|brackets)     preset_name="brackets" ;;
    2|conventional)    preset_name="conventional" ;;
    3|gitmoji)         preset_name="gitmoji" ;;
    4|minimal)         preset_name="minimal" ;;
    5|labels)          preset_name="labels" ;;
    *)
      print -u2 "git-commit-prefixer init: invalid preset selection '$REPLY'"
      return 1
      ;;
  esac

  local use_icons="" prefix_style="" icon_style="" subject_format=""
  _gcp_apply_preset "$preset_name" || return 1

  _gcp_prompt "Allowed/suggested scopes (comma-separated, optional): " || return 1
  local scopes_val="$REPLY"

  _gcp_prompt "Branch ticket regex (e.g. [A-Z]+-[0-9]+, Enter to disable): " || return 1
  local ticket_pat="$REPLY"

  local ticket_pos="footer"
  if [[ -n "$ticket_pat" ]]; then
    _gcp_prompt "Ticket position [footer/scope/subject, default footer]: " || return 1
    case "$REPLY" in
      ""|footer) ticket_pos="footer" ;;
      scope)     ticket_pos="scope" ;;
      subject)   ticket_pos="subject" ;;
      *)
        print -u2 "git-commit-prefixer init: invalid ticket position '$REPLY'"
        return 1
        ;;
    esac
  fi

  {
    print "# Per-project git-commit-prefixer configuration"
    print "USE_ICONS=${use_icons}"
    print "PREFIX_STYLE=${prefix_style}"
    print "ICON_STYLE=${icon_style}"
    print "FORMAT=\"${subject_format}\""
    print "MAX_LENGTH=72"
    if [[ -n "$ticket_pat" ]]; then
      print "TICKET_PATTERN=\"${ticket_pat}\""
      print "TICKET_POSITION=${ticket_pos}"
    fi
    if [[ -n "$scopes_val" ]]; then
      print "SCOPES=\"${scopes_val}\""
    fi
  } > "$cfg"

  print "Created ${cfg}"

  _gcp_prompt "Install Git hooks (prepare-commit-msg & commit-msg)? [y/N]: " || return 0
  if [[ "$REPLY" == [yY]* ]]; then
    _gcp_load_lib hook || return 1
    _gcp_cmd_hook install
  fi
}

# Handle `git-commit-prefixer changelog [range] [--since <ref>] [--title <text>] [--include-other]`
_gcp_cmd_changelog() {
  emulate -L zsh
  local use_icons prefix_style icon_style subject_format ticket_pattern ticket_position max_length project_config_path
  local -a types project_scopes
  local -A icons_classic icons_minimal prefix_brackets prefix_labels prefix_conventional descriptions
  _gcp_init_local_state

  local rev_range=""
  local since_ref=""
  local title=""
  local include_other=false

  while (( $# > 0 )); do
    case "$1" in
      -h|--help)
        print "Usage: git-commit-prefixer changelog [range] [options]"
        print ""
        print "Options:"
        print "  --since <ref>      Generate changelog from <ref>..HEAD"
        print "  --title <text>     Custom Markdown heading (default: auto-detected range)"
        print "  --include-other    Include commits that do not match a known commit type"
        print "  --icons/--no-icons Include or omit icons in section headings"
        return 0
        ;;
      --since)
        if (( $# < 2 )); then
          print -u2 "git-commit-prefixer changelog: option '$1' requires a ref"
          return 1
        fi
        since_ref="$2"
        shift 2
        ;;
      --since=*)
        since_ref="${1#--since=}"
        shift
        ;;
      --title)
        if (( $# < 2 )); then
          print -u2 "git-commit-prefixer changelog: option '$1' requires a value"
          return 1
        fi
        title="$2"
        shift 2
        ;;
      --title=*)
        title="${1#--title=}"
        shift
        ;;
      --include-other)
        include_other=true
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
      -*)
        print -u2 "git-commit-prefixer changelog: unknown option '$1'"
        return 1
        ;;
      *)
        rev_range="$1"
        shift
        ;;
    esac
  done

  if ! command git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    print -u2 "git-commit-prefixer changelog: not inside a Git repository"
    return 1
  fi

  if [[ -z "$rev_range" ]]; then
    if [[ -n "$since_ref" ]]; then
      rev_range="${since_ref}..HEAD"
    else
      local latest_tag
      latest_tag=$(command git describe --tags --abbrev=0 2>/dev/null || true)
      if [[ -n "$latest_tag" ]]; then
        rev_range="${latest_tag}..HEAD"
        [[ -z "$title" ]] && title="Changes since ${latest_tag}"
      else
        rev_range="HEAD"
        [[ -z "$title" ]] && title="Changelog"
      fi
    fi
  fi
  [[ -z "$title" ]] && title="Changelog (${rev_range})"

  local raw_log
  raw_log=$(command git log --no-merges --format='%h%x1f%s%x1f%b%x1e' "$rev_range" 2>&1) || {
    print -u2 "git-commit-prefixer changelog: git log failed: ${raw_log}"
    return 1
  }

  local -A section_titles=(
    feat     "Features"
    fix      "Bug Fixes"
    perf     "Performance"
    refactor "Refactoring"
    docs     "Documentation"
    build    "Build System"
    ci       "CI"
    test     "Tests"
    style    "Styles"
    chore    "Chores"
    revert   "Reverts"
  )

  local -A grouped=()
  local -a breaking_entries=()
  local -a other_entries=()

  local record sha subj body stripped t c_icon m_icon cand base esc_base REPLY=""
  local matched_type matched_scope matched_breaking clean_msg entry_line
  local -a records=("${(@ps:\x1e:)raw_log}")
  local -a match mbegin mend

  for record in "${records[@]}"; do
    record="${record#$'\n'}"
    [[ -z "$record" ]] && continue

    sha="${record%%$'\x1f'*}"
    local rest="${record#*$'\x1f'}"
    subj="${rest%%$'\x1f'*}"
    body="${rest#*$'\x1f'}"
    [[ -z "$sha" || -z "$subj" ]] && continue

    matched_type=""
    matched_scope=""
    matched_breaking=false
    clean_msg="$subj"

    for t in "${types[@]}"; do
      stripped="$subj"
      c_icon="${icons_classic[$t]:-}"
      m_icon="${icons_minimal[$t]:-}"
      [[ -n "$c_icon" && "$stripped" == "${c_icon} "* ]] && stripped="${stripped#${c_icon} }"
      [[ -n "$m_icon" && "$stripped" == "${m_icon} "* ]] && stripped="${stripped#${m_icon} }"

      for cand in "${prefix_brackets[$t]:-}" "${prefix_labels[$t]:-}" "${prefix_conventional[$t]:-}"; do
        [[ -z "$cand" ]] && continue
        base="${cand%:}"
        _gcp_escape_ere "$base"
        esc_base="$REPLY"
        if [[ "$stripped" =~ "^${esc_base}(\\(([^()[:space:]]+)\\))?(!)?:[[:space:]]+(.+)$" ]]; then
          matched_type="$t"
          matched_scope="${match[2]:-}"
          [[ -n "${match[3]:-}" ]] && matched_breaking=true
          clean_msg="${match[4]}"
          # Strip optional icon after prefix (for `{prefix} {icon} {message}` format)
          [[ -n "$c_icon" && "$clean_msg" == "${c_icon} "* ]] && clean_msg="${clean_msg#${c_icon} }"
          [[ -n "$m_icon" && "$clean_msg" == "${m_icon} "* ]] && clean_msg="${clean_msg#${m_icon} }"
          break 2
        fi
      done
    done

    # Check commit body for explicit BREAKING CHANGE footer
    local breaking_note=""
    if [[ "$body" == *"BREAKING CHANGE:"* ]]; then
      matched_breaking=true
      breaking_note="${body#*BREAKING CHANGE:}"
      breaking_note="${breaking_note%%$'\n'*}"
      breaking_note="${breaking_note#"${breaking_note%%[![:space:]]*}"}"
    fi

    if [[ -n "$matched_scope" ]]; then
      entry_line="- **${matched_scope}**: ${clean_msg} (\`${sha}\`)"
    else
      entry_line="- ${clean_msg} (\`${sha}\`)"
    fi

    if [[ "$matched_breaking" == true ]]; then
      if [[ -n "$breaking_note" ]]; then
        breaking_entries+=("${entry_line} — ${breaking_note}")
      else
        breaking_entries+=("${entry_line}")
      fi
    fi

    if [[ -n "$matched_type" ]]; then
      if [[ -n "${grouped[$matched_type]:-}" ]]; then
        grouped[$matched_type]+=$'\n'"${entry_line}"
      else
        grouped[$matched_type]="${entry_line}"
      fi
    else
      other_entries+=("- ${subj} (\`${sha}\`)")
    fi
  done

  print "## ${title}"

  local has_any=false
  if (( ${#breaking_entries} > 0 )); then
    has_any=true
    print ""
    if [[ "$use_icons" == true && "$icon_style" != "none" ]]; then
      print "### ⚠️ Breaking Changes"
    else
      print "### Breaking Changes"
    fi
    print -r -l -- "${breaking_entries[@]}"
  fi

  local heading icon
  for t in "${types[@]}"; do
    [[ -z "${grouped[$t]:-}" ]] && continue
    has_any=true
    heading="${section_titles[$t]:-${(C)t}}"
    icon=""
    if [[ "$use_icons" == true && "$icon_style" != "none" ]]; then
      [[ "$icon_style" == "classic" ]] && icon="${icons_classic[$t]:-}"
      [[ "$icon_style" == "minimal" ]] && icon="${icons_minimal[$t]:-}"
    fi
    print ""
    if [[ -n "$icon" ]]; then
      print "### ${icon} ${heading}"
    else
      print "### ${heading}"
    fi
    print -r -- "${grouped[$t]}"
  done

  if [[ "$include_other" == true ]] && (( ${#other_entries} > 0 )); then
    has_any=true
    print ""
    print "### Other Changes"
    print -r -l -- "${other_entries[@]}"
  fi

  if [[ "$has_any" != true ]]; then
    print ""
    print "_No matching commits found._"
  fi
}

# Handle `git-commit-prefixer doctor`
_gcp_cmd_doctor() {
  emulate -L zsh
  local -i errors=0 warnings=0

  print "git-commit-prefixer doctor (v${_GCP_VERSION})"
  print "----------------------------------------"

  # Zsh version
  print "[OK]   Zsh version: ${ZSH_VERSION}"
  print "[OK]   Plugin directory: ${_GCP_PLUGIN_DIR}"

  # Git availability
  if (( $+commands[git] )); then
    local git_ver
    git_ver=$(command git --version 2>/dev/null)
    print "[OK]   Git: ${git_ver}"
  else
    print "[ERR]  Git is not installed or not in PATH"
    (( errors++ ))
  fi

  # Optional fzf
  if (( $+commands[fzf] )); then
    print "[OK]   fzf: available (interactive fuzzy picker enabled)"
  else
    print "[WARN] fzf: not found (interactive mode will use built-in numbered menu)"
    (( warnings++ ))
  fi

  # git-prefix / git-commit-prefix subcommands
  local gcp_bin="${_GCP_PLUGIN_DIR}/bin/git-prefix"
  if [[ -x "$gcp_bin" ]]; then
    print "[OK]   Git subcommand binary: ${gcp_bin} (git prefix)"
  else
    print "[ERR]  Git subcommand binary missing or not executable: ${gcp_bin}"
    (( errors++ ))
  fi

  # Completion registration
  if (( ${fpath[(Ie)${_GCP_PLUGIN_DIR}]} > 0 )); then
    print "[OK]   Completion directory present in fpath"
  else
    print "[WARN] Completion directory not in fpath"
    (( warnings++ ))
  fi

  # User config syntax validation
  local REPLY=""
  _gcp_user_config_file
  local user_cfg="$REPLY"
  if [[ -f "$user_cfg" ]]; then
    if zsh -n "$user_cfg" 2>/dev/null; then
      print "[OK]   User config syntax valid: ${user_cfg}"
    else
      print "[ERR]  User config has Zsh syntax errors: ${user_cfg}"
      (( errors++ ))
    fi
  else
    print "[OK]   User config: using defaults (${user_cfg} not created yet)"
  fi

  # Current repository checks
  local repo_root
  if repo_root=$(command git rev-parse --show-toplevel 2>/dev/null); then
    print "[OK]   Git repository: ${repo_root}"

    local proj_cfg="${repo_root}/.git-commit-prefixer"
    if [[ -f "$proj_cfg" ]]; then
      local line key val
      local -i line_no=0 bad_lines=0
      while IFS= read -r line || [[ -n "$line" ]]; do
        (( line_no++ ))
        line="${line#"${line%%[![:space:]]*}"}"
        line="${line%"${line##*[![:space:]]}"}"
        [[ -z "$line" || "$line" == \#* ]] && continue
        if [[ "$line" != *=* ]]; then
          print "[WARN] ${proj_cfg}:${line_no}: ignoring malformed line (missing '=')"
          (( warnings++ ))
          (( bad_lines++ ))
          continue
        fi
        key="${line%%=*}"
        key="${key%"${key##*[![:space:]]}"}"
        case "$key" in
          USE_ICONS|GIT_COMMIT_PREFIXER_USE_ICONS|PREFIX_STYLE|GIT_COMMIT_PREFIXER_PREFIX_STYLE|ICON_STYLE|GIT_COMMIT_PREFIXER_ICON_STYLE|FORMAT|GIT_COMMIT_PREFIXER_FORMAT|TICKET_PATTERN|GIT_COMMIT_PREFIXER_TICKET_PATTERN|TICKET_POSITION|GIT_COMMIT_PREFIXER_TICKET_POSITION|MAX_LENGTH|GIT_COMMIT_PREFIXER_MAX_LENGTH|SCOPES|TYPE:*)
            ;;
          *)
            print "[WARN] ${proj_cfg}:${line_no}: unknown key '${key}'"
            (( warnings++ ))
            (( bad_lines++ ))
            ;;
        esac
      done < "$proj_cfg"
      if (( bad_lines == 0 )); then
        print "[OK]   Project config valid: ${proj_cfg}"
      fi
    else
      print "[OK]   Project config: none (.git-commit-prefixer not present)"
    fi

    local hooks_dir h hook_path
    hooks_dir=$(command git rev-parse --git-path hooks 2>/dev/null)
    for h in prepare-commit-msg commit-msg; do
      hook_path="${hooks_dir}/${h}"
      if [[ ! -e "$hook_path" ]]; then
        print "[OK]   Hook ${h}: not installed"
      elif command grep -qF "# managed-by: git-commit-prefixer" "$hook_path" 2>/dev/null; then
        print "[OK]   Hook ${h}: installed (managed)"
      else
        print "[WARN] Hook ${h}: custom unmanaged hook present"
        (( warnings++ ))
      fi
    done
  else
    print "[OK]   Not currently inside a Git repository"
  fi

  print "----------------------------------------"
  print "Summary: ${errors} error(s), ${warnings} warning(s)."
  (( errors == 0 ))
}
