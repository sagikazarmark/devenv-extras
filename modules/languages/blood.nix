{
  pkgs,
  config,
  inputs,
  lib,
  ...
}:

let
  cfg = config.languages.blood;

  input = config.lib.getInput {
    name = "blood-nix";
    url = "github:grisetio/blood-nix";
    attribute = "languages.blood.enable";
    follows = [ "nixpkgs" ];
  };
  tools = input.lib.${pkgs.stdenv.hostPlatform.system};

  # A package override can also be used without the blood-nix input.
  shell = tools.mkDevShell {
    src = cfg.projectRoot;
    blood = cfg.package;
    inherit (cfg) seedDeps;
  };
in
{
  options.languages.blood = {
    enable = lib.mkEnableOption "tools for Blood development";

    projectRoot = lib.mkOption {
      type = lib.types.path;
      default = config.devenv.root;
      defaultText = lib.literalExpression "config.devenv.root";
      description = "Directory containing the Blood workspace or package manifest and any `package.lock`.";
    };

    version = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "0.0.24";
      description = ''
        The Blood release to use. By default, blood-nix reads the toolchain pin in
        `workspace.blood` or `package.blood`, then the Blood release in `package.lock`,
        falling back to its default release.
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = tools.selectBlood {
        src = cfg.projectRoot;
        toolchain = cfg.version;
      };
      defaultText = lib.literalMD "the compiler selected by `blood-nix`";
      description = "The Blood compiler package. Setting it overrides `version`.";
    };

    seedDeps = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Populate Blood's package cache from supported `package.lock` entries on
        shell entry using blood-nix. Disable this for private dependencies.
      '';
    };

    import = lib.mkOption {
      type = lib.types.functionTo (lib.types.functionTo lib.types.package);
      readOnly = true;
      default =
        path: args:
        tools.buildBloodPackage (
          {
            blood = cfg.package;
            src = lib.cleanSourceWith {
              src = path;
              filter =
                name: type:
                lib.cleanSourceFilter name type
                && !builtins.elem (baseNameOf name) [
                  ".blood"
                  ".devenv"
                  ".direnv"
                ];
            };
          }
          // args
        );
      defaultText = lib.literalMD "a function that builds a Blood package with `blood-nix`";
      description = ''
        Build a Blood project with the configured compiler for use in `outputs`.
        Pass the project directory and arguments to `buildBloodPackage`, including
        `pname` and `version`. The builder runs checks and tests by default.

        ```nix
        outputs.app = config.languages.blood.import ./. {
          pname = "app";
          version = "0.1.0";
        };
        ```
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    packages = if inputs ? blood-nix then shell.nativeBuildInputs else [ cfg.package ];

    tasks."devenv:blood:seed" = lib.mkIf (inputs ? blood-nix && shell.shellHook != "") {
      before = [ "devenv:enterShell" ];
      exec = shell.shellHook;
    };
  };
}
