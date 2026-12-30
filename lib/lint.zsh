# git-commit-prefixer module: commit message linter (single, file, stdin, range, last N)

# Validate a single subject line using caller's local config & type tables
_gcp_lint_subject() {
  emulate -L zsh
  local subject="$1"
  local label="${2:-}"
  local quiet="${3:-false}"

  if [[ -z "$subject" ]]; then
    [[ "$quiet" != true ]] && print -u2 "git-commit-prefixer lint: empty commit message${label:+ ($label)}"
    return 1
  fi

  # Always allow standard Git auto-generated commit subjects
  case "$subject" in
    "Merge "*|"Revert \""*|"fixup! "*|"squash! "*|"amend! "*)
      return 0
      ;;
  esac

  local t raw_prefix base has_colon icon esc_base esc_icon prefix_re tmpl_re matched=false
  local REPLY=""
  local s_icon=$'\x1c' s_prefix=$'\x1d' s_msg=$'\x1e' s_sp_ticket=$'\x19' s_ticket=$'\x1f'

  for t in "${types[@]}"; do
    case "$prefix_style" in
      brackets)     raw_prefix="${prefix_brackets[$t]:-}" ;;
      labels)       raw_prefix="${prefix_labels[$t]:-}" ;;
      conventional) raw_prefix="${prefix_conventional[$t]:-}" ;;
    esac
    [[ -z "$raw_prefix" ]] && continue

    base="${raw_prefix%:}"
    has_colon=false
    [[ "$raw_prefix" == *: ]] && has_colon=true

    _gcp_escape_ere "$base"
    esc_base="$REPLY"
    prefix_re="${esc_base}(\\([^()[:space:]]+\\))?!?"
    [[ "$has_colon" == true ]] && prefix_re="${prefix_re}:"

    icon=""
    if [[ "$use_icons" == true && "$icon_style" != "none" ]]; then
      case "$icon_style" in
        classic) icon="${icons_classic[$t]:-}" ;;
        minimal) icon="${icons_minimal[$t]:-}" ;;
      esac
    fi
    _gcp_escape_ere "$icon"
    esc_icon="$REPLY"

    # Replace placeholders with sentinels before escaping template literals
    tmpl_re="$subject_format"
    if [[ -z "$icon" ]]; then
      tmpl_re="${tmpl_re//\{icon\}/}"
    else
      tmpl_re="${tmpl_re//\{icon\}/$s_icon}"
    fi
    tmpl_re="${tmpl_re//\{prefix\}/$s_prefix}"
    tmpl_re="${tmpl_re//\{message\}/$s_msg}"
    # Make a space before {ticket} optional so commits without a ticket still pass
    tmpl_re="${tmpl_re// \{ticket\}/$s_sp_ticket}"
    tmpl_re="${tmpl_re//\{ticket\}/$s_ticket}"

    while [[ "$tmpl_re" == *"  "* ]]; do
      tmpl_re="${tmpl_re//  / }"
    done
    tmpl_re="${tmpl_re# }"
    tmpl_re="${tmpl_re% }"

    _gcp_escape_ere "$tmpl_re"
    tmpl_re="$REPLY"
    tmpl_re="${tmpl_re//$s_icon/$esc_icon}"
    tmpl_re="${tmpl_re//$s_prefix/$prefix_re}"
    tmpl_re="${tmpl_re//$s_msg/[^[:space:]].*}"
    tmpl_re="${tmpl_re//$s_sp_ticket/( .*)?}"
    tmpl_re="${tmpl_re//$s_ticket/.*}"

    if [[ "$subject" =~ "^${tmpl_re}$" ]]; then
      matched=true
      break
    fi
  done

  if [[ "$matched" != true ]]; then
    if [[ "$quiet" != true ]]; then
      print -u2 "git-commit-prefixer lint: invalid commit subject${label:+ ($label)}:"
      print -u2 "  ${subject}"
    fi
    return 1
  fi

  if (( max_length > 0 && ${#subject} > max_length )) && [[ "$quiet" != true ]]; then
    print -u2 "git-commit-prefixer lint: warning${label:+ ($label)}: subject is ${#subject} characters (recommended max: ${max_length})"
  fi

  return 0
}

# Handle `git-commit-prefixer lint ...`
_gcp_cmd_lint() {
  emulate -L zsh
  local use_icons prefix_style icon_style subject_format ticket_pattern ticket_position max_length project_config_path
  local -a types project_scopes
  local -A icons_classic icons_minimal prefix_brackets prefix_labels prefix_conventional descriptions
  _gcp_init_local_state

  local file_path=""
  local rev_range=""
  local last_n=""
  local raw_msg=""
  local quiet=false

  while (( $# > 0 )); do
    case "$1" in
      -h|--help)
        print "Usage: git-commit-prefixer lint [options] [<message> | --file <path> | --range <rev> | --last <n>]"
        print ""
        print "Options:"
        print "  -f, --file <path>     Read commit message from a file (e.g. .git/COMMIT_EDITMSG)"
        print "  --range <rev-range>   Validate every commit in a Git revision range (e.g. origin/main..HEAD)"
        print "  --last <n>            Validate the last <n> commits on HEAD"
        print "  -q, --quiet           Suppress output (exit code only)"
        print "  --preset <name>       Override config with a preset"
        print "  --style <style>       Override prefix style"
        print "  --theme <theme>       Override icon theme"
        print "  --icons / --no-icons  Override icon requirement"
        print "  --format <template>   Override subject format template"
        return 0
        ;;
      -f|--file)
        if (( $# < 2 )); then
          print -u2 "git-commit-prefixer lint: option '$1' requires a file path"
          return 1
        fi
        file_path="$2"
        shift 2
        ;;
      --range)
        if (( $# < 2 )); then
          print -u2 "git-commit-prefixer lint: option '$1' requires a revision range"
          return 1
        fi
        rev_range="$2"
        shift 2
        ;;
      --range=*)
        rev_range="${1#--range=}"
        shift
        ;;
      --last)
        if (( $# < 2 )); then
          print -u2 "git-commit-prefixer lint: option '$1' requires a commit count"
          return 1
        fi
        last_n="$2"
        shift 2
        ;;
      --last=*)
        last_n="${1#--last=}"
        shift
        ;;
      -q|--quiet)
        quiet=true
        shift
        ;;
      --preset)    _gcp_apply_preset "${2:-}" || return 1; shift 2 ;;
      --preset=*)  _gcp_apply_preset "${1#--preset=}" || return 1; shift ;;
      --style)     prefix_style="${2:-}"; shift 2 ;;
      --style=*)   prefix_style="${1#--style=}"; shift ;;
      --theme)     icon_style="${2:-}"; shift 2 ;;
      --theme=*)   icon_style="${1#--theme=}"; shift ;;
      --icons)     use_icons=true; shift ;;
      --no-icons)  use_icons=false; shift ;;
      --format)    subject_format="${2:-}"; shift 2 ;;
      --format=*)  subject_format="${1#--format=}"; shift ;;
      -*)
        print -u2 "git-commit-prefixer lint: unknown option '$1'"
        return 1
        ;;
      *)
        raw_msg="$*"
        break
        ;;
    esac
  done

  _gcp_validate_bool "$use_icons" || return 1
  _gcp_validate_style "$prefix_style" || return 1
  _gcp_validate_theme "$icon_style" || return 1

  # Multi-commit validation mode (--range or --last)
  if [[ -n "$rev_range" || -n "$last_n" ]]; then
    local -a git_log_args=(log --format='%h%x1f%s')
    if [[ -n "$last_n" ]]; then
      if [[ ! "$last_n" =~ '^[1-9][0-9]*$' ]]; then
        print -u2 "git-commit-prefixer lint: --last expects a positive integer, got '$last_n'"
        return 1
      fi
      git_log_args+=(-n "$last_n" HEAD)
    else
      git_log_args+=("$rev_range")
    fi

    local log_output
    log_output=$(command git "${git_log_args[@]}" 2>&1) || {
      print -u2 "git-commit-prefixer lint: git log failed: ${log_output}"
      return 1
    }

    if [[ -z "$log_output" ]]; then
      [[ "$quiet" != true ]] && print "No commits found in range."
      return 0
    fi

    local -i total=0 failed=0
    local entry sha subj
    while IFS=$'\x1f' read -r sha subj; do
      [[ -z "$sha" ]] && continue
      (( total++ ))
      if ! _gcp_lint_subject "$subj" "$sha" "$quiet"; then
        (( failed++ ))
      fi
    done <<< "$log_output"

    if (( failed > 0 )); then
      if [[ "$quiet" != true ]]; then
        print -u2 "Expected style='${prefix_style}', theme='${icon_style}', icons='${use_icons}', format='${subject_format}'"
        print -u2 "Valid types: ${(j:, :)types}"
        print -u2 "Lint failed: ${failed}/${total} commit(s) invalid."
      fi
      return 1
    fi

    [[ "$quiet" != true ]] && print "Lint passed: ${total}/${total} commit(s) valid."
    return 0
  fi

  # Single-commit validation mode (--file, argument, or stdin)
  local subject=""
  local line
  if [[ -n "$file_path" ]]; then
    if [[ ! -r "$file_path" ]]; then
      print -u2 "git-commit-prefixer lint: cannot read file '$file_path'"
      return 1
    fi
    while IFS= read -r line || [[ -n "$line" ]]; do
      [[ "$line" == \#* ]] && continue
      [[ -z "${line//[[:space:]]/}" ]] && continue
      subject="$line"
      break
    done < "$file_path"
  elif [[ -n "$raw_msg" ]]; then
    subject="${raw_msg%%$'\n'*}"
  elif [[ ! -t 0 ]]; then
    while IFS= read -r line || [[ -n "$line" ]]; do
      [[ "$line" == \#* ]] && continue
      [[ -z "${line//[[:space:]]/}" ]] && continue
      subject="$line"
      break
    done
  else
    print -u2 "Usage: git-commit-prefixer lint <message> | --file <path> | --range <rev> | --last <n>"
    return 1
  fi

  if ! _gcp_lint_subject "$subject" "" "$quiet"; then
    if [[ "$quiet" != true ]]; then
      print -u2 "Expected style='${prefix_style}', theme='${icon_style}', icons='${use_icons}', format='${subject_format}'"
      print -u2 "Valid types: ${(j:, :)types}"
    fi
    return 1
  fi

  return 0
}
