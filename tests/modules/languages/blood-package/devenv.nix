{ config, pkgs, ... }:

{
  # An explicit package should work without declaring a blood-nix input.
  languages.blood = {
    enable = true;
    package = pkgs.hello;
  };

  assertions = [
    {
      assertion = builtins.elem pkgs.hello config.packages;
      message = "Blood should install the configured package without blood-nix.";
    }
    {
      assertion = !(config.tasks ? "devenv:blood:seed");
      message = "Blood should skip cache setup without blood-nix.";
    }
  ];
}
