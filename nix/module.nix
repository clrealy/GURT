# NixOS: programs.gurt.enable = true; in your configuration (flake: inputs.gurt.nixosModules.default)
self:
{ config, lib, pkgs, ... }:

let
  cfg = config.programs.gurt;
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
    '';
    environment.sessionVariables.XDG_DATA_DIRS = [ "/opt/gurt/share" ];
    environment.sessionVariables.GURT_NIXOS_MODULE = "1";

    services.flatpak.enable = lib.mkIf cfg.flatpak (lib.mkDefault true);
    # Flatpak needs a portal; a desktop usually brings one, this is the fallback
    xdg.portal = lib.mkIf cfg.flatpak {
      enable = lib.mkDefault true;
      extraPortals = lib.mkDefault [ pkgs.xdg-desktop-portal-gtk ];
      config.common.default = lib.mkDefault "*";
    };
  };
}
