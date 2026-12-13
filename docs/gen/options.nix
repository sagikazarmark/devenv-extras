{
  pkgs,
  lib ? pkgs.lib,
}:

let
  docsPkgs = pkgs.extend (final: _prev: import ../../packages { pkgs = final; });

  evaluated = lib.evalModules {
    specialArgs = {
      pkgs = docsPkgs;
      multiverse = { };
    };

    modules = [
      ../../modules/default.nix
      (
        { lib, pkgs, ... }:
        {
          options.lib.getInput = lib.mkOption {
            type = lib.types.functionTo lib.types.anything;
            default = _args: {
              packages.${pkgs.stdenv.hostPlatform.system}.dagger = pkgs.hello;
            };
            visible = false;
          };

          options.packages = lib.mkOption {
            type = lib.types.listOf lib.types.package;
            default = [ ];
            visible = false;
          };

          options.files = lib.mkOption {
            type = lib.types.attrsOf lib.types.anything;
            default = { };
            visible = false;
          };

          options.git-hooks = lib.mkOption {
            type = lib.types.attrsOf lib.types.anything;
            default = { };
            visible = false;
          };

          options.tasks = lib.mkOption {
            type = lib.types.attrsOf lib.types.anything;
            default = { };
            visible = false;
          };

          options.env = lib.mkOption {
            type = lib.types.attrsOf lib.types.anything;
            default = { };
            visible = false;
          };

          options.assertions = lib.mkOption {
            type = lib.types.listOf lib.types.anything;
            default = [ ];
            visible = false;
          };

          options.warnings = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            visible = false;
          };

          # Stubs of devenv's own options: devenv-extras declares options under languages.rust.
          options.languages.rust = {
            enable = lib.mkOption {
              type = lib.types.bool;
              default = false;
              visible = false;
            };

            channel = lib.mkOption {
              type = lib.types.str;
              default = "nixpkgs";
              visible = false;
            };

            targets = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default = [ ];
              visible = false;
            };

            toolchainFile = lib.mkOption {
              type = lib.types.nullOr lib.types.path;
              default = null;
              visible = false;
            };

            toolchainPackage = lib.mkOption {
              type = lib.types.package;
              default = pkgs.rustc;
              visible = false;
            };
          };

          options.languages.zig = lib.mkOption {
            type = lib.types.attrsOf lib.types.anything;
            default = { };
            visible = false;
          };

          # Stubs of devenv's own options: devenv-extras declares options under languages.php.
          options.languages.php = {
            enable = lib.mkOption {
              type = lib.types.bool;
              default = false;
              visible = false;
            };

            package = lib.mkOption {
              type = lib.types.package;
              default = pkgs.php;
              visible = false;
            };
          };

          options.processes = lib.mkOption {
            type = lib.types.attrsOf (
              lib.types.submodule (
                { ... }:
                {
                  options = {
                    exec = lib.mkOption {
                      type = lib.types.str;
                      default = "";
                      visible = false;
                    };

                    env = lib.mkOption {
                      type = lib.types.attrsOf lib.types.str;
                      default = { };
                      visible = false;
                    };

                    ports = lib.mkOption {
                      type = lib.types.attrsOf (
                        lib.types.submodule (
                          { config, ... }:
                          {
                            options = {
                              allocate = lib.mkOption {
                                type = lib.types.int;
                                default = 0;
                                visible = false;
                              };

                              value = lib.mkOption {
                                type = lib.types.int;
                                default = config.allocate;
                                visible = false;
                              };
                            };
                          }
                        )
                      );
                      default = { };
                      visible = false;
                    };

                    ready = lib.mkOption {
                      type = lib.types.attrsOf lib.types.anything;
                      default = { };
                      visible = false;
                    };
                  };
                }
              )
            );
            default = { };
            visible = false;
          };
        }
      )
    ];
  };

  publicOptions = builtins.removeAttrs evaluated.options [
    "_module"
    "lib"
    "packages"
    "processes"
    "files"
    "git-hooks"
    "tasks"
    "env"
    "assertions"
  ];

  rewriteDeclaration = declaration:
    let
      path = toString declaration;
      repoPrefix = "${toString ../..}/";
      isRepoLocal = lib.hasPrefix repoPrefix path;
      relativePath =
        if isRepoLocal then
          lib.removePrefix repoPrefix path
        else
          builtins.baseNameOf path;
    in
    {
      name = relativePath;
      url =
        if isRepoLocal then
          "../../${relativePath}"
        else
          relativePath;
    };

  optionsDoc = docsPkgs.nixosOptionsDoc {
    options = publicOptions;
    transformOptions = option: option // {
      declarations = map rewriteDeclaration option.declarations;
    };
    warningsAreErrors = true;
  };
in
  docsPkgs.runCommand "devenv-extras-options.md" { } ''
    cp ${optionsDoc.optionsCommonMark} $out
  ''
