{ config, ... }:

let
  rust = config.languages.rust;
in
{
  languages.rust = {
    wasm.enable = true;
    targets = [ "wasm32-wasip1" ];
  };

  assertions = [
    {
      assertion =
        rust.enable
        && rust.channel == "stable"
        && builtins.elem "wasm32-unknown-unknown" rust.targets
        && builtins.elem "wasm32-wasip1" rust.targets;
      message = "Rust WASM should add its target alongside existing targets.";
    }
    {
      assertion =
        !rust.wasm.wasm-bindgen.enable
        && !rust.wasm.wasm-opt.enable
        && !rust.wasm.wasm-pack.enable
        && !rust.wasm.wasm-tools.enable
        && !rust.wasm.wasm-bindgen-test-runner.enable
        && !(config.env ? CARGO_TARGET_WASM32_UNKNOWN_UNKNOWN_RUNNER);
      message = "Standalone Rust WASM should leave the tools and Cargo runner opt-in.";
    }
  ];
}
