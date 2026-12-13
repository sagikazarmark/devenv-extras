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

    wasm-opt = {
      enable = lib.mkEnableOption "wasm-opt (from binaryen) to optimize WebAssembly";

      version = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = ''
          The binaryen version to install.
          ${sourceDescription "binaryen"}
        '';
      };

      package = lib.mkOption {
        type = lib.types.package;
        default = versioned "binaryen" cfg.wasm-opt.version;
        defaultText = lib.literalMD "`binaryen` at `version`, or `pkgs.binaryen`";
        description = "The binaryen package that provides wasm-opt. Setting it overrides `version`.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    languages.rust = {
      enable = lib.mkDefault true;
      # devenv reads both channel and targets exclusively from the toolchain file when set.
      channel = lib.mkIf (config.languages.rust.toolchainFile == null) (lib.mkDefault "stable");
      targets = lib.mkIf (config.languages.rust.toolchainFile == null) [ wasmTarget ];
    };

    packages =
      lib.optional cfg.wasm-bindgen.enable cfg.wasm-bindgen.package
      ++ lib.optional cfg.wasm-opt.enable cfg.wasm-opt.package;
  };
}
