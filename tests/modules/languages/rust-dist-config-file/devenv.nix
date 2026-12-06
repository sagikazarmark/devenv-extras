{ config, ... }:

{
  languages.rust = {
    enable = true;
    dist = {
      enable = true;
      configFile = ./app/Cargo.toml;
    };
  };

  assertions = [
    {
      assertion = config.languages.rust.dist.version == "0.32.0";
      message = "languages.rust.dist.configFile should take precedence over the dist config at the root, and a Cargo.toml should be read from its dist table.";
    }
  ];
}
