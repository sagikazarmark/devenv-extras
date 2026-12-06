{
  config,
  pkgs,
  ...
}:

{
  # This fixture has no dist config and no nixpkgs-multiverse input.
  languages.rust = {
    enable = true;
    dist.enable = true;
  };

  assertions = [
    {
      assertion =
        config.languages.rust.dist.configFile == null && config.languages.rust.dist.version == null;
      message = "Without a dist config, languages.rust.dist.version should default to null.";
    }
    {
      assertion = config.languages.rust.dist.package == pkgs.cargo-dist;
      message = "languages.rust.dist.package should default to pkgs.cargo-dist.";
    }
    {
      assertion = builtins.elem config.languages.rust.dist.package config.packages;
      message = "languages.rust.dist.enable should install dist.";
    }
  ];
}
