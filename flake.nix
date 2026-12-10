{
  description = "GURT: every distro's packages, on any distro (gurt + GURT's app)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      lib = nixpkgs.lib;
      linux = [ "x86_64-linux" "aarch64-linux" ];
      systems = linux ++ [ "x86_64-darwin" "aarch64-darwin" ];
      forAll = f: lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
      # the version releases tag: GURT_VERSION="…" at the top of gurt
      version = let
        line = lib.findFirst (lib.hasPrefix "GURT_VERSION=") ''GURT_VERSION="0"'' (lib.splitString "\n" (builtins.readFile ./gurt));
      in builtins.head (builtins.match ''GURT_VERSION="([^"]*)".*'' line);
    in {
      packages = forAll (pkgs:
        let
          isLinux = pkgs.stdenv.hostPlatform.isLinux;
          gurt-app = pkgs.callPackage ./nix/gurt-app.nix { inherit version; };
          gurt = pkgs.callPackage ./nix/gurt.nix { inherit version; gurt-app = if isLinux then gurt-app else null; };
        in { inherit gurt; default = gurt; } // lib.optionalAttrs isLinux { inherit gurt-app; });

      apps = forAll (pkgs: {
        default = { type = "app"; program = "${self.packages.${pkgs.stdenv.hostPlatform.system}.gurt}/bin/gurt"; };
      });

      overlays.default = final: _prev: {
        gurt = self.packages.${final.stdenv.hostPlatform.system}.gurt;
      };

      nixosModules.default = import ./nix/module.nix self;
      nixosModules.gurt = self.nixosModules.default;

      devShells = forAll (pkgs: {
        default = pkgs.mkShell {
          inputsFrom = lib.optional pkgs.stdenv.hostPlatform.isLinux self.packages.${pkgs.stdenv.hostPlatform.system}.gurt-app;
          packages = with pkgs; [ shellcheck bash cargo rustc clippy python3 ];
        };
      });

      checks = lib.genAttrs linux (system:
        let pkgs = nixpkgs.legacyPackages.${system}; gurt = self.packages.${system}.gurt; in {
          inherit gurt;
          # a NixOS system with programs.gurt.enable: gurt in it, /opt/gurt on PATH, Flatpak on
          module = let
            sys = lib.nixosSystem {
              inherit system;
              modules = [ self.nixosModules.default {
                programs.gurt.enable = true;
                programs.gurt.apps = [ "sober" "apt/htop" ];
                programs.gurt.hotwyr = true;
                boot.loader.grub.enable = false;
                fileSystems."/" = { device = "none"; fsType = "tmpfs"; };
                system.stateVersion = lib.trivial.release;
              } ];
            };
            c = sys.config;
          in pkgs.runCommand "gurt-module" { } ''
            test ${lib.boolToString (lib.elem gurt c.environment.systemPackages)} = true
            test ${lib.boolToString c.services.flatpak.enable} = true
            test ${c.environment.sessionVariables.GURT_NIXOS_MODULE} = 1
            case ${lib.escapeShellArg c.environment.extraInit} in *"/opt/gurt/bin"*) ;; *) exit 1 ;; esac
            case ${lib.escapeShellArg c.systemd.services.gurt-apps.serviceConfig.ExecStart} in *"__declare /nix/store/"*) ;; *) exit 1 ;; esac
            grep -qx sober ${builtins.head (builtins.match ".*__declare (/nix/store/[^ ]+).*" c.systemd.services.gurt-apps.serviceConfig.ExecStart)}
            test ${c.systemd.services.gurt-apps.environment.GURT_FP_SCOPE} = --system
            case ${lib.escapeShellArg c.programs.bash.interactiveShellInit} in *"hotwyr init bash"*) ;; *) exit 1 ;; esac
            touch $out
          '';
          # it starts, knows its version and finds its maps + app next to it
          runs = pkgs.runCommand "gurt-runs" { } ''
            export HOME=$TMPDIR GURT_NO_WIZARD=1 GURT_PLAIN=1
            set -x
            ${gurt}/bin/gurt --version | tee v.txt; grep -q '${version}' v.txt
            ${gurt}/bin/gurt help | grep -q '^  pond '                 # (no network in here: nothing that syncs)
            ${gurt}/bin/gurt __paths | tee p.txt; grep -q '^version=${version}$' p.txt
            if ${gurt}/bin/gurt self-update 2>e.txt; then exit 1; fi; grep -q 'came from Nix' e.txt
            test -x ${gurt}/lib/gurt/gurt-app
            touch $out
          '';
        });
    };
}
