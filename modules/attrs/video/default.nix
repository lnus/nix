{ self, ... }:
{
  flake.nixosModules.video =
    { pkgs, ... }:
    {
      imports = with self.nixosModules; [
        obs-studio
        mpv
        yt-dlp
      ];

      environment.systemPackages = with pkgs; [
        losslesscut
        streamlink
        v4l-utils
        cameractrls-gtk4
      ];
    };
}
