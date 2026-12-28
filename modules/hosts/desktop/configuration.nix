{
  self,
  inputs,
  moduleWithSystem,
  ...
}:
let
  username = "marius";
  hostname = "desktop";
in
{
  # drives.nix in this folder adds to the same module
  flake.nixosModules.desktopConfiguration = moduleWithSystem (
    { self', ... }:
    { pkgs, lib, ... }:
    {
      _module.args = {
        inherit hostname username;
      };
      nixpkgs.hostPlatform = "x86_64-linux";
      system.stateVersion = "24.11"; # don't remove for compatibility
      networking.hostName = "${username}-${hostname}";

      documentation.nixos.enable = false;

      environment.systemPackages = (
        with pkgs;
        [
          wget
          git
          bash
        ]
      );

      # ============== home-manager =============== #
      home-manager.users.${username} =
        { ... }:
        {
          imports = with self.homeModules; [
            packages
            games
            zsh
            nvim
            tmux
            obs
            eza
            zathura
            firefox
            fuzzel
            kitty
            pferd
            zoxide
            fzf
            stylix
            wallust
            oh-my-posh
            superfile
            balatro
            mhgurecomp
            hyprland
            quickshell
            desktop
          ];

          programs.mhgurecomp = {
            enable = true;
            gameDataDir = "/run/media/${username}/sdb1/Switch-Games/Games/MHGU/extracted";
            baseNsp = "/run/media/${username}/sdb1/Switch-Games/Games/MHGU/Monster Hunter Generations Ultimate (NSP)(Base Game) ROMSLAB.nsp";
            updateNsp = "/run/media/${username}/sdb1/Switch-Games/Games/MHGU/Monster Hunter Generations Ultimate [0100770008DD8800][v262144].nsp";
            keysFile = "/home/${username}/.local/share/eden/keys/prod.keys";
            saveDir = "/run/media/${username}/sdb1/Switch-Games/Games/MHGU/Backup";
          };

          home.stateVersion = "24.11"; # don't remove for compatibility
        };
    }
  );
}
