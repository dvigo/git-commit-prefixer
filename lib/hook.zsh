# git-commit-prefixer module: Git hook installer and prepare-commit-msg helper

# Ticket-aware prepare-commit-msg helper invoked by the managed hook
_gcp_prepare_commit_msg() {
  emulate -L zsh
  local commit_msg_file="${1:-}"
  if [[ -z "$commit_msg_file" || ! -r "$commit_msg_file" ]]; then
    return 0
  fi

  local use_icons prefix_style icon_style subject_format ticket_pattern ticket_position max_length project_config_path
  local -a types project_scopes
  local -A icons_classic icons_minimal prefix_brackets prefix_labels prefix_conventional descriptions
  _gcp_init_local_state

  # Skip if the file already has a valid prefixed commit subject
  _gcp_load_lib lint || return 0
  if _gcp_cmd_lint --quiet --file "$commit_msg_file" 2>/dev/null; then
    return 0
  fi

  local raw_type="" scope="" breaking=false
  _gcp_select_prefix_interactive "$use_icons" "$prefix_style" "$icon_style" "$subject_format" || return 0

  # Detect branch ticket if configured
  local REPLY="" ticket="" ticket_used=false
  if [[ -n "$ticket_pattern" ]]; then
    _gcp_detect_ticket "$ticket_pattern"
    ticket="$REPLY"
  fi

  if [[ -n "$ticket" && "$ticket_position" == "scope" && -z "$scope" ]]; then
    scope="$ticket"
    ticket_used=true
  fi

  local out_icon="" out_prefix=""
  _gcp_resolve_parts "$raw_type" "$scope" "$breaking" "$use_icons" "$prefix_style" "$icon_style" || return 0
  _gcp_render_template "$subject_format" "$out_icon" "$out_prefix" "" "$ticket" "true"
  local prefix_line="$REPLY"

  if [[ -n "$ticket" && "$subject_format" == *"{ticket}"* ]]; then
    ticket_used=true
  fi

  local existing
  existing=$(cat "$commit_msg_file")

  if [[ -n "$ticket" && "$ticket_used" != true && "$ticket_position" == "subject" ]]; then
    printf '%s (%s)\n%s\n' "${prefix_line% }" "$ticket" "$existing" > "$commit_msg_file"
  elif [[ -n "$ticket" && "$ticket_used" != true ]]; then
    printf '%s\n\nRefs: %s\n%s\n' "$prefix_line" "$ticket" "$existing" > "$commit_msg_file"
  else
    printf '%s\n%s\n' "$prefix_line" "$existing" > "$commit_msg_file"
  fi
}

# Handle `git-commit-prefixer hook <install|uninstall|status> ...`
_gcp_cmd_hook() {
  emulate -L zsh
  local action="${1:-status}"
  shift 2>/dev/null || true

  local hook_type="both"
  local force=false

  while (( $# > 0 )); do
    case "$1" in
      -h|--help)
        print "Usage: git-commit-prefixer hook <install|uninstall|status> [options]"
        print ""
        print "Options:"
        print "  --type <prepare-commit-msg|commit-msg|both>  Hook(s) to manage (default: both)"
        print "  -f, --force                                  Overwrite existing unmanaged hooks"
        return 0
        ;;
      --type)
        hook_type="${2:-}"
        shift 2
        ;;
      --type=*)
        hook_type="${1#--type=}"
        shift
        ;;
      -f|--force)
        force=true
        shift
        ;;
      *)
        print -u2 "git-commit-prefixer hook: unknown option '$1'"
        return 1
        ;;
    esac
  done

  local -a target_hooks=()
  case "$hook_type" in
    prepare-commit-msg) target_hooks=(prepare-commit-msg) ;;
    commit-msg)         target_hooks=(commit-msg) ;;
    both)               target_hooks=(prepare-commit-msg commit-msg) ;;
    *)
      print -u2 "git-commit-prefixer hook: invalid --type '$hook_type' (expected: prepare-commit-msg, commit-msg, or both)"
      return 1
      ;;
  esac

  local hooks_dir
  hooks_dir=$(command git rev-parse --git-path hooks 2>/dev/null) || {
    print -u2 "git-commit-prefixer hook: not inside a Git repository"
    return 1
  }

  local marker="# managed-by: git-commit-prefixer"
  local gcp_bin="${_GCP_PLUGIN_DIR}/bin/git-commit-prefix"
  local h hook_path

  case "$action" in
    status)
      print "Git hooks directory: ${hooks_dir}"
      for h in prepare-commit-msg commit-msg; do
        hook_path="${hooks_dir}/${h}"
        if [[ ! -e "$hook_path" ]]; then
          print "  ${h}: not installed"
        elif command grep -qF "$marker" "$hook_path" 2>/dev/null; then
          print "  ${h}: installed (managed by git-commit-prefixer)"
        else
          print "  ${h}: custom hook present (unmanaged)"
        fi
      done
      ;;
    install)
      mkdir -p "$hooks_dir" || return 1
      for h in "${target_hooks[@]}"; do
        hook_path="${hooks_dir}/${h}"
        if [[ -e "$hook_path" ]] && ! command grep -qF "$marker" "$hook_path" 2>/dev/null && [[ "$force" != true ]]; then
          print -u2 "git-commit-prefixer hook: '${hook_path}' already exists and is not managed by git-commit-prefixer (use --force to overwrite)"
          return 1
        fi

        if [[ "$h" == "commit-msg" ]]; then
          cat > "$hook_path" <<EOF
#!/usr/bin/env zsh
${marker}
GCP_BIN=${(q)gcp_bin}
[[ -x "\$GCP_BIN" ]] || GCP_BIN="git-commit-prefix"
"\$GCP_BIN" lint --file "\$1"
EOF
        else
          cat > "$hook_path" <<EOF
#!/usr/bin/env zsh
${marker}
commit_msg_file="\$1"
commit_source="\${2:-}"

case "\$commit_source" in
  merge|squash|commit|message) exit 0 ;;
esac

GCP_BIN=${(q)gcp_bin}
[[ -x "\$GCP_BIN" ]] || GCP_BIN="git-commit-prefix"

[[ -r /dev/tty && -w /dev/tty ]] || exit 0

"\$GCP_BIN" --prepare-commit-msg "\$commit_msg_file" </dev/tty >/dev/tty 2>/dev/tty
EOF
        fi
        chmod +x "$hook_path"
        print "Installed ${h} hook at ${hook_path}"
      done
      ;;
    uninstall)
      for h in "${target_hooks[@]}"; do
        hook_path="${hooks_dir}/${h}"
        if [[ ! -e "$hook_path" ]]; then
          print "${h}: not installed"
        elif command grep -qF "$marker" "$hook_path" 2>/dev/null; then
          rm -f "$hook_path"
          print "Removed ${h} hook (${hook_path})"
        else
          print -u2 "git-commit-prefixer hook: skipping unmanaged '${hook_path}'"
        fi
      done
      ;;
    -h|--help|help)
      _gcp_cmd_hook --help
      ;;
    *)
      print -u2 "git-commit-prefixer hook: unknown command '$action' (expected: install, uninstall, or status)"
      return 1
      ;;
  esac
}
