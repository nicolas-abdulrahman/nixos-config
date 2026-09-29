{ pkgs,lib, config, ... }:
  let livePath = "/etc/nixos/home/dotfiles/tmux/tmux.conf";
  in
{
  programs.tmux = {
    enable = true;
    mouse = true;
  };

  # Symlink tmux config
  xdg.configFile."tmux/tmux.conf".source =
    config.lib.file.mkOutOfStoreSymlink livePath;
}
