{ config, ... }:

{
  languages.rust = {
    enable = true;
    dist.enable = true;
  };

  assertions = [
    {
      assertion = config.languages.rust.dist.version == "0.32.0";
      message = "languages.rust.dist.version should default to cargo-dist-version in dist-workspace.toml.";
    }
    {
      # dist 0.32.0 comes from nixpkgs if it has it, otherwise from nixpkgs-multiverse.
      assertion = config.languages.rust.dist.package.version == "0.32.0";
      message = "languages.rust.dist.package should be cargo-dist at languages.rust.dist.version.";
    }
  ];
}
