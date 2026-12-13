{ config, pkgs, ... }:

{
  languages.rust.wasm = {
    enable = true;
    wasm-pack.enable = true;
    wasm-tools.enable = true;
    wasm-bindgen-test-runner.enable = true;
  };

  assertions = [
    {
      assertion =
        config.env.CARGO_TARGET_WASM32_UNKNOWN_UNKNOWN_RUNNER
        == "${pkgs.wasm-bindgen-cli}/bin/wasm-bindgen-test-runner";
      message = "The Cargo runner should work without separately enabling wasm-bindgen.";
    }
  ];

  enterTest = ''
    wasm-pack --version
    wasm-tools --version
    test "$(command -v wasm-bindgen-test-runner)" -ef "$CARGO_TARGET_WASM32_UNKNOWN_UNKNOWN_RUNNER"
  '';
}
