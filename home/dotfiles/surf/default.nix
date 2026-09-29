{ pkgs, lib, config, ... }:

let
  tabbedRaw = pkgs.tabbed.override {
    customConfig = builtins.readFile ./tabbed-config.h;
  };

  tabbedPkg = pkgs.symlinkJoin {
    name = "tabbed-wrapped";
    paths = [ tabbedRaw ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/tabbed \
        --prefix PATH : ${lib.makeBinPath [ pkgs.dmenu pkgs.xorg.xprop pkgs.xorg.xwininfo pkgs.gnugrep pkgs.gnused pkgs.findutils pkgs.coreutils ]}
    '';
  };

  surfSearch = pkgs.writeShellScriptBin "surf-search" ''
    winid="''${1:-$(xprop -root _NET_ACTIVE_WINDOW 2>/dev/null | awk '{print $NF}')}"
    query=$(echo "" | ${pkgs.dmenu}/bin/dmenu -p "Search (DuckDuckGo):" -w "$winid")
    [ -z "$query" ] && exit 0

    # If it is a URL with protocol or domain name without spaces
    if echo "$query" | ${pkgs.gnugrep}/bin/grep -qE '^https?://' || \
       (! echo "$query" | ${pkgs.gnugrep}/bin/grep -q ' ' && echo "$query" | ${pkgs.gnugrep}/bin/grep -qE '\.[a-zA-Z]{2,}(/.*)?$'); then
      url="$query"
    else
      encoded=$(${pkgs.python3}/bin/python3 -c "import urllib.parse, sys; print(urllib.parse.quote(sys.argv[1]))" "$query")
      url="https://duckduckgo.com/?q=$encoded"
    fi

    ${pkgs.xorg.xprop}/bin/xprop -id "$winid" -f _SURF_GO 8u -set _SURF_GO "$url"
  '';

  surfGo = pkgs.writeShellScriptBin "surf-go" ''
    winid="''${1:-$(xprop -root _NET_ACTIVE_WINDOW 2>/dev/null | awk '{print $NF}')}"
    cur_uri=$(${pkgs.xorg.xprop}/bin/xprop -id "$winid" _SURF_URI 2>/dev/null | \
      ${pkgs.gnused}/bin/sed -e 's/^_SURF_URI(UTF8_STRING) = "\(.*\)"/\1/' -e 's/\\\(.\)/\1/g')
    query=$(echo "$cur_uri" | ${pkgs.dmenu}/bin/dmenu -p "Go:" -w "$winid")
    [ -z "$query" ] && exit 0

    if echo "$query" | ${pkgs.gnugrep}/bin/grep -qE '^https?://' || \
       (! echo "$query" | ${pkgs.gnugrep}/bin/grep -q ' ' && echo "$query" | ${pkgs.gnugrep}/bin/grep -qE '\.[a-zA-Z]{2,}(/.*)?$'); then
      url="$query"
    else
      encoded=$(${pkgs.python3}/bin/python3 -c "import urllib.parse, sys; print(urllib.parse.quote(sys.argv[1]))" "$query")
      url="https://duckduckgo.com/?q=$encoded"
    fi

    ${pkgs.xorg.xprop}/bin/xprop -id "$winid" -f _SURF_GO 8u -set _SURF_GO "$url"
  '';

  surfConfigMenu = pkgs.writeShellScriptBin "surf-config-menu" ''
    winid="''${1:-$(xprop -root _NET_ACTIVE_WINDOW 2>/dev/null | awk '{print $NF}')}"
    options="1. NixOS Surf Module (/etc/nixos/home/dotfiles/surf/default.nix)\n2. Tabbed Keybindings (/etc/nixos/home/dotfiles/surf/tabbed-config.h)\n3. Surf Keybindings (/etc/nixos/home/dotfiles/surf/surf-config.h)\n4. Bookmarks (~/.surf/bookmarks)\n5. Custom CSS (~/.surf/styles/default.css)\n6. Custom JS (~/.surf/script.js)"

    choice=$(printf "$options" | ${pkgs.dmenu}/bin/dmenu -l 6 -p "Surf Config:" -w "$winid")
    [ -z "$choice" ] && exit 0

    case "$choice" in
      1*) target="/etc/nixos/home/dotfiles/surf/default.nix" ;;
      2*) target="/etc/nixos/home/dotfiles/surf/tabbed-config.h" ;;
      3*) target="/etc/nixos/home/dotfiles/surf/surf-config.h" ;;
      4*) target="$HOME/.surf/bookmarks" ;;
      5*) target="$HOME/.surf/styles/default.css" ;;
      6*) target="$HOME/.surf/script.js" ;;
      *) exit 0 ;;
    esac

    mkdir -p "$(dirname "$target")"
    touch "$target"

    editor="''${EDITOR:-nvim}"
    if [ -n "$TERMINAL" ]; then
      $TERMINAL -e "$editor" "$target" &
    elif command -v st >/dev/null 2>&1; then
      st -e "$editor" "$target" &
    elif command -v wezterm >/dev/null 2>&1; then
      wezterm start -- "$editor" "$target" &
    elif command -v alacritty >/dev/null 2>&1; then
      alacritty -e "$editor" "$target" &
    else
      xdg-open "$target" &
    fi
  '';

  surfBookmark = pkgs.writeShellScriptBin "surf-bookmark" ''
    action="''${1:-open}"
    winid="''${2:-$(xprop -root _NET_ACTIVE_WINDOW 2>/dev/null | awk '{print $NF}')}"
    bookmark_file="$HOME/.surf/bookmarks"
    mkdir -p "$(dirname "$bookmark_file")"
    touch "$bookmark_file"

    if [ "$action" = "add" ]; then
      cur_uri=$(${pkgs.xorg.xprop}/bin/xprop -id "$winid" _SURF_URI 2>/dev/null | \
        ${pkgs.gnused}/bin/sed -e 's/^_SURF_URI(UTF8_STRING) = "\(.*\)"/\1/' -e 's/\\\(.\)/\1/g')
      title=$(${pkgs.xorg.xprop}/bin/xprop -id "$winid" WM_NAME 2>/dev/null | \
        ${pkgs.gnused}/bin/sed -e 's/^WM_NAME(UTF8_STRING) = "\(.*\)"/\1/' -e 's/\\\(.\)/\1/g')
      if [ -n "$cur_uri" ]; then
        if ! ${pkgs.gnugrep}/bin/grep -Fxq "$cur_uri | $title" "$bookmark_file"; then
          echo "$cur_uri | $title" >> "$bookmark_file"
          ${pkgs.libnotify}/bin/notify-send "Surf" "Saved bookmark: $cur_uri" 2>/dev/null || true
        fi
      fi
    elif [ "$action" = "open" ]; then
      entry=$(cat "$bookmark_file" | ${pkgs.dmenu}/bin/dmenu -l 10 -p "Bookmark:" -w "$winid")
      [ -z "$entry" ] && exit 0
      url=$(echo "$entry" | awk -F' \\| ' '{print $1}')
      [ -n "$url" ] && ${pkgs.xorg.xprop}/bin/xprop -id "$winid" -f _SURF_GO 8u -set _SURF_GO "$url"
    fi
  '';

  surfPkg = pkgs.surf.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      cp ${./surf-config.h} ./config.h
    '';
    preFixup = (old.preFixup or "") + ''
      gappsWrapperArgs+=(
        --prefix PATH : ${lib.makeBinPath [ surfSearch surfGo surfConfigMenu surfBookmark pkgs.dmenu pkgs.xorg.xprop pkgs.python3 ]}
      )
    '';
  });

  surfWrapper = pkgs.writeShellScriptBin "surf" ''
    xidfile="''${XDG_RUNTIME_DIR:-/tmp}/tabbed-surf.xid"
    uri="''${1:-https://duckduckgo.com}"

    runtabbed() {
      ${tabbedPkg}/bin/tabbed -dn tabbed-surf -r 2 ${surfPkg}/bin/surf -e "" "$uri" >"$xidfile" 2>/dev/null &
    }

    if [ ! -r "$xidfile" ]; then
      runtabbed
    else
      xid=$(cat "$xidfile" 2>/dev/null)
      if [ -n "$xid" ] && ${pkgs.xorg.xprop}/bin/xprop -id "$xid" >/dev/null 2>&1; then
        ${surfPkg}/bin/surf -e "$xid" "$uri" >/dev/null 2>&1 &
      else
        runtabbed
      fi
    fi
  '';

  surfStandalone = pkgs.writeShellScriptBin "surf-standalone" ''
    exec ${surfPkg}/bin/surf "$@"
  '';

in
{
  home.packages = [
    tabbedPkg
    surfWrapper
    surfStandalone
    surfSearch
    surfGo
    surfConfigMenu
    surfBookmark
    pkgs.dmenu
    pkgs.xorg.xprop
    pkgs.xorg.xwininfo
  ];

  xdg.desktopEntries.surf = {
    name = "Surf";
    genericName = "Web Browser";
    comment = "Suckless surf browser with tabs";
    exec = "surf %U";
    terminal = false;
    categories = [ "Network" "WebBrowser" ];
    mimeType = [ "text/html" "text/xml" "application/xhtml+xml" "x-scheme-handler/http" "x-scheme-handler/https" ];
  };
}
