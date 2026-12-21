# NixOS: programs.gurt.enable = true; in your configuration (flake: inputs.gurt.nixosModules.default)
self:
{ config, lib, pkgs, ... }:

let
  cfg = config.programs.gurt;
  appsFile = pkgs.writeText "gurt-apps" (lib.concatLines cfg.apps);
  sysProfile = "/nix/var/nix/profiles/gurt";   # where programs.gurt.apps' nixpkgs apps go (gurt's GURT_SYS_NIX_PROFILE)
in
{
  options.programs.gurt = {
    enable = lib.mkEnableOption "gurt: every distro's packages on NixOS (nixpkgs first, AppImages, Flathub, Ponds)";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.gurt;
      defaultText = lib.literalExpression "gurt.packages.\${system}.gurt";
      description = "The gurt package (with GURT's app).";
    };

    apps = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "sober" "discord" "apt/htop" "aur/yay" "flathub/org.gimp.GIMP" ];
      description = ''
        Apps gurt keeps installed, system-wide: anything `gurt install` takes (Main GURT names, apt/, dnf/, aur/,
        flatpak/, gh/ …). `nixos-rebuild switch` installs what's new on the list and removes what was taken off it.
        Apps you installed yourself stay yours until you list them. They install after the switch, in the
        gurt-apps service (`journalctl -u gurt-apps` shows how it went).
      '';
    };

    hotwyr = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Hotwyr: gurt backs up nix in your shells (bash, zsh, fish). `nix profile install nixpkgs#yay` (or nix-env -iA,
        nix shell) that nixpkgs doesn't have → gurt offers aur/yay; a command you don't have → gurt offers its package.
      '';
    };

    flatpak = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Turn on Flatpak, so gurt can install Flathub apps (services.flatpak.enable).";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];

    # what gurt installs outside nixpkgs lives in /opt/gurt (AppImages, Pond apps' launchers + menu entries):
    # on your PATH and in your app menu, the NixOS way (so gurt doesn't write /etc/profile.local itself)
    systemd.tmpfiles.rules = [ "d /opt/gurt 0755 root root -" "d /opt/gurt/bin 0755 root root -" "d /opt/gurt/share 0755 root root -" ];
    environment.extraInit = ''
      case ":$PATH:" in *":/opt/gurt/bin:"*) ;; *) export PATH="$PATH:/opt/gurt/bin" ;; esac
      case ":$PATH:" in *":${sysProfile}/bin:"*) ;; *) export PATH="$PATH:${sysProfile}/bin" ;; esac
    '';
    environment.sessionVariables.XDG_DATA_DIRS = [ "/opt/gurt/share" "${sysProfile}/share" ];

    # programs.gurt.apps: installed + removed by gurt as root, system-wide (Flatpak --system, gurt's own nix profile,
    # /opt/gurt, the Ponds). runs again whenever the list changes (its file is in ExecStart)
    systemd.services.gurt-apps = {
      description = "gurt: the apps in programs.gurt.apps";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" "nix-daemon.socket" ];
      path = [ config.nix.package ] ++ lib.optional cfg.flatpak config.services.flatpak.package;
      environment = {
        HOME = "/root";
        GURT_ALLOW_ROOT = "1";
        GURT_NO_WIZARD = "1";
        GURT_PLAIN = "1";
        GURT_NIXOS_MODULE = "1";
        GURT_FP_SCOPE = "--system";
        GURT_NIX_PROFILE = sysProfile;
      };
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = "${lib.getExe cfg.package} -y __declare ${appsFile}";
      };
    };
    environment.sessionVariables.GURT_NIXOS_MODULE = "1";

    # Hotwyr (after NixOS's own command-not-found handler, so gurt can hand back to it)
    environment.sessionVariables.GURT_HOTWYR_MODULE = lib.mkIf cfg.hotwyr "1";
    programs.bash.interactiveShellInit = lib.mkIf cfg.hotwyr (lib.mkAfter ''
      eval "$(${lib.getExe cfg.package} hotwyr init bash 2>/dev/null)"
    '');
    programs.zsh.interactiveShellInit = lib.mkIf cfg.hotwyr (lib.mkAfter ''
      eval "$(${lib.getExe cfg.package} hotwyr init zsh 2>/dev/null)"
    '');
    programs.fish.interactiveShellInit = lib.mkIf cfg.hotwyr (lib.mkAfter ''
      ${lib.getExe cfg.package} hotwyr init fish 2>/dev/null | source
    '');

    services.flatpak.enable = lib.mkIf cfg.flatpak (lib.mkDefault true);
    # Flatpak needs a portal; a desktop usually brings one, this is the fallback
    xdg.portal = lib.mkIf cfg.flatpak {
      enable = lib.mkDefault true;
      extraPortals = lib.mkDefault [ pkgs.xdg-desktop-portal-gtk ];
      config.common.default = lib.mkDefault "*";
    };
  };
}
