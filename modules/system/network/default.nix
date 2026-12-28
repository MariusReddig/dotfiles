{ self, ... }: {
  flake.nixosModules.networking =
    { pkgs, ... }:
    {
      # Certs for eg KIT-internet
      security.pki.certificateFiles = [ "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt" ];

      networking.nameservers = [
        "1.1.1.1"
        "1.0.0.1"
      ];

      imports = with self.nixosModules; [
        firewall
        networkmanager
      ];
    };
}
