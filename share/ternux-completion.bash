# =============================================================================
#  ternux — bash completion
#  Source this file in ~/.bashrc:  source /path/to/ternux-completion.bash
#
#  Copyright (c) 2026 Sobuj Miah (@soobujmiah)
#  Licensed under the GNU General Public License v3.0 or later.
#  https://github.com/soobujmiah/ternux
# =============================================================================

_ternux_completions() {
  local cur="${COMP_WORDS[COMP_CWORD]}"
  local prev="${COMP_WORDS[COMP_CWORD-1]}"
  local cmds="install distro app workload extension storage blender auth password mic cam update uninstall start stop restart status guest guests displays migrate job tui gui web control info doctor repair verify benchmark state profile logs backend gpu wallpaper theme backup schedule cron ssh adb service boot capabilities guides manager"
  local word=""
  local global_opts="--help -h --json --verbose --quiet --version -V"

  # Top-level: suggest commands and global options
  if [ "$COMP_CWORD" -eq 1 ]; then
    COMPREPLY=($(compgen -W "$cmds $global_opts" -- "$cur"))
    return 0
  fi

  local cmd="${COMP_WORDS[1]}"

  # Command-specific completions
  case "$cmd" in
    guest) word="list install start stop restart uninstall" ;;
    app|apps) word="list install remove" ;;
    distro) word="list search find install uninstall remove image-install shell root exec" ;;
    workload) word="list" ;;
    job) word="status cancel" ;;
    backup) word="list create restore recover remove" ;;
    schedule) word="list preview create update enable disable run cancel history remove scripts" ;;
    cron) word="status enable disable" ;;
    ssh) word="status start stop enroll" ;;
    service) word="status start stop restart serve" ;;
    boot) word="status enable disable" ;;
    migrate) word="--apply --recover" ;;
    storage) word="status list grant revoke allow-all deny-all scoped-only policy" ;;
    blender) word="status eevee-path mcp-install" ;;
    extension|ext) word="list install repair remove" ;;
    theme) word="show list set" ;;
    wallpaper) word="list current set refresh" ;;
    gpu) word="show update" ;;
    gui) word="stop" ;;
    web|control) word="--no-open" ;;
    guests|displays|capabilities|adb|benchmark) word="--json" ;;
    auth)
      if [ "$COMP_CWORD" -eq 2 ]; then
        COMPREPLY=($(compgen -W "startup migrate --json --help" -- "$cur"))
      fi
      ;;
    password)
      if [ "$COMP_CWORD" -eq 2 ]; then
        COMPREPLY=($(compgen -W "startup sudo --json --help" -- "$cur"))
      fi
      ;;
    profile)
      if [ "$COMP_CWORD" -eq 2 ]; then
        COMPREPLY=($(compgen -W "show save load list compare --json --help" -- "$cur"))
      elif [ "$COMP_CWORD" -eq 3 ]; then
        case "${COMP_WORDS[2]}" in
          save|load)
            # Suggest saved profile names
            local profiles_dir="${TERNUX_STATE_DIR:-$HOME/.local/share/ternux}/profiles"
            [ -d "$profiles_dir" ] && COMPREPLY=($(compgen -W "$(ls "$profiles_dir" 2>/dev/null)" -- "$cur"))
            ;;
        esac
      fi
      ;;
    backend)
      if [ "$COMP_CWORD" -eq 2 ]; then
        COMPREPLY=($(compgen -W "show set detect update --json --help" -- "$cur"))
      elif [ "$COMP_CWORD" -eq 3 ] && [ "${COMP_WORDS[2]}" = "set" ]; then
        COMPREPLY=($(compgen -W "auto zink virgl" -- "$cur"))
      fi
      ;;
    logs)
      if [ "$COMP_CWORD" -eq 2 ]; then
        COMPREPLY=($(compgen -W "show tail view clear list desktop session --help" -- "$cur"))
      elif [ "$COMP_CWORD" -eq 3 ] && [ "${COMP_WORDS[2]}" = "desktop" ]; then
        COMPREPLY=($(compgen -W "show tail" -- "$cur"))
      fi
      ;;
    update)
      if [ "$COMP_CWORD" -eq 2 ]; then
        COMPREPLY=($(compgen -W "run check --help" -- "$cur"))
      fi
      ;;
    install)
      if [ "$COMP_CWORD" -eq 2 ]; then
        COMPREPLY=($(compgen -W "--yes --user --locale --backend --zsh --with-dev --with-llm --with-network --with-media --with-blender --with-native-gui --native-apps --no-native-gui --all --resume --help" -- "$cur"))
      fi
      ;;
    start)
      COMPREPLY=($(compgen -W "debian db ubuntu ub kali alpine alp archlinux arch archx fedora fed opensuse suse void vsh artix art chimera chim deepin deep manjaro manj pardus par rockylinux rock adelie adel" -- "$cur"))
      ;;
    info)
      COMPREPLY=($(compgen -W "--refresh --json --help" -- "$cur"))
      ;;
    doctor|verify|state)
      COMPREPLY=($(compgen -W "--json --help" -- "$cur"))
      ;;
    stop|restart|repair|uninstall)
      COMPREPLY=($(compgen -W "--help" -- "$cur"))
      ;;
  esac
  if [ -n "$word" ] && [ "$COMP_CWORD" -eq 2 ]; then
    COMPREPLY=($(compgen -W "$word --help" -- "$cur"))
  fi
}

complete -F _ternux_completions ternux tx
