{
  description = "NixOS configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/";
    eww.url = "github:elkowar/eww";
    hyprland = {
      url = "github:hyprwm/Hyprland";
      
    };
    openclaw.url = "github:Scout-DJ/openclaw-nix";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-colors.url = "github:misterio77/nix-colors";
    nixgl.url = "github:nix-community/nixGL";
    nvf.url = "github:NotAShelf/nvf";
    nur.url = "github:nix-community/NUR";
    nixcord.url = "github:FlameFlag/nixcord";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixpkgs-unstable"; # Bleeding edge
    sops-nix.url = "github:Mic92/sops-nix";
    
    continue = {
    url = "github:continuedev/continue";
    flake = false;
    };

	nixos-wsl.url = "github:nix-community/NixOS-WSL/main";
    nixos-wsl.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = inputs @ { self, nixpkgs, nvf, home-manager, nur, nixpkgs-unstable, nixgl, nixos-wsl, ... }:
    let
      system = "x86_64-linux";
      overlayChartdb = final: prev: {
        chartdb = prev.callPackage ./pkgs/chartdb/chartdb.nix {};
      };

      overlayObsidianOpen = final: prev: {
        obsidian-open = prev.writeShellApplication {
          name = "obsidian-open";
          runtimeInputs = [ prev.coreutils prev.xdg-utils prev.python3 ];
          text = ''
            VAULT_NAME="Binyan"
            EXTERNAL_DIR="/programs/obsidian/Binyan/_external"

            if [ $# -eq 0 ]; then
              echo "Usage: obsidian-open <file.md|directory>" >&2
              exit 1
            fi

            mkdir -p "$EXTERNAL_DIR"

            TARGET="$(realpath "$1")"
            BASENAME="$(basename "$TARGET")"

            if [ ! -e "$TARGET" ]; then
              echo "Error: Target '$TARGET' does not exist." >&2
              exit 1
            fi

            # Symlink file or directory into _external
            ln -sfn "$TARGET" "$EXTERNAL_DIR/$BASENAME"

            if [ -d "$TARGET" ]; then
              # Opened a directory: open vault at the external folder path
              xdg-open "obsidian://open?vault=''${VAULT_NAME}&file=_external"
            else
              # Opened a file: URL-encode the path relative to vault
              ENCODED_FILE=$(python3 -c "import urllib.parse, sys; print(urllib.parse.quote(sys.argv[1]))" "_external/$BASENAME")
              xdg-open "obsidian://open?vault=''${VAULT_NAME}&file=''${ENCODED_FILE}"
            fi
          '';
        };
      };

      pkgs = import nixpkgs {
        inherit system;
        config = {

          allowUnfree = true;
          # Keep your insecure packages here too
          permittedInsecurePackages = [ 
                "openclaw-2026.6.33"
            "dotnet-sdk-6.0.428" ];
        };

        overlays = [ overlayChartdb overlayObsidianOpen ];
      };
      pkgs-unstable = import nixpkgs-unstable{
        inherit system;
        config = {
          allowUnfree = true;
          permittedInsecurePackages = [ 
                "openclaw-2026.6.33"
        ];
        };
      };

      customPkgs = pkgs.extend (final: prev: {
        continue-nvim = prev.vimUtils.buildVimPlugin {
          pname = "continue.nvim";
          version = "latest";
          src = inputs.continue; # Pulls directly from flake inputs here safely!
        };
      });

      nvfPkg = (nvf.lib.neovimConfiguration {
        pkgs = customPkgs;
        modules = [
          ./home/dotfiles/nvim/nvf.nix ];
      }).neovim;

      myNvim = pkgs.symlinkJoin {
        name = "nvim";
        paths = [ nvfPkg ];
        buildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          mv $out/bin/nvim $out/bin/nvim-unwrapped
          makeWrapper $out/bin/nvim-unwrapped $out/bin/nvim \
            --argv0 "nvim" \
            --set AVANTE_GEMINI_API_KEY "YOUR_ACTUAL_API_KEY" \
            --set GEMINI_API_KEY "YOUR_ACTUAL_API_KEY"
        '';
      };
      godotModule = import ./devShells/godot4 { inherit pkgs pkgs-unstable; nixgl = nixgl.packages.${system}.nixGLIntel; nvim= myNvim; };
      godotModule2 = import ./devShells/godot { pkgs = pkgs-unstable; };
    in
    {
    



  nixosConfigurations =  let
  mkHost = { hostname, users ? [], configuration ? {},  }: pkgs.lib.nixosSystem {
    inherit system;
    specialArgs = { inherit inputs; };
    modules = [
      ./hosts/common/configuration.nix
      ./hosts/${hostname}/configuration.nix
      { pkgs.overlays = [ overlayChartdb overlayObsidianOpen ]; }

                  ({
        networking.hostName = hostname;
        hostUsers = users;
      } // configuration)
    ];
  };
in{
    desktop = mkHost {
      hostname = "desktop";
      users = [ "nick" "nasr" "lfs" ];
      configuration = { hypr  =true;docker = true;};
    };
    laptop = mkHost {
      hostname = "laptop";
      users = [ "nasr" "stanley"];
    };
    wsl = mkHost {
      hostname = "wsl";
      users = [ "nasr" ];
    };
  };

      homeConfigurations = {
        nick = home-manager.lib.homeManagerConfiguration {
          inherit pkgs;
          extraSpecialArgs = {
            claw = inputs.openclaw;
            clawy = pkgs-unstable.openclaw;
            pkgs-unstable = pkgs-unstable;
            inherit inputs;
            username = "nick";
            hypr = true;
            full = true;
            git = {
              name = "nicolas";
              email = "nicolas.abdul.rahman@gmail.com";
            };
          };
          modules = [
            ./home/home.nix
          ];
        };
        stanley = home-manager.lib.homeManagerConfiguration {
          inherit pkgs;
          extraSpecialArgs = {
            inherit inputs;
            username = "stanley";
            hypr = false;
            full = false;
            git = {
              name = "stanley";
              email = "Stanleynz@gmail.com";
            };
          };
          modules = [
            ./home/home.nix
          ];
        };
      };

      packages.${system} = {
        nvim = nvfPkg;
        godot = godotModule.app;
        chartdb = pkgs.chartdb;
        obsidian-open = pkgs.obsidian-open;
      };

      devShells.${system} = {
        c = import ./devShells/c.nix { inherit pkgs; };
        java = import ./devShells/java.nix { inherit pkgs; };
        node = import ./devShells/node.nix { inherit pkgs; };
        python = import ./devShells/python.nix { inherit pkgs; };
        rust = import ./devShells/rust.nix { inherit pkgs; };
        wine = import ./devShells/wine.nix { inherit pkgs; };
        zig = import ./devShells/zig.nix { inherit pkgs; };
        zed = import ./modules/zed { inherit pkgs; };
        vscode = import ./devShells/vscode { inherit pkgs; };
        godot4 = godotModule.shell;
        godot = godotModule2.shell;
      };

      apps.${system} = {
        godot4 = godotModule.app;
        godot = godotModule2.app;
        chartdb = {
          type = "app";
          program = "${pkgs.chartdb}/bin/chartdb";
        };
      };
    };
}
