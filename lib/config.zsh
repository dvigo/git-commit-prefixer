# git-commit-prefixer module: persistent XDG configuration & presets

# Persist a single setting in user config.zsh while preserving other lines
_gcp_save_config_setting() {
  emulate -L zsh
  local var_name="$1"
  local var_value="$2"
  local REPLY
  _gcp_user_config_file
  local cfg="$REPLY"
  local cfg_dir="${cfg:h}"

  mkdir -p "$cfg_dir" || {
    print -u2 "git-commit-prefixer: failed to create config directory '$cfg_dir'"
    return 1
  }

  local escaped_val="${var_value//\\/\\\\}"
  escaped_val="${escaped_val//\"/\\\"}"

  local -a lines=()
  local replaced=false
  local line
  if [[ -f "$cfg" ]]; then
    while IFS= read -r line || [[ -n "$line" ]]; do
      if [[ "$line" == "${var_name}="* ]]; then
        lines+=("${var_name}=\"${escaped_val}\"")
        replaced=true
      else
        lines+=("$line")
      fi
    done < "$cfg"
  else
    lines+=("# git-commit-prefixer user configuration")
  fi

  if [[ "$replaced" == false ]]; then
    lines+=("${var_name}=\"${escaped_val}\"")
  fi

  print -r -l -- "${lines[@]}" > "$cfg"
}

