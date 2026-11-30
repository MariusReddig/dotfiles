# Hyprland: compositor on the system side, config links + helper scripts on the user side.
# chwp.nix, toggles.nix, hyprlock.nix and hypridle.nix in this folder add to the same
# homeModules.hyprland; the per-host lua config lives in modules/hosts/<host>/hyprland
# and is linked by homeModules.<host>.
{
  self,
  moduleWithSystem,
  ...
}:
{
  flake.nixosModules.hyprland =
    { pkgs, ... }:
    {
      programs.hyprland = {
        enable = true;
        package = pkgs.hyprland;
        xwayland.enable = true;
      };

      # Without this hyprlock has no /etc/pam.d/hyprlock and falls back to su's
      # PAM stack, which still works but isn't what should be authenticating a
      # lock screen.
      security.pam.services.hyprlock = {};

      environment = {
        sessionVariables.NIXOS_OZONE_WL = "1";
        sessionVariables.WLR_NO_HARDWARE_CURSORS = "1";
        systemPackages = with pkgs; [
          hyprlock
          hypridle
          hyprpolkitagent
          hyprland-protocols
          hyprshutdown
          hyprpicker
          hyprpwcenter
        ];
      };

      xdg.portal = {
        enable = true;
        extraPortals = with pkgs; [
          xdg-desktop-portal-hyprland
          xdg-desktop-portal-gtk
        ];
      };
    };

  # The host-specific part (~/.config/hypr/host-config) is linked by the host's own
  # Home Manager module, see modules/hosts/<host>/home.nix.
  flake.homeModules.hyprland = moduleWithSystem (
    { self', flakeLocation, ... }:
    {
      config,
      pkgs,
      ...
    }:
    let
      link = "${self'.packages.link-config}/bin/link-config";
    in
    {
      home.activation.linkHyprConfig = config.lib.dag.entryAfter [ "writeBoundary" ] ''
        ${link} ${flakeLocation}/modules/features/hyprland/core-config  ~/.config/hypr/core-config
        ${link} ${flakeLocation}/modules/features/hyprland/hyprland.lua ~/.config/hypr/hyprland.lua
      '';

      home.file.".config/hypr/xdph.conf".text = ''
        screencopy {
            max_fps = 60
            cursor_mode = 2
        }
      '';

      home.packages = [
        (pkgs.writeShellScriptBin "start-xdg-desktop-portal" ''
          # xdg-desktop-portal gets dbus-activated (by polkit, a panel applet,
          # etc.) before Hyprland's DISPLAY/WAYLAND_DISPLAY/GDK_BACKEND reach
          # systemd's user environment. xdg-desktop-portal-gtk then tries the
          # X11 backend with no DISPLAY set, crashes 5x in under a second and
          # hits start-limit-hit - permanently dead for the session. Since
          # nothing pins per-interface backends, the dispatcher falls back to
          # gtk for everything, including the Settings portal (color-scheme),
          # so losing it is why portal dialogs and LibreOffice render light.
          # Export the real environment first, then reset+restart through
          # systemd (not orphaned background binaries) so they're supervised
          # and recover cleanly on every login.
          dbus-update-activation-environment --systemd --all

          for unit in xdg-desktop-portal-gtk xdg-desktop-portal-hyprland xdg-desktop-portal; do
            systemctl --user reset-failed "$unit.service" 2>/dev/null
            systemctl --user restart "$unit.service"
          done
        '')
      ];
    }
  );
}
