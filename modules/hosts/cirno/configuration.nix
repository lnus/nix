{ self, ... }: {
  flake.nixosModules.cirnoConfiguration =
    { ... }:
    {
      imports = [
        self.nixosModules.cirnoHardware
      ]
      ++ (with self.nixosModules; [
        coreBoot
        coreLocale
        coreUser
        coreNixSettings
        network
        bluetooth
        audio
        driversAmd
        theming
        quiet-boot

        helix
        zed
        niri
        noctalia-greeter
        noctalia
        shellac
        firefox
        ghostty
        fonts
        fcitx5
        zk
        udiskie
        jujutsu
        git
        librepods
        vesktop
        chatterino
        mpv
        yt-dlp

        # domain bundles (modules/attrs/)
        ai
        gaming
      ]);

      networking.hostName = "cirno";

      # This driver conflicts and borks the trackpad
      boot.blacklistedKernelModules = [ "elan_i2c" ];

      services.tuned.enable = true;
      services.upower.enable = true;

      programs._1password-gui.enable = true;
      programs._1password.enable = true;
      programs.localsend.enable = true;

      virtualisation.vmVariant = {
        virtualisation = {
          memorySize = 4096;
          cores = 4;
          qemu.options = [
            "-vga none"
            "-device virtio-vga-gl"
            "-display gtk,gl=on"
          ];
        };
      };

      system.stateVersion = "26.05";
    };
}