# Interactive global configuration wizard (`git-commit-prefixer config wizard`)
_gcp_cmd_config_wizard() {
  emulate -L zsh
  local REPLY=""
  _gcp_user_config_file
  local cfg="$REPLY"

  print -u2 "git-commit-prefixer global setup wizard (v${_GCP_VERSION})"
  print -u2 "Choose a preset:"
  print -u2 "  1) brackets     -> ✨ [feat]: add login"
  print -u2 "  2) conventional -> feat: add login"
  print -u2 "  3) gitmoji      -> ✨ feat: add login"
  print -u2 "  4) minimal      -> ✦ feat: add login"
  print -u2 "  5) labels       -> ✨ Feature: add login"
  print -u2 "  6) custom       -> configure style, theme, icons, and format manually"

  local use_icons="true" prefix_style="brackets" icon_style="classic" subject_format='{icon} {prefix} {message}'
  _gcp_prompt "Preset [1-6, default 1]: " || return 1
  case "$REPLY" in
    ""|1|brackets)  _gcp_apply_preset brackets || return 1 ;;
    2|conventional) _gcp_apply_preset conventional || return 1 ;;
    3|gitmoji)      _gcp_apply_preset gitmoji || return 1 ;;
    4|minimal)      _gcp_apply_preset minimal || return 1 ;;
    5|labels)       _gcp_apply_preset labels || return 1 ;;
    6|custom)
      _gcp_prompt "Prefix style [brackets/labels/conventional, default brackets]: " || return 1
      prefix_style="${REPLY:-brackets}"
      _gcp_validate_style "$prefix_style" || return 1

      _gcp_prompt "Enable icons? [Y/n]: " || return 1
      if [[ "$REPLY" == [nN]* ]]; then
        use_icons="false"
        icon_style="none"
      else
        use_icons="true"
        _gcp_prompt "Icon theme [classic/minimal/none, default classic]: " || return 1
        icon_style="${REPLY:-classic}"
        _gcp_validate_theme "$icon_style" || return 1
      fi

      _gcp_prompt "Subject format [default '{icon} {prefix} {message}']: " || return 1
      subject_format="$REPLY"
      [[ -z "$subject_format" ]] && subject_format='{icon} {prefix} {message}'
      ;;
    *)
      print -u2 "git-commit-prefixer config wizard: invalid choice '$REPLY'"
      return 1
      ;;
  esac

  _gcp_prompt "Max subject length warning [default 72, 0 to disable]: " || return 1
  local max_length="${REPLY:-72}"
  _gcp_validate_max_length "$max_length" || return 1

  _gcp_prompt "Default branch ticket regex (e.g. [A-Z]+-[0-9]+, Enter to disable): " || return 1
  local ticket_pat="$REPLY"

  local ticket_pos="footer"
  if [[ -n "$ticket_pat" ]]; then
    _gcp_prompt "Ticket position [footer/scope/subject, default footer]: " || return 1
    ticket_pos="${REPLY:-footer}"
    _gcp_validate_ticket_position "$ticket_pos" || return 1
  fi

  _gcp_prompt "Optional short alias [default 'gcmp', Enter to keep default]: " || return 1
  local user_alias="$REPLY"

  _gcp_prompt "Enable per-type aliases (gfeat, gfix, gdocs...)? [y/N]: " || return 1
  local enable_type_aliases="false"
  [[ "$REPLY" == [yY]* ]] && enable_type_aliases="true"

  _gcp_prompt "Optional ZLE keybinding (e.g. ^G, Enter to skip): " || return 1
  local user_keybind="$REPLY"

  # Apply live in current shell and persist to XDG config.zsh
  GIT_COMMIT_PREFIXER_USE_ICONS="$use_icons"
  GIT_COMMIT_PREFIXER_PREFIX_STYLE="$prefix_style"
  GIT_COMMIT_PREFIXER_ICON_STYLE="$icon_style"
  GIT_COMMIT_PREFIXER_FORMAT="$subject_format"
  GIT_COMMIT_PREFIXER_MAX_LENGTH="$max_length"
  GIT_COMMIT_PREFIXER_TICKET_PATTERN="$ticket_pat"
  GIT_COMMIT_PREFIXER_TICKET_POSITION="$ticket_pos"
  GIT_COMMIT_PREFIXER_TYPE_ALIASES="$enable_type_aliases"

  _gcp_save_config_setting "GIT_COMMIT_PREFIXER_USE_ICONS" "$use_icons" || return 1
  _gcp_save_config_setting "GIT_COMMIT_PREFIXER_PREFIX_STYLE" "$prefix_style" || return 1
  _gcp_save_config_setting "GIT_COMMIT_PREFIXER_ICON_STYLE" "$icon_style" || return 1
  _gcp_save_config_setting "GIT_COMMIT_PREFIXER_FORMAT" "$subject_format" || return 1
  _gcp_save_config_setting "GIT_COMMIT_PREFIXER_MAX_LENGTH" "$max_length" || return 1
  _gcp_save_config_setting "GIT_COMMIT_PREFIXER_TICKET_PATTERN" "$ticket_pat" || return 1
  _gcp_save_config_setting "GIT_COMMIT_PREFIXER_TICKET_POSITION" "$ticket_pos" || return 1
  _gcp_save_config_setting "GIT_COMMIT_PREFIXER_TYPE_ALIASES" "$enable_type_aliases" || return 1

  if [[ "$enable_type_aliases" == true ]]; then
    _gcp_register_type_aliases
  fi

  if [[ -n "$user_alias" ]]; then
    GIT_COMMIT_PREFIXER_ALIAS="$user_alias"
    _GCP_ACTIVE_ALIAS="$user_alias"
    _gcp_save_config_setting "GIT_COMMIT_PREFIXER_ALIAS" "$user_alias" || return 1
    alias "${user_alias}=git-commit-prefixer"
    if (( $+functions[compdef] )); then
      compdef _git-commit-prefixer "$user_alias"
    fi
  fi

  if [[ -n "$user_keybind" ]]; then
    GIT_COMMIT_PREFIXER_KEYBIND="$user_keybind"
    _gcp_save_config_setting "GIT_COMMIT_PREFIXER_KEYBIND" "$user_keybind" || return 1
    if [[ -o interactive ]] && (( $+builtins[zle] )); then
      zle -N git-commit-prefixer-widget
      bindkey "$user_keybind" git-commit-prefixer-widget
    fi
  fi

  print "Saved global configuration to ${cfg}"
}

