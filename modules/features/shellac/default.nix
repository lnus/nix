{ inputs, ... }:
{
  # github.com/lnus/shellac
  # user service in the graphical session: bar, wallpaper, media/brightness keys,
  # night light, launcher, notifications, session menu, idle and lock screen.
  flake.nixosModules.shellac =
    {
      options,
      lib,
      pkgs,
      ...
    }:
    let
      ipc =
        cmd:
        [
          (lib.getExe inputs.shellac.packages.${pkgs.stdenv.hostPlatform.system}.default)
          "ipc"
          "call"
        ]
        ++ (lib.splitString " " cmd);
      key = cmd: _: {
        props.allow-when-locked = true;
        content.spawn = ipc cmd;
      };
    in
    {
      imports = [ inputs.shellac.nixosModules.default ];

      config = lib.mkMerge [
        {
          programs.shellac.settings = {
            # shellac expands `~/`, not $HOME
            wallpaper.directory = "~/Pictures/Wallpapers";
            # the night light's schedule: the sun in Falun. Mode and temperature
            # are shellac's state, set from its bar.
            nightlight = {
              latitude = 60.6;
              longitude = 15.6;
            };
            # seconds without input: lock, then the screens off 5 min later
            idle = {
              lock = 600;
              screenOff = 900;
            };
          };
        }
        (lib.optionalAttrs (options.programs.niri ? wrapper) {
          # The wallpaper sits on every workspace; shellac's backdrop (a
          # blurred copy) fills the space around them in the overview.
          programs.niri.wrapper.settings.layer-rules = [
            {
              matches = [ { namespace = "^shellac-backdrop$"; } ];
              place-within-backdrop = true;
            }
          ];
          # shellac's `shot` runs a nested niri as a window (app-id and title
          # are fixed to "niri"). Open it out of the way, so it doesn't pop into
          # the layout or take focus; hosts with a second screen send it there.
          programs.niri.wrapper.settings.window-rules = [
            {
              matches = [ { app-id = "^niri$"; } ];
              open-floating = true;
              open-focused = false;
            }
          ];
          programs.niri.wrapper.binds = {
            "Mod+D" = _: {
              props.hotkey-overlay-title = "Launcher";
              content.spawn = ipc "launcher toggle";
            };
            "Mod+Shift+E" = _: {
              props.hotkey-overlay-title = "Session Menu";
              content.spawn = ipc "session toggle";
            };
            "Super+Alt+L" = _: {
              props.allow-when-locked = true;
              props.hotkey-overlay-title = "Lock the Screen";
              content.spawn = ipc "session lock";
            };
            "XF86AudioRaiseVolume" = key "volume up";
            "XF86AudioLowerVolume" = key "volume down";
            "XF86AudioMute" = key "volume mute";
            "XF86AudioMicMute" = key "mic mute";
            "XF86AudioPlay" = key "media toggle";
            "XF86AudioNext" = key "media next";
            "XF86AudioPrev" = key "media previous";
            "XF86MonBrightnessUp" = key "brightness up";
            "XF86MonBrightnessDown" = key "brightness down";
          };
        })
      ];
    };
}
