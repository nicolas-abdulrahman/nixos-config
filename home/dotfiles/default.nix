{ pkgs, hypr ? false, ... }:
{
  imports = [
    ./ai
    ./nvim
    ./tmux
    ./wezterm
    ./alacritty
    ./fish
    ./firefox
    ./i3
    ./kanata
    ./surf
    ./xdg
    ./yazi
    ./zsh
  ] ++ (if hypr then [ ./hyprland ] else []);
}
