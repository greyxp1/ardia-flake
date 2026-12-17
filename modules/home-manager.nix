{self}: {config, lib, ...}: let
  cfg = config.programs.ardia;
in {
  imports = [(import ./options.nix {inherit self;})];

  config = lib.mkIf cfg.enable {
    home.packages = [cfg.finalPackage];
    home.sessionVariables = lib.mkIf cfg.defaultBrowser {BROWSER = "ardia";};
    xdg.mimeApps = lib.mkIf cfg.defaultBrowser {
      enable = true;
      defaultApplications = lib.genAttrs ["text/html" "x-scheme-handler/http" "x-scheme-handler/https"] (_: "ardia.desktop");
    };
  };
}
