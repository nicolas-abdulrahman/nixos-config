{ config, lib, pkgs, ... }:

{
  options = {
    server = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable server services and NGINX routing.";
    };
  };

  config = lib.mkIf config.server {
    services.nginx = {
      enable = config.server;
      appendHttpConfig = ''
        include /etc/nixos/hosts/modules/nginx/*.conf;
      '';
    };

    networking.firewall.allowedTCPPorts = [ 80 443 ];
  };
}
