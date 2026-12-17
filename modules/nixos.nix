{self}: {config, lib, ...}: let
  cfg = config.programs.ardia;
in {
  imports = [(import ./options.nix {inherit self;})];

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [cfg.finalPackage];
    environment.etc."chromium/policies/managed/ardia.json" = lib.mkIf (cfg.finalPolicyJson != "{}") {text = cfg.finalPolicyJson;};
    environment.sessionVariables = lib.mkIf cfg.defaultBrowser {BROWSER = "ardia";};
    xdg.mime = lib.mkIf cfg.defaultBrowser {
      enable = true;
      defaultApplications = lib.genAttrs ["text/html" "x-scheme-handler/http" "x-scheme-handler/https"] (_: "ardia.desktop");
    };
  };
}
