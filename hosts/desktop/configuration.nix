{ pkgs, lib, ... }:
{
    imports = [
      ./hardware-configuration.nix
      ./boot.nix
    ];
    desktop = true;
    docker = true;
    services.envfs.enable = true;
    services.postgresql = {
      enable = true;
      package = pkgs.postgresql_16;
      enableTCPIP = true;
      authentication = pkgs.lib.mkOverride 10 ''
        # TYPE  DATABASE        USER            ADDRESS                 METHOD
        local   all             all                                     trust
        host    all             all             127.0.0.1/32            trust
        host    all             all             ::1/128                 trust
      '';
      ensureDatabases = [ "nick" ];
      ensureUsers = [
        {
          name = "nick";
          ensureClauses.superuser = true;
        }
      ];
    };
    programs.steam = {
      enable = true;
      remotePlay.openFirewall = true;
      dedicatedServer.openFirewall = true;
    };
}
