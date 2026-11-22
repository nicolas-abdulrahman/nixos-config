{ config, pkgs, pkgs-unstable, lib, ... }:

let
  configDir = "${config.xdg.configHome}/opencode";

  # Default config seeded only if opencode.json does not exist yet
  defaultOpencodeConfig = builtins.toJSON {
    "$schema" = "https://opencode.ai/config.json";
    # Disable automatic LSP spawning to keep RAM/CPU minimal
    lsp = false;
    # Share file changes automatically or set to "manual"
    autoupdate = false;
    permission = {
      edit = "allow";
      bash = "allow";
      webfetch = "allow";
    };
  };
in
{
  home.packages = [
    pkgs-unstable.opencode
    pkgs.ripgrep
    pkgs.findutils
  ];

  # Global agent instructions (OpenCode only reads this file, never overwrites it)
  xdg.configFile."opencode/AGENTS.md" = {
    text = ''
      # Batch Fix / Multi-Item Task Rules

      - When given a list of multiple distinct items to fix, treat it as a strict todo list, not an invitation to explore the whole repository first.
      - Before touching any code, restate the list as an explicit ordered checklist. Do not do a broad exploratory pass across the repo before starting item 1.
      - Process ONE item at a time: locate it with a single targeted `rg` search, make the edit, run the relevant test or build check to verify it, mark that item done, then move to the next. Do not batch-search for all items up front unless they are trivially related (e.g., the exact same string across many files).
      - Do not re-derive context you already have. If item 3 is in a file you already read for item 1, do not re-search or re-read it.
      - Only widen scope beyond the specific location given (or found via the first targeted search) if the fix is provably impossible without more context — and say explicitly why before doing so.
      - If an item in the list is ambiguous or cannot be found with one or two targeted searches, stop and ask rather than falling back to a full-repo scan.
      - **Task Sizing:** For a single-file or single-line fix, execute directly without generating a multi-item checklist. For multi-step features or refactors without an explicit list, generate a concise ordered todo list first and work through it one item at a time.

      # Workspace & Tool Usage Rules

      - Always use `ripgrep` (`rg`) and `find` for codebase discovery and text searches rather than scanning files manually.
      - **CRITICAL FILE READING RULE:** Do NOT read the full contents of a file unless you have first verified through an `rg` search that the file is directly relevant to the current task.
      - **Exceptions to `rg`-First Rule:** You may read a file directly without searching first if:
        1. The user explicitly named the file path in the prompt.
        2. The file was created during the current session.
        3. It is a top-level project manifest or entry file under ~150 lines (e.g., `flake.nix`, `Cargo.toml`, `package.json`, `go.mod`, `pyproject.toml`).

      # Verification

      - Always verify edits by running the project's test suite, linter, or compiler (`cargo test`, `go test`, `nix build`, `pytest`, `pnpm test`, etc.) before finishing a task.
    '';
    force = true;
  };

  # Seed opencode.json as a regular writable file so OpenCode can modify it freely
  home.activation.seedOpencodeConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    mkdir -p "${configDir}"
    if [ ! -e "${configDir}/opencode.json" ]; then
      install -m 644 /dev/null "${configDir}/opencode.json"
      cat << 'EOF' > "${configDir}/opencode.json"
${defaultOpencodeConfig}
EOF
    fi
  '';
}
