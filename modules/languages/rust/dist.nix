{
  pkgs,
  config,
  options,
  lib,
  multiverse,
  ...
}:

let
  rust = config.languages.rust;
  cfg = rust.dist;

  versions = import ../../lib/versions.nix {
    inherit
      pkgs
      lib
      config
      multiverse
      ;
  };

  # Where dist keeps its config in a file: `[dist]` in dist-workspace.toml and dist.toml, and
  # `[workspace.metadata.dist]` or `[package.metadata.dist]` in Cargo.toml.
  tablesOf =
    file:
    if baseNameOf (toString file) == "Cargo.toml" then
      [
        [
          "workspace"
          "metadata"
          "dist"
        ]
        [
          "package"
          "metadata"
          "dist"
        ]
      ]
    else
      [ [ "dist" ] ];

  # The dist config at the project root, in the order dist looks for it: a dist-workspace.toml or
  # dist.toml is the config wherever it exists, a Cargo.toml only when it has a dist table.
  rootConfig =
    let
      root = name: config.devenv.root + "/${name}";
      cargoToml = root "Cargo.toml";
      cargoHasDist =
        builtins.pathExists cargoToml
        && lib.any (table: lib.hasAttrByPath table (builtins.fromTOML (builtins.readFile cargoToml))) (
          tablesOf cargoToml
        );
    in
    if builtins.pathExists (root "dist-workspace.toml") then
      root "dist-workspace.toml"
    else if builtins.pathExists (root "dist.toml") then
      root "dist.toml"
    else if cargoHasDist then
      cargoToml
    else
      null;

  # The `cargo-dist-version` a dist config pins, or null.
  pinnedVersion =
    file:
    if file == null then
      null
    else
      let
        toml = builtins.fromTOML (builtins.readFile file);
      in
      lib.findFirst (version: version != null) null (
        map (table: lib.attrByPath (table ++ [ "cargo-dist-version" ]) null toml) (tablesOf file)
      );

  # Whether the user set the package, rather than leaving it to its default.
  packageIsSet = options.languages.rust.dist.package.highestPrio < (lib.mkOptionDefault { }).priority;
in
{
  options.languages.rust.dist = {
    enable = lib.mkEnableOption "dist (cargo-dist), which builds and publishes releases of Rust projects";

    configFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = rootConfig;
      defaultText = lib.literalMD ''
        the dist config at the project root: `dist-workspace.toml`, `dist.toml`, or a `Cargo.toml`
        with a dist table, in that order; null without one
      '';
      description = ''
        The dist config to read `cargo-dist-version` from: `[dist]` in a `dist-workspace.toml` or
        `dist.toml`, or `[workspace.metadata.dist]` or `[package.metadata.dist]` in a `Cargo.toml`.
      '';
      example = lib.literalExpression "./release/dist-workspace.toml";
    };

    version = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      # No cycle: the package's default reads the version only when the package is not set.
      default = if packageIsSet then cfg.package.version or null else pinnedVersion cfg.configFile;
      defaultText = lib.literalMD ''
        the version of `package` when it is set, otherwise `cargo-dist-version` in `configFile`, or
        null
      '';
      description = ''
        The dist version to install. dist only generates CI with the version its config pins, so
        it defaults to `cargo-dist-version` in `configFile`.
        ${versions.sourceDescription "cargo-dist"}
      '';
      example = "0.32.0";
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = versions.versioned "cargo-dist" cfg.version;
      defaultText = lib.literalMD "`cargo-dist` at `version`, or `pkgs.cargo-dist`";
      description = ''
        The dist package. Setting it overrides `version` and the version `configFile` pins, and
        needs no nixpkgs-multiverse input.
      '';
    };
  };

  config = lib.mkIf (rust.enable && cfg.enable) {
    packages = [ cfg.package ];
  };
}
