{ config, pkgs, clawy, ... }:

let
  workspaceDir = "${config.home.homeDirectory}/.openclaw/workspace";
in
{
  home.packages = with pkgs; [
    clawy
    ripgrep
    findutils
  ];

  home.file.".openclaw/openclaw.json" = {
    text = builtins.toJSON {
      gateway = {
        mode = "local";
        bind = "loopback";
        auth = {
          mode = "none";
        };
      };
      agents = {
        defaults = {
          workspace = workspaceDir;
          model = {
            primary = "openai-codex/gpt-5.1-codex-mini";
          };
          thinkingDefault = "low";
          sandbox = {
            mode = "off";
          };
        };
      };
      tools = {
        exec = {
          host = "gateway";
          security = "full";
          ask = "off";
        };
      };
      # No mcp.servers block needed — avoids spawning extra background server processes
    };
    force = true;
  };
  # ... keep your AGENTS.md and exec-approvals.json blocks
}
