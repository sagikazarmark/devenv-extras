{ config, ... }:

{
  languages.rust.dist.enable = true;

  assertions = [
    {
      assertion = !builtins.elem config.languages.rust.dist.package config.packages;
      message = "languages.rust.dist should do nothing while languages.rust is disabled.";
    }
  ];
}
