{ config, ... }:

{
  worker-build.enable = true;

  outputs.worker = config.worker-build.import ./. {
    buildFeatures = [ "greeting" ];
  };

  # Building the shell builds the output, so .test.sh can check it.
  env.WORKER_BUILD_OUTPUT = config.outputs.worker;

  assertions = [
    {
      assertion = config.languages.rust.enable;
      message = "worker-build.enable should enable languages.rust.";
    }
    {
      assertion = config.languages.rust.targets == [ "wasm32-unknown-unknown" ];
      message = "worker-build should add the WebAssembly target automatically.";
    }
    {
      assertion = config.languages.rust.wasm.wasm-bindgen.version == "0.2.129";
      message = "languages.rust.wasm.wasm-bindgen.version should default to the wasm-bindgen version in Cargo.lock.";
    }
  ];
}
