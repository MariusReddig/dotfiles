{ self, inputs, ... }:
{
  flake.nixosModules.core =
    {
      pkgs,
      lib,
      ...
    }:
    let
      modules = with self.nixosModules; [
        user
        bootloader
        nix
        locale
        services
        bluetooth
      ];
    in
    {
      imports = [
        # impure: build with --impure (the nixos-update alias does)
        /etc/nixos/hardware-configuration.nix
      ]
      ++ modules;

      environment.systemPackages = with pkgs; [
        vim
        unzip
        p7zip-rar
        usbutils
        lsof
        gvfs
        libnotify
        wget
        git
        bash
        # Electron apps (legcord, signal-desktop, ...) dlopen this at runtime
        # to register their tray icon as a StatusNotifierItem; without it in
        # the ld cache they silently fail to create a tray icon at all.
        libayatana-appindicator
      ];
    };
}
