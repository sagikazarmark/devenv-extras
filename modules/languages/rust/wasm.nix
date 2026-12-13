{
  pkgs,
  config,
  lib,
  multiverse,
  ...
}:

let
  cfg = config.languages.rust.wasm;

  versions = import ../../lib/versions.nix {
    inherit
      pkgs
      lib
      config
      multiverse
      ;
  };

  inherit (versions) versioned versionDescription sourceDescription;

  lockedVersion = versions.lockedVersion cfg.cargoLock;

  inherit (import ../../lib/rust.nix { inherit pkgs lib config; }) wasmTarget;

  toolOptions = name: attr: description: {
    enable = lib.mkEnableOption description;

    version = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        The ${attr} version to install.
        ${sourceDescription attr}
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = versioned attr cfg.${name}.version;
      defaultText = lib.literalMD "`${attr}` at `version`, or `pkgs.${attr}`";
      description = "The ${attr} package that provides ${name}. Setting it overrides `version`.";
    };
  };
in
{
  options.languages.rust.wasm = {
    enable = lib.mkEnableOption "Rust WebAssembly support for wasm32-unknown-unknown";

    cargoLock = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = versions.cargoLockDescription "wasm-bindgen";
    };

    wasm-bindgen = {
      enable = lib.mkEnableOption "wasm-bindgen-cli, including wasm-bindgen-test-runner";

      version = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = lockedVersion "wasm-bindgen";
        defaultText = lib.literalMD "the version of `wasm-bindgen` in Cargo.lock, or null";
        description = ''
          ${versionDescription "wasm-bindgen"}
          ${sourceDescription "wasm-bindgen-cli"}
        '';
      };

      package = lib.mkOption {
        type = lib.types.package;
        default = versioned "wasm-bindgen-cli" cfg.wasm-bindgen.version;
        defaultText = lib.literalMD "`wasm-bindgen-cli` at `version`, or `pkgs.wasm-bindgen-cli`";
        description = "The wasm-bindgen-cli package. Setting it overrides `version`.";
      };
    };

    wasm-bindgen-test-runner.enable = lib.mkEnableOption ''
      wasm-bindgen-test-runner as Cargo's runner for wasm32-unknown-unknown.
      This installs the configured `wasm-bindgen` package and sets
      `CARGO_TARGET_WASM32_UNKNOWN_UNKNOWN_RUNNER` in the shell'';

    wasm-opt = toolOptions "wasm-opt" "binaryen" "wasm-opt (from binaryen) to optimize WebAssembly";

    wasm-pack =
      toolOptions "wasm-pack" "wasm-pack"
        "wasm-pack to build and package Rust crates for JavaScript";

    wasm-tools =
      toolOptions "wasm-tools" "wasm-tools"
        "wasm-tools to inspect and validate WebAssembly binaries";
  };

  config = lib.mkIf cfg.enable {
    languages.rust = {
      enable = lib.mkDefault true;
      # devenv reads both channel and targets exclusively from the toolchain file when set.
      channel = lib.mkIf (config.languages.rust.toolchainFile == null) (lib.mkDefault "stable");
      targets = lib.mkIf (config.languages.rust.toolchainFile == null) [ wasmTarget ];
    };

    packages =
      lib.optional (
        cfg.wasm-bindgen.enable || cfg.wasm-bindgen-test-runner.enable
      ) cfg.wasm-bindgen.package
      ++ lib.optional cfg.wasm-opt.enable cfg.wasm-opt.package
      ++ lib.optional cfg.wasm-pack.enable cfg.wasm-pack.package
      ++ lib.optional cfg.wasm-tools.enable cfg.wasm-tools.package;

    env = lib.mkIf cfg.wasm-bindgen-test-runner.enable {
      CARGO_TARGET_WASM32_UNKNOWN_UNKNOWN_RUNNER = lib.mkDefault (
        lib.getExe' cfg.wasm-bindgen.package "wasm-bindgen-test-runner"
      );
    };
  };
}
