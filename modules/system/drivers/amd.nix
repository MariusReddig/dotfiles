{ self, inputs, ... }:
{
  flake.nixosModules.amd =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      environment.systemPackages = [
        pkgs.vulkan-tools
      ];

      boot.initrd.kernelModules = [ "amdgpu" ];

      # for Wayland
      services.xserver.enable = true;
      services.xserver.videoDrivers = [ "amdgpu" ];
      # xserver.nix unconditionally throws xterm into environment.systemPackages
      # whenever xserver is enabled; unused under Hyprland (kitty is the terminal).
      services.xserver.excludePackages = [ pkgs.xterm ];

      hardware = {
        graphics = {
          enable = true;
          extraPackages = with pkgs; [
            mesa
          ];
        };
        amdgpu = {
          initrd.enable = true;
          opencl.enable = true;
        };
      };
      systemd = {
        tmpfiles.rules = [
          "L+    /opt/rocm   -    -    -     -    ${pkgs.rocmPackages.clr}"
        ];
      };
    };
}
