{
  config,
  pkgs,
  ...
}:

{
  # This fixture has no nixpkgs-multiverse input: nothing here may resolve through it.
  languages.rust = {
    enable = true;
    dist = {
      enable = true;
      package = pkgs.hello;
    };
  };

  assertions = [
    {
      assertion = config.languages.rust.dist.version == pkgs.hello.version;
      message = "languages.rust.dist.version should be the version of languages.rust.dist.package when it is set.";
    }
    {
      assertion =
        config.languages.rust.dist.package == pkgs.hello && builtins.elem pkgs.hello config.packages;
      message = "languages.rust.dist.package should override the version the dist config pins.";
    }
  ];
}
