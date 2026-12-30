{ self, inputs, ... }:
{
  flake.nixosModules.gnome-keyring =
    { pkgs, ... }:
    {
      environment.systemPackages = with pkgs; [
        libsecret
        gcr_4
        gnome-keyring
        seahorse
      ];

      services.gnome.gnome-keyring.enable = true;
      security.pam.services.sddm.enableGnomeKeyring = true;
      programs.seahorse.enable = true;
    };
}
