{ pkgs, config, ... }:

let
  username = config.home.username;
  term = if username == "nasr" then "alacritty" else "wezterm";

  # --always-new-process matters: without it `wezterm start` can return
  # immediately by handing off to an existing instance, and the portal
  # would read an empty result.
  termCmd =
    if username == "nasr"
    then "${pkgs.alacritty}/bin/alacritty --class yazi-picker -e"
    else "${pkgs.wezterm}/bin/wezterm start --always-new-process --class yazi-picker --";

    yaziPicker = pkgs.writeShellScript "yazi-picker" ''
    # Args from the portal: multiple directory save path out debug
    multiple="$1"; directory="$2"; save="$3"; path="$4"; out="$5"; debug="$6"

    log=/tmp/yazi-picker.log
    echo "--- $(date +%T) save=$save dir=$directory multiple=$multiple path=$path" >> "$log"

    cache="''${XDG_CACHE_HOME:-$HOME/.cache}/yazi/last-picker-dir"
    mkdir -p "$(dirname "$cache")"

    chooser="$(mktemp)"
    cwdfile="$(mktemp)"
    trap 'rm -f "$chooser" "$cwdfile"' EXIT

    : > "$out"   # empty output = cancelled

    # Start dir: last used > app's suggestion > $HOME
    start_dir=""
    [ -f "$cache" ] && start_dir="$(cat "$cache")"
    [ -d "$start_dir" ] || start_dir="$(dirname "$path")"
    [ -d "$start_dir" ] || start_dir="$HOME"

    remember() {
      [ -n "$1" ] && [ -d "$1" ] && printf '%s' "$1" > "$cache"
    }

    if [ "$save" = "1" ]; then
      name="$(basename "$path")"

      # The plugin reads these two variables; it writes the final path
      # into $chooser and quits when you confirm the name
      ${termCmd} ${pkgs.coreutils}/bin/env \
        YAZI_SAVE_NAME="$name" YAZI_SAVE_CHOOSER="$chooser" \
        ${pkgs.yazi}/bin/yazi "$start_dir" \
        --chooser-file="$chooser" --cwd-file="$cwdfile"

      chosen="$(head -n1 "$chooser" 2>/dev/null)"
      cwd="$(cat "$cwdfile" 2>/dev/null)"
      echo "chosen=$chosen cwd=$cwd" >> "$log"

      target=""
      if [ -n "$chosen" ]; then
        if [ -d "$chosen" ]; then target="$chosen/$name"; else target="$chosen"; fi
      fi

      if [ -n "$target" ]; then
        printf '%s\n' "$target" > "$out"
        remember "$(dirname "$target")"
      else
        remember "$cwd"
      fi

    else
      ${termCmd} ${pkgs.yazi}/bin/yazi "$start_dir" \
        --chooser-file="$chooser" --cwd-file="$cwdfile"

      chosen="$(cat "$chooser" 2>/dev/null)"
      cwd="$(cat "$cwdfile" 2>/dev/null)"

      if [ -n "$chosen" ]; then
        first="$(printf '%s\n' "$chosen" | head -n1)"
        if [ -d "$first" ]; then remember "$first"; else remember "$(dirname "$first")"; fi
      else
        remember "$cwd"
      fi

      if [ "$directory" = "1" ]; then
        if [ -n "$chosen" ]; then
          printf '%s\n' "$chosen" > "$out"
        elif [ -n "$cwd" ]; then
          printf '%s\n' "$cwd" > "$out"
        fi
      elif [ "$multiple" = "1" ]; then
        printf '%s\n' "$chosen" > "$out"
      else
        printf '%s\n' "$chosen" | head -n1 > "$out"
      fi
    fi
  '';

in
{
  home.packages = with pkgs; [
    imv
    xdg-desktop-portal-termfilechooser
  ];

  # =========================================================================
  # 1. FILE PICKERS (Portals) - Intercepts Ctrl+O / Upload File popups
  # =========================================================================
  xdg.portal = {
    enable = true;
    extraPortals = [
      pkgs.xdg-desktop-portal-hyprland
      pkgs.xdg-desktop-portal-termfilechooser
    ];
    config = {
      common = {
        default = [ "hyprland" ];
        "org.freedesktop.impl.portal.FileChooser" = [ "termfilechooser" ];
      };
      hyprland = {
        default = [ "hyprland" ];
        "org.freedesktop.impl.portal.FileChooser" = [ "termfilechooser" ];
      };
    };
  };

  # Config file telling termfilechooser to run your script
  xdg.configFile."xdg-desktop-portal-termfilechooser/config".text = ''
    [filechooser]
    cmd=${yaziPicker}
    default_dir=$HOME
    create_help_file=0
    open_mode=last
    save_mode=suggested
  '';

  # =========================================================================
  # 2. DEFAULT APPS (MIME) - Controls clicking folders and opening files
  # =========================================================================
  xdg.desktopEntries.yazi-wezterm = {
    name = "Yazi (Wezterm)";
    exec = "${term} start -- yazi %u";
    icon = "yazi";
    terminal = false;
    mimeType = [ "inode/directory" ];
  };

  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "application/pdf" = "okular.desktop";
      "text/html" = "firefox.desktop";
      "x-scheme-handler/http" = "firefox.desktop";
      "x-scheme-handler/https" = "firefox.desktop";
      "application/x-extension-htm" = "firefox.desktop";
      "application/x-extension-html" = "firefox.desktop";
      "image/png" = "imv.desktop";
      "image/jpeg" = "imv.desktop";
      "image/webp" = "imv.desktop";
      "video/mp4" = "vlc.desktop";
      "inode/directory" = "yazi-wezterm.desktop";
    };
  };
}
