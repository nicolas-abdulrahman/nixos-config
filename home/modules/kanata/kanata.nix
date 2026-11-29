{ config, pkgs, ... }:

let
  toggleLayoutScript = pkgs.writeShellScript "kanata-toggle-kb-layout" ''
    hyprctl switchxkblayout all next
  '';

  kanataConfig = pkgs.writeText "kanata-user.kbd" ''
    (defcfg
      danger-enable-cmd yes
      process-unmapped-keys yes
      linux-dev /run/kanata-default/default
    )

    (defsrc
      lmet rmet esc
    )

    (defalias
      toggle-kb (cmd ${toggleLayoutScript})
      lmet-mod  (multi lmet (layer-while-held super))
      rmet-mod  (multi rmet (layer-while-held super))
    )

    (deflayer base
      @lmet-mod @rmet-mod esc
    )

    (deflayer super
      _ _ @toggle-kb
    )
  '';
in
{
  home.packages = [ pkgs.kanata-with-cmd ];

  systemd.user.services.kanata-user = {
    Unit = {
      Description = "User-level Kanata with cmd enabled";
      ConditionPathExists = "/run/kanata-default/default";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };

    Install = {
      WantedBy = [ "graphical-session.target" ];
    };

    Service = {
      ExecStart = "${pkgs.kanata-with-cmd}/bin/kanata -c ${kanataConfig}";
      Environment = "PATH=${config.home.profileDirectory}/bin:/run/current-system/sw/bin:${pkgs.bash}/bin";
      Restart = "always";
      RestartSec = 3;
    };
  };
}
