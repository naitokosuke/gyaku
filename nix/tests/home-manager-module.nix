{
  lib,
  pkgs,
  module,
  package,
}:

# Evaluates the home-manager module against stand-ins for the home-manager
# options it uses, and builds the config files it writes.
let
  evaluate =
    gyaku:
    (lib.evalModules {
      modules = [
        module
        {
          options = {
            assertions = lib.mkOption {
              type = lib.types.listOf lib.types.unspecified;
              default = [ ];
            };
            home.homeDirectory = lib.mkOption { default = "/Users/me"; };
            home.packages = lib.mkOption {
              type = lib.types.listOf lib.types.package;
              default = [ ];
            };
            launchd.agents = lib.mkOption {
              type = lib.types.attrsOf (
                lib.types.submodule (
                  { name, ... }:
                  {
                    options = {
                      enable = lib.mkEnableOption "the agent";
                      config = lib.mkOption {
                        type = lib.types.attrsOf lib.types.unspecified;
                        default = { };
                      };
                    };
                    # As in home-manager's launchd module.
                    config.config.Label = lib.mkDefault "org.nix-community.home.${name}";
                  }
                )
              );
              default = { };
            };
          };
          config = {
            _module.args.pkgs = pkgs;
            programs.gyaku = {
              enable = true;
              inherit package;
            }
            // gyaku;
          };
        }
      ];
    }).config;

  plain = evaluate { };
  configured = evaluate { settings.wheel = "natural"; };
  noAgent = evaluate { launchd.enable = false; };
  typo = evaluate { settings.whel = "classic"; };
  badValue = evaluate { settings.horizontal = "vertical"; };

  configOf = config: config.programs.gyaku.configFile;
  expect =
    name: actual: expected:
    lib.assertMsg (
      actual == expected
    ) "${name}: expected ${builtins.toJSON expected}, got ${builtins.toJSON actual}";
  app = "${package}/Applications/gyaku.app/Contents/MacOS/gyaku";
  failedAssertions = config: map (a: a.message) (lib.filter (a: !a.assertion) config.assertions);
in
assert expect "agent arguments" plain.launchd.agents.gyaku.config.ProgramArguments [
  app
];
assert expect "agent reads the checked config"
  configured.launchd.agents.gyaku.config.ProgramArguments
  [
    app
    "--config"
    "${configOf configured}"
  ];
assert expect "no config without settings" (configOf plain) null;
assert expect "agent keeps running" plain.launchd.agents.gyaku.config.KeepAlive {
  SuccessfulExit = false;
};
assert expect "agent log" plain.launchd.agents.gyaku.config.StandardErrorPath
  "/Users/me/Library/Logs/gyaku.log";
assert expect "installed with the other packages" plain.home.packages [ package ];
assert expect "agent off" (noAgent.launchd.agents ? gyaku) false;
assert expect "macOS only" (failedAssertions plain) (
  lib.optional (!pkgs.stdenv.hostPlatform.isDarwin) "programs.gyaku: gyaku runs only on macOS."
);
pkgs.runCommand "gyaku-home-manager-module-test"
  {
    nativeBuildInputs = [ pkgs.jq ];
    written = configOf configured;
    typo = pkgs.testers.testBuildFailure (configOf typo);
    badValue = pkgs.testers.testBuildFailure (configOf badValue);
  }
  ''
    jq -e '. == {wheel: "natural"}' "$written"
    grep -F 'unknown field "whel"' "$typo/testBuildFailure.log"
    grep -F 'horizontal must be match, natural, classic or unchanged, not "vertical"' "$badValue/testBuildFailure.log"
    touch "$out"
  ''
