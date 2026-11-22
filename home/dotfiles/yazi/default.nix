{ pkgs, ... }:
let
  dragon = "${pkgs.dragon-drop}/bin/dragon-drop";

  # Drag OUT.
  #   no args        -> current folder ($PWD)
  #   1 file/folder  -> a single entry
  #   2+ items       -> a single combined entry (-A)
  dragOut = pkgs.writeShellScript "yazi-drag-out" ''
    log=/tmp/yazi-drag.log
    {
      echo "pwd=$PWD"
      echo "argc=$#"
      for a in "$@"; do printf 'arg: %q\n' "$a"; done
    } > "$log"

    sq="'"
    files=()
    for a in "$@"; do
      p="$a"
      p="''${p#file://}"
      p="''${p#"$sq"}"
      p="''${p%"$sq"}"
      if [ -e "$p" ]; then
        files+=("$p")
      else
        echo "missing: $p" >> "$log"
      fi
    done

    if [ ''${#files[@]} -gt 1 ]; then
      exec ${dragon} -x -A -T "''${files[@]}" 2>>"$log"
    elif [ ''${#files[@]} -eq 1 ]; then
      exec ${dragon} -x -T "''${files[0]}" 2>>"$log"
    elif [ $# -eq 0 ]; then
      exec ${dragon} -x -T "$PWD" 2>>"$log"
    else
      echo "no valid files among the args" >> "$log"
      exit 1
    fi
  '';

  # Drop IN: opens a drop window, then reveals the dropped file in Yazi
    # Drop IN: opens a drop window, reveals the dropped file in Yazi,
  # and closes the window right after the first drop
  dropReveal = pkgs.writeShellScript "yazi-drop-reveal" ''
    log=/tmp/yazi-drop.log
    : > "$log"

    # exec makes the coproc PID dragon-drop itself, not a wrapper subshell
    coproc DRAG { exec ${dragon} --target 2>>"$log"; }
    pid=$DRAG_PID

    read -r raw <&"''${DRAG[0]}"

    # Close the window as soon as the first drop arrives
    pkill -P "$pid" 2>/dev/null
    kill "$pid" 2>/dev/null

    echo "raw: $raw" >> "$log"
    [ -z "$raw" ] && exit 0

    f=$(printf '%s' "$raw" | ${pkgs.python3}/bin/python3 -c '
import sys, urllib.parse as u
s = sys.stdin.read().strip()
print(u.unquote(s[7:] if s.startswith("file://") else s))')
    echo "path: $f" >> "$log"

    ya emit reveal "$f" >> "$log" 2>&1
    echo "exit: $?" >> "$log"
  '';
in
{
  home.packages = [ pkgs.dragon-drop ];

  programs.yazi = {
    enable = true;

    keymap.mgr.prepend_keymap = [
      # Pinned folders

            { on = [ "<A-Enter>" ]; run = "plugin picker-save quick"; desc = "Save As: save here with the suggested name"; }
      { on = [ "<C-s>" ];     run = "plugin picker-save";       desc = "Save As: edit the name, then save"; }
      { on = [ "g" "p" ]; run = "cd /programs/codes/projects"; desc = "Go to projects"; }
      { on = [ "g" "d" ]; run = "cd ~/Downloads";              desc = "Go to Downloads"; }
      { on = [ "g" "D" ]; run = "cd ~/Documents";              desc = "Go to Documents"; }
      { on = [ "g" "c" ]; run = "cd ~/.config";                desc = "Go to .config"; }
      { on = [ "g" "h" ]; run = "cd ~";                        desc = "Go to home"; }
      { on = [ "g" "n" ]; run = "cd /etc/nixos";               desc = "Go to /etc/nixos"; }

      # Keyboard equivalents: selection if any, otherwise the current folder
      { on = [ "<C-n>" ]; run = "shell --orphan -- ${dragOut} %s"; desc = "Drag selection / current folder out"; }
      { on = [ "<C-d>" ]; run = "shell --orphan -- ${dropReveal}"; desc = "Drop a file to reveal it"; }
    ];

    initLua = ''
      local save_name = os.getenv("YAZI_SAVE_NAME")
      if save_name and save_name ~= "" then
        Status:children_add(function()
          return ui.Line {
            ui.Span(" Save as: " .. save_name .. " "):fg("yellow"):bold(),
            ui.Span("| Alt+Enter: save here | Ctrl+S: rename "):fg("yellow"),
          }
        end, 3400, Status.LEFT)
      end
      local old_click = Current.click

      function Current:click(event, up)
        if up then
          return old_click(self, event, up)
        end

        if event.is_right then
          -- Right click: drop window, then reveal the dropped file
          ya.emit("shell", { [[${dropReveal}]], orphan = true })

        elseif event.is_middle then
          -- Middle click: selected files (one entry) or the current folder
          ya.emit("shell", { [[${dragOut} %s]], orphan = true })

        else
          old_click(self, event, up)
        end
      end
    '';


  };
      xdg.configFile."yazi/plugins/picker-save.yazi/main.lua".text = ''
    local cwd_of = ya.sync(function() return tostring(cx.active.current.cwd) end)

    local function exists(p)
      local f = io.open(p, "r")
      if f then f:close() return true end
      return false
    end

    local function entry(_, job)
      local name = os.getenv("YAZI_SAVE_NAME")
      local chooser = os.getenv("YAZI_SAVE_CHOOSER")
      if not name or name == "" or not chooser or chooser == "" then
        return ya.notify {
          title = "Save As",
          content = "Only works inside a Save As dialog",
          timeout = 3,
          level = "warn",
        }
      end

      local cwd = cwd_of()
      local value = name

      -- Without "quick", ask for the name (pre-filled with the suggestion)
      if job.args[1] ~= "quick" then
        local v, event = ya.input {
          pos = { "center", w = 60 },
          title = "Save as (Enter = save):",
          value = name,
        }
        if event ~= 1 or not v or v == "" then return end
        value = v
      end

      local path = cwd .. "/" .. value
      if exists(path) then
        local yes = ya.confirm {
          pos = { "center", w = 60, h = 10 },
          title = "Overwrite?",
          body = ui.Text(value .. " already exists in this folder."):wrap(ui.Wrap.YES),
        }
        if not yes then return end
      end

      local f, err = io.open(chooser, "w")
      if not f then
        return ya.notify {
          title = "Save As",
          content = "Could not write result: " .. tostring(err),
          timeout = 5,
          level = "error",
        }
      end
      f:write(path, "\n")
      f:close()
      ya.emit("quit", {})
    end

    return { entry = entry }
  '';
}
