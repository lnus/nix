{ self, ... }:
{
  # greetd + ReGreet on cage, styled from self.theme.
  flake.nixosModules.regreet =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.services.displayManager.regreet;
      c = self.theme.ui.dark;
      r = toString self.theme.radius;
      rSm = toString (self.theme.radius - 2);
      kb = self.keyboard;
    in
    {
      services.displayManager.regreet = {
        enable = true;

        theme.name = "Adwaita-dark";

        font = {
          name = self.theme.fonts.sans;
          package = self.packages.${pkgs.stdenv.hostPlatform.system}.fonts;
          size = 11;
        };

        iconTheme = {
          name = "Colloid-Purple";
          package = pkgs.colloid-icon-theme.override { colorVariants = [ "purple" ]; };
        };

        cursorTheme = {
          inherit (self.theme.cursor) name;
          package = self.theme.cursor.package pkgs;
        };

        settings = {
          skip_selection = true;
          GTK.application_prefer_dark_theme = true;
          appearance.greeting_msg = "";
          commands = {
            reboot = [
              "systemctl"
              "reboot"
            ];
            poweroff = [
              "systemctl"
              "poweroff"
            ];
          };
          widget.clock = {
            format = "%a %d %b  %H:%M";
            timezone = self.timezone;
          };
        };

        extraCss = ''
          window {
            background-color: ${c.background};
            color: ${c.text};
            font-family: "${self.theme.fonts.sans}", sans-serif;
          }

          frame.background {
            background-color: ${c.surface};
            border: 1px solid ${c.border};
            border-radius: ${r}px;
          }

          label {
            color: ${c.text};
          }

          entry,
          passwordentry,
          combobox button.combo {
            background-color: ${c.raised};
            color: ${c.text};
            border: 1px solid ${c.border};
            border-radius: ${rSm}px;
            box-shadow: none;
          }

          entry:focus-within,
          passwordentry:focus-within {
            border-color: ${c.accent};
            outline: none;
          }

          button {
            background-image: none;
            background-color: ${c.raised};
            color: ${c.text};
            border: 1px solid ${c.border};
            border-radius: ${rSm}px;
            box-shadow: none;
          }

          button:hover {
            border-color: ${c.muted};
          }

          button.suggested-action {
            background-color: ${c.accent};
            color: ${c.on-accent};
            border-color: ${c.accent};
            font-weight: 600;
          }

          button.destructive-action {
            background-color: ${c.surface};
            color: ${c.error};
            border-color: ${c.border};
          }

          button.destructive-action:hover {
            background-color: alpha(${c.error}, 0.16);
            border-color: ${c.error};
          }

          popover contents {
            background-color: ${c.surface};
            border: 1px solid ${c.border};
            border-radius: ${r}px;
          }
        '';
      };

      # Point regreet at NixOS's generated wayland-sessions (niri.desktop),
      # and hand cage the shared xkb + cursor settings.
      services.greetd.settings.default_session.command = lib.concatStringsSep " " [
        "${lib.getExe' pkgs.coreutils "env"}"
        "XDG_DATA_DIRS=${config.services.displayManager.sessionData.desktops}/share:/run/current-system/sw/share"
        "XKB_DEFAULT_LAYOUT=${kb.layout}"
        "XKB_DEFAULT_VARIANT=${kb.variant}"
        "XKB_DEFAULT_OPTIONS=${kb.options}"
        "XCURSOR_THEME=${self.theme.cursor.name}"
        "XCURSOR_SIZE=${toString self.theme.cursor.size}"
        "${pkgs.dbus}/bin/dbus-run-session"
        "${lib.getExe pkgs.cage}"
        (lib.escapeShellArgs cfg.cageArgs)
        "--"
        "${lib.getExe cfg.package}"
      ];
    };
}
