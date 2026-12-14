self:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.gyaku;
  json = pkgs.formats.json { };

  # Checked with gyaku's own parser when the configuration builds, so that a
  # typo fails the build instead of stopping the agent at login.
  checkedConfig = pkgs.runCommand "gyaku-config.json" { } ''
    ${lib.getExe cfg.package} --check-config --config ${json.generate "gyaku-config.json" cfg.settings}
    cp ${json.generate "gyaku-config.json" cfg.settings} "$out"
  '';
in
{
  options.programs.gyaku = {
    enable = lib.mkEnableOption "gyaku, which reverses the scrolling direction of mouse wheels";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.gyaku;
      defaultText = lib.literalExpression "gyaku.packages.\${system}.gyaku";
      description = "The gyaku package. The launchd agent runs the app in it.";
    };

    settings = lib.mkOption {
      inherit (json) type;
      default = { };
      example = {
        wheel = "classic";
        continuous = "unchanged";
        horizontal = "match";
      };
      description = ''
        The config, checked with `gyaku --check-config` when the configuration builds and
        passed to the launchd agent by its store path, so a change restarts gyaku. Leave it
        empty to have gyaku read {file}`~/.config/gyaku/config.json`, or use its defaults
        if there is none. See <https://github.com/naitokosuke/gyaku#config>.
      '';
    };

    configFile = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      readOnly = true;
      default = if cfg.settings == { } then null else checkedConfig;
      defaultText = lib.literalMD "the checked {option}`programs.gyaku.settings`, or `null` when empty";
      description = "The config file the launchd agent passes to gyaku.";
    };

    launchd.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to start gyaku at login with a launchd agent.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = pkgs.stdenv.hostPlatform.isDarwin;
        message = "programs.gyaku: gyaku runs only on macOS.";
      }
    ];

    # Puts the gyaku command and, through home-manager's app handling,
    # gyaku.app under ~/Applications/Home Manager Apps, where it can be found
    # in System Settings.
    home.packages = [ cfg.package ];

    # The agent runs the app from the store, so a new build changes the agent
    # and home-manager restarts it. macOS asks for Accessibility again then:
    # the build is signed ad hoc, and the permission is tied to its signature.
    launchd.agents.gyaku = lib.mkIf cfg.launchd.enable {
      enable = true;
      config = {
        ProgramArguments = [
          "${cfg.package}/Applications/gyaku.app/Contents/MacOS/gyaku"
        ]
        ++ lib.optionals (cfg.configFile != null) [
          "--config"
          "${cfg.configFile}"
        ];
        RunAtLoad = true;
        KeepAlive.SuccessfulExit = false;
        ProcessType = "Interactive";
        StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/gyaku.log";
      };
    };
  };
}
