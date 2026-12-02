{ self, ... }:
{
  perSystem =
    { pkgs, ... }:
    {
      packages.game-jail = pkgs.writeShellApplication {
        name = "game-jail";
        runtimeInputs = [
          pkgs.bubblewrap
          pkgs.coreutils
          pkgs.gnused
        ];
        text = ''
          usage() {
            cat <<'EOF'
          usage: game-jail [OPTIONS] [--] COMMAND...

          Run COMMAND inside a bubblewrap sandbox with a persistent per-game home dir.
          Works as a Lutris "Command prefix" or standalone.

          Options:
            -n, --name NAME     jail folder name under DIR (default: auto-detected from
                                WINEPREFIX, GAME_DIRECTORY, or current directory)
            -d, --dir DIR       jail root directory (default: ~/Games/.jails)
            -o, --offline       unshare network namespace (no internet/LAN access)
            -b, --bind PATH     extra read-write host path to expose (repeatable)
            -r, --ro-bind PATH  extra read-only host path to expose (repeatable)
            -h, --help          show this help
          EOF
          }

          name=""
          jail_root="$HOME/Games/.jails"
          offline=0
          extra_rw=()
          extra_ro=()

          while [ $# -gt 0 ]; do
            case "$1" in
              -n|--name)
                [ $# -ge 2 ] || { echo "game-jail: $1 requires an argument" >&2; exit 2; }
                name="$2"
                shift 2
                ;;
              -d|--dir)
                [ $# -ge 2 ] || { echo "game-jail: $1 requires an argument" >&2; exit 2; }
                jail_root="$2"
                shift 2
                ;;
              -o|--offline)
                offline=1
                shift
                ;;
              -b|--bind)
                [ $# -ge 2 ] || { echo "game-jail: $1 requires an argument" >&2; exit 2; }
                extra_rw+=("$2")
                shift 2
                ;;
              -r|--ro-bind)
                [ $# -ge 2 ] || { echo "game-jail: $1 requires an argument" >&2; exit 2; }
                extra_ro+=("$2")
                shift 2
                ;;
              -h|--help)
                usage
                exit 0
                ;;
              --)
                shift
                break
                ;;
              -*)
                echo "game-jail: unknown option: $1" >&2
                usage >&2
                exit 2
                ;;
              *)
                break
                ;;
            esac
          done

          if [ $# -eq 0 ]; then
            usage >&2
            exit 2
          fi

          sanitize_name() {
            local cleaned
            cleaned="$(printf '%s' "$1" | tr -cs '[:alnum:]._-' '-' | sed 's/^[.-]*//; s/[.-]*$//')"
            printf '%s' "''${cleaned:-default}"
          }

          derive_name() {
            local candidate=""
            if [ -n "''${WINEPREFIX:-}" ]; then
              candidate="$(basename "$WINEPREFIX")"
              case "$candidate" in
                pfx|prefix|.wine)
                  if [ -n "''${GAME_DIRECTORY:-}" ]; then
                    candidate="$(basename "$GAME_DIRECTORY")"
                  else
                    candidate="$(basename "$(dirname "$WINEPREFIX")")"
                  fi
                  ;;
              esac
            elif [ -n "''${GAME_DIRECTORY:-}" ]; then
              candidate="$(basename "$GAME_DIRECTORY")"
            else
              candidate="$(basename "$PWD")"
            fi
            sanitize_name "$candidate"
          }

          if [ -z "$name" ]; then
            name="$(derive_name)"
          else
            name="$(sanitize_name "$name")"
          fi

          real_home="$(realpath -m "$HOME")"
          jail_root="$(realpath -m "$jail_root")"
          jail_home="$jail_root/$name"

          if [ "$jail_home" = "$real_home" ]; then
            echo "game-jail: refusing to use real HOME as jail directory" >&2
            exit 2
          fi

          mkdir -p "$jail_home"

          args=(
            --die-with-parent
            --new-session
            --unshare-pid
            --unshare-uts
            --unshare-cgroup-try
            --proc /proc
            --dev /dev
            --tmpfs /tmp
            --ro-bind /nix/store /nix/store
            --ro-bind /etc /etc
            --ro-bind /sys /sys
          )

          if [ "$offline" -eq 1 ]; then
            args+=(--unshare-net)
          fi

          # Preserve host or outer FHS (e.g. Lutris buildFHSEnv) system trees
          for p in /usr /bin /sbin /lib /lib64 /lib32; do
            if [ -L "$p" ]; then
              args+=(--symlink "$(readlink "$p")" "$p")
            elif [ -d "$p" ]; then
              args+=(--ro-bind "$p" "$p")
            fi
          done

          # Propagate /.host-etc and any FHS submounts under /etc and /nix/store
          # (bwrap --ro-bind is non-recursive, so nested runs inside buildFHSEnv
          # otherwise lose /.host-etc symlinks like /etc/passwd and glibc's ld.so.cache)
          if [ -e /.host-etc ]; then
            args+=(--ro-bind /.host-etc /.host-etc)
          fi

          while read -r _ _ _ _ mp _; do
            case "$mp" in
              /etc/*|/nix/store/*)
                if [ -e "$mp" ]; then
                  args+=(--ro-bind "$mp" "$mp")
                fi
                ;;
            esac
          done < /proc/self/mountinfo

          # Selective /run binds (never bind all of /run or /run/user/$UID)
          for p in /run/opengl-driver /run/opengl-driver-32 /run/current-system /run/systemd/resolve /run/nscd /run/udev; do
            if [ -e "$p" ]; then
              args+=(--ro-bind "$p" "$p")
            fi
          done

          # GPU, NVIDIA, Wine ntsync, and controllers
          for p in /dev/dri /dev/ntsync /dev/input; do
            if [ -e "$p" ]; then
              args+=(--dev-bind "$p" "$p")
            fi
          done

          shopt -s nullglob
          for dev in /dev/nvidia*; do
            args+=(--dev-bind "$dev" "$dev")
          done
          shopt -u nullglob

          # Wayland and PipeWire/PulseAudio sockets only (no D-Bus, niri, ssh/gpg, 1Password)
          runtime_dir="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
          args+=(--dir "$runtime_dir")

          if [ -n "''${WAYLAND_DISPLAY:-}" ]; then
            wayland_sock="$WAYLAND_DISPLAY"
            case "$wayland_sock" in
              /*) ;;
              *) wayland_sock="$runtime_dir/$wayland_sock" ;;
            esac
            if [ -S "$wayland_sock" ]; then
              args+=(--bind "$wayland_sock" "$wayland_sock")
            fi
          fi

          for sock in "$runtime_dir/pipewire-0" "$runtime_dir/pulse"; do
            if [ -e "$sock" ]; then
              args+=(--bind "$sock" "$sock")
            fi
          done

          # Active XWayland/X11 socket only (needed by most Wine/Proton games)
          if [ -n "''${DISPLAY:-}" ]; then
            xnum="''${DISPLAY#*:}"
            xnum="''${xnum%%.*}"
            if [ -n "$xnum" ] && [ -S "/tmp/.X11-unix/X$xnum" ]; then
              args+=(--bind "/tmp/.X11-unix/X$xnum" "/tmp/.X11-unix/X$xnum")
            fi
          fi

          # Shadow real HOME with the persistent per-game jail directory
          args+=(--bind "$jail_home" "$real_home")

          if [ -n "''${XAUTHORITY:-}" ] && [ -r "$XAUTHORITY" ]; then
            args+=(--ro-bind "$XAUTHORITY" "$XAUTHORITY")
          fi

          # Read-only access to Lutris runners/runtimes and Proton if present
          for p in \
            "$real_home/.local/share/lutris/runners" \
            "$real_home/.local/share/lutris/runtime" \
            "$real_home/.local/share/Steam/compatibilitytools.d" \
            "''${PROTONPATH:-}"
          do
            if [ -n "$p" ] && [ -e "$p" ]; then
              rp="$(realpath -m "$p")"
              if [ "$rp" != "$real_home" ]; then
                args+=(--ro-bind "$rp" "$rp")
              fi
            fi
          done

          # Layer an ephemeral copy-on-write overlay over host's ~/.local/share/umu so
          # offline jails share steamrt3/steamrt4 and umu / pressure-vessel can write
          # umu.lock, .installed.ok.tmp, and var/ on the same filesystem without ever
          # modifying the host runtime.
          if [ -d "$real_home/.local/share/umu" ]; then
            mkdir -p "$jail_home/.local/share/umu"
            args+=(
              --overlay-src "$real_home/.local/share/umu"
              --tmp-overlay "$real_home/.local/share/umu"
              --setenv UMU_RUNTIME_UPDATE 0
            )
          fi

          is_safe_auto_bind() {
            local target="$1"
            [ -n "$target" ] || return 1
            case "$target" in
              /|/home|/tmp|/tmp/*|/run|/run/*|/dev|/dev/*|/proc|/proc/*|/sys|/sys/*|/etc|/etc/*|/nix|/nix/*|/usr|/usr/*|/bin|/sbin|/lib|/lib64|/lib32)
                return 1
                ;;
            esac
            [ "$target" != "$real_home" ] || return 1
            [ "$target" != "$jail_home" ] || return 1
            # Never expose the jail root (and other games' jails)
            case "$jail_home/" in
              "$target/"*) return 1 ;;
            esac
            return 0
          }

          rw_binds=()
          add_rw() {
            local target="$1"
            local existing
            for existing in "''${rw_binds[@]}"; do
              [ "$existing" = "$target" ] && return 0
            done
            rw_binds+=("$target")
          }

          if [ -n "''${WINEPREFIX:-}" ] && [ -e "$WINEPREFIX" ]; then
            rp="$(realpath -m "$WINEPREFIX")"
            if is_safe_auto_bind "$rp"; then
              add_rw "$rp"
            fi
          fi

          if [ -n "''${GAME_DIRECTORY:-}" ] && [ -e "$GAME_DIRECTORY" ]; then
            rp="$(realpath -m "$GAME_DIRECTORY")"
            if is_safe_auto_bind "$rp"; then
              add_rw "$rp"
            fi
          fi

          real_pwd="$(realpath -m "$PWD")"
          case "$real_pwd/" in
            "$real_home/.local/share/lutris/"*) ;;
            *)
              if is_safe_auto_bind "$real_pwd"; then
                add_rw "$real_pwd"
              fi
              ;;
          esac

          for p in "''${rw_binds[@]}"; do
            args+=(--bind "$p" "$p")
          done

          for p in "''${extra_ro[@]}"; do
            rp="$(realpath -m "$p")"
            args+=(--ro-bind "$rp" "$rp")
          done

          for p in "''${extra_rw[@]}"; do
            rp="$(realpath -m "$p")"
            args+=(--bind "$rp" "$rp")
          done

          chdir_target="$real_home"
          for p in "''${rw_binds[@]}" "''${extra_rw[@]}" "''${extra_ro[@]}"; do
            rp="$(realpath -m "$p")"
            case "$real_pwd/" in
              "$rp/"*)
                chdir_target="$real_pwd"
                break
                ;;
            esac
          done

          args+=(
            --chdir "$chdir_target"
            --unsetenv DBUS_SESSION_BUS_ADDRESS
            --unsetenv SSH_AUTH_SOCK
            --unsetenv GPG_AGENT_INFO
            --unsetenv NIRI_SOCKET
          )

          exec bwrap "''${args[@]}" -- "$@"
        '';
      };
    };

  flake.nixosModules.game-jail =
    { pkgs, ... }:
    {
      environment.systemPackages = [
        self.packages.${pkgs.stdenv.hostPlatform.system}.game-jail
      ];
    };
}