# Handle `git-commit-prefixer config ...`
_gcp_cmd_config() {
  emulate -L zsh
  local subcmd="${1:-show}"
  local REPLY
  _gcp_user_config_file
  local cfg="$REPLY"

  case "$subcmd" in
    wizard|setup)
      _gcp_cmd_config_wizard
      ;;
    show)
      local use_icons prefix_style icon_style subject_format ticket_pattern ticket_position max_length project_config_path
      local -a types project_scopes
      local -A icons_classic icons_minimal prefix_brackets prefix_labels prefix_conventional descriptions
      _gcp_init_local_state

      print "Current configuration (v${_GCP_VERSION}):"
      print "  icons:           ${use_icons}"
      print "  style:           ${prefix_style}"
      print "  theme:           ${icon_style}"
      print "  format:          ${subject_format}"
      print "  ticket-pattern:  ${ticket_pattern:-(disabled)}"
      print "  ticket-position: ${ticket_position}"
      print "  max-length:      ${max_length}"
      print "  alias:           ${_GCP_ACTIVE_ALIAS:-(disabled)}"
      print "  type-aliases:    ${GIT_COMMIT_PREFIXER_TYPE_ALIASES:-false}"
      print "  config:          ${cfg}"
      if [[ -n "$project_config_path" ]]; then
        print "  repo:            ${project_config_path} (active override)"
      fi
      ;;
    preset)
      local val="${2:-}"
      local use_icons="" prefix_style="" icon_style="" subject_format=""
      _gcp_apply_preset "$val" || return 1
      GIT_COMMIT_PREFIXER_USE_ICONS="$use_icons"
      GIT_COMMIT_PREFIXER_PREFIX_STYLE="$prefix_style"
      GIT_COMMIT_PREFIXER_ICON_STYLE="$icon_style"
      GIT_COMMIT_PREFIXER_FORMAT="$subject_format"
      _gcp_save_config_setting "GIT_COMMIT_PREFIXER_USE_ICONS" "$use_icons" || return 1
      _gcp_save_config_setting "GIT_COMMIT_PREFIXER_PREFIX_STYLE" "$prefix_style" || return 1
      _gcp_save_config_setting "GIT_COMMIT_PREFIXER_ICON_STYLE" "$icon_style" || return 1
      _gcp_save_config_setting "GIT_COMMIT_PREFIXER_FORMAT" "$subject_format" || return 1
      print "Applied preset '${val}' (icons=${use_icons}, style=${prefix_style}, theme=${icon_style}) -> saved to ${cfg}"
      ;;
    style)
      local val="${2:-}"
      _gcp_validate_style "$val" || return 1
      GIT_COMMIT_PREFIXER_PREFIX_STYLE="$val"
      _gcp_save_config_setting "GIT_COMMIT_PREFIXER_PREFIX_STYLE" "$val" || return 1
      print "Updated prefix style to '${val}' (saved to ${cfg})"
      ;;
    theme)
      local val="${2:-}"
      _gcp_validate_theme "$val" || return 1
      GIT_COMMIT_PREFIXER_ICON_STYLE="$val"
      _gcp_save_config_setting "GIT_COMMIT_PREFIXER_ICON_STYLE" "$val" || return 1
      print "Updated icon theme to '${val}' (saved to ${cfg})"
      ;;
    icons)
      local val="${2:-}"
      case "$val" in
        true|on|1)   val="true" ;;
        false|off|0) val="false" ;;
      esac
      _gcp_validate_bool "$val" || return 1
      GIT_COMMIT_PREFIXER_USE_ICONS="$val"
      _gcp_save_config_setting "GIT_COMMIT_PREFIXER_USE_ICONS" "$val" || return 1
      print "Updated icons to '${val}' (saved to ${cfg})"
      ;;
    format)
      local val="${2:-}"
      if [[ -z "$val" ]]; then
        print -u2 "git-commit-prefixer: format template cannot be empty (e.g. '{icon} {prefix} {message}')"
        return 1
      fi
      GIT_COMMIT_PREFIXER_FORMAT="$val"
      _gcp_save_config_setting "GIT_COMMIT_PREFIXER_FORMAT" "$val" || return 1
      print "Updated format template to '${val}' (saved to ${cfg})"
      ;;
    ticket-pattern)
      local val="${2:-}"
      GIT_COMMIT_PREFIXER_TICKET_PATTERN="$val"
      _gcp_save_config_setting "GIT_COMMIT_PREFIXER_TICKET_PATTERN" "$val" || return 1
      if [[ -n "$val" ]]; then
        print "Updated ticket pattern to '${val}' (saved to ${cfg})"
      else
        print "Disabled automatic branch ticket detection (saved to ${cfg})"
      fi
      ;;
    ticket-position)
      local val="${2:-}"
      _gcp_validate_ticket_position "$val" || return 1
      GIT_COMMIT_PREFIXER_TICKET_POSITION="$val"
      _gcp_save_config_setting "GIT_COMMIT_PREFIXER_TICKET_POSITION" "$val" || return 1
      print "Updated ticket position to '${val}' (saved to ${cfg})"
      ;;
    max-length)
      local val="${2:-}"
      _gcp_validate_max_length "$val" || return 1
      GIT_COMMIT_PREFIXER_MAX_LENGTH="$val"
      _gcp_save_config_setting "GIT_COMMIT_PREFIXER_MAX_LENGTH" "$val" || return 1
      print "Updated max subject length to '${val}' (saved to ${cfg})"
      ;;
    type-aliases)
      local val="${2:-}"
      case "$val" in
        true|on|1)   val="true" ;;
        false|off|0) val="false" ;;
      esac
      _gcp_validate_bool "$val" || return 1
      GIT_COMMIT_PREFIXER_TYPE_ALIASES="$val"
      _gcp_save_config_setting "GIT_COMMIT_PREFIXER_TYPE_ALIASES" "$val" || return 1
      if [[ "$val" == true ]]; then
        _gcp_register_type_aliases
        print "Enabled per-type aliases (gfeat, gfix, gdocs...) -> saved to ${cfg}"
      else
        print "Disabled per-type aliases for future shells (saved to ${cfg})"
      fi
      ;;
    reset)
      GIT_COMMIT_PREFIXER_USE_ICONS="true"
      GIT_COMMIT_PREFIXER_PREFIX_STYLE="brackets"
      GIT_COMMIT_PREFIXER_ICON_STYLE="classic"
      GIT_COMMIT_PREFIXER_FORMAT='{icon} {prefix} {message}'
      GIT_COMMIT_PREFIXER_TICKET_PATTERN=""
      GIT_COMMIT_PREFIXER_TICKET_POSITION="footer"
      GIT_COMMIT_PREFIXER_MAX_LENGTH="72"
      GIT_COMMIT_PREFIXER_TYPE_ALIASES="false"
      if [[ -f "$cfg" ]]; then
        local -a kept=()
        local line
        while IFS= read -r line || [[ -n "$line" ]]; do
          case "$line" in
            GIT_COMMIT_PREFIXER_USE_ICONS=*|GIT_COMMIT_PREFIXER_PREFIX_STYLE=*|GIT_COMMIT_PREFIXER_ICON_STYLE=*|GIT_COMMIT_PREFIXER_FORMAT=*|GIT_COMMIT_PREFIXER_TICKET_PATTERN=*|GIT_COMMIT_PREFIXER_TICKET_POSITION=*|GIT_COMMIT_PREFIXER_MAX_LENGTH=*|GIT_COMMIT_PREFIXER_TYPE_ALIASES=*)
              continue
              ;;
            *)
              kept+=("$line")
              ;;
          esac
        done < "$cfg"
        if (( ${#kept} == 0 )) || [[ ${#kept} -eq 1 && "${kept[1]}" == "# git-commit-prefixer user configuration" ]]; then
          rm -f "$cfg"
        else
          print -r -l -- "${kept[@]}" > "$cfg"
        fi
      fi
      print "Reset configuration to defaults (icons=true, style=brackets, theme=classic)"
      ;;
    -h|--help|help)
      print "Usage: git-commit-prefixer config <command> [value]"
      print ""
      print "Commands:"
      print "  wizard                                 Interactive global setup wizard"
      print "  show                                   Show current configuration"
      print "  preset <brackets|conventional|gitmoji|minimal|labels>"
      print "                                         Apply a preset bundle"
      print "  style <brackets|labels|conventional>   Set prefix style"
      print "  theme <classic|minimal|none>           Set icon theme"
      print "  icons <true|false>                     Enable or disable icons"
      print "  format <template>                      Set subject format (default: '{icon} {prefix} {message}')"
      print "  ticket-pattern [regex]                 Set branch ticket regex (omit to disable)"
      print "  ticket-position <footer|scope|subject> Set where extracted tickets are placed"
      print "  max-length <n>                         Set subject length warning threshold (0=off)"
      print "  type-aliases <true|false>              Enable/disable gfeat, gfix, gdocs... aliases"
      print "  reset                                  Reset configuration to defaults"
      ;;
    *)
      print -u2 "git-commit-prefixer: unknown config command '$subcmd'"
      print -u2 "Run 'git-commit-prefixer config --help' for usage."
      return 1
      ;;
  esac
}
