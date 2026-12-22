{
  ci,
  config,
  lib,
  ...
}:

{
  config = lib.mkIf (ci.enabled && ci.defaults.enable && config.languages.rust.enable) {
    env.CARGO_TERM_COLOR = lib.mkDefault "always";
  };
}
