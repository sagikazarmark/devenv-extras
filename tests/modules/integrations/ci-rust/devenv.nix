{
  config,
  extendModules,
  lib,
  ...
}:

let
  withSettings = settings: (extendModules { modules = [ settings ]; }).config.env;
in
{
  integrations.ci.enabled = lib.mkDefault true;
  languages.rust.enable = lib.mkDefault true;

  assertions = [
    {
      assertion = config.env.CARGO_TERM_COLOR == "always";
      message = "Rust projects should get colored Cargo output in CI.";
    }
    {
      assertion = (withSettings { env.CARGO_TERM_COLOR = "never"; }).CARGO_TERM_COLOR == "never";
      message = "An explicit Cargo color setting should take precedence over CI defaults.";
    }
    {
      assertion = !(withSettings { integrations.ci.defaults.enable = false; } ? CARGO_TERM_COLOR);
      message = "Disabling CI defaults should leave Cargo colors unset.";
    }
    {
      assertion = !(withSettings { integrations.ci.enabled = false; } ? CARGO_TERM_COLOR);
      message = "CI defaults should not apply outside CI.";
    }
    {
      assertion = !(withSettings { languages.rust.enable = false; } ? CARGO_TERM_COLOR);
      message = "CI defaults should leave Cargo colors unset when Rust is disabled.";
    }
  ];
}
