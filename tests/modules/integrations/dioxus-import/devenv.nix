{ config, ... }:

{
  languages.tailwindcss.enable = true;

  dioxus.enable = true;

  outputs.web = config.dioxus.import ./. {
    buildFeatures = [ "greeting" ];
  };

  # Building the shell builds the output, so .test.sh can check it.
  env.DIOXUS_OUTPUT = config.outputs.web;

  assertions = [
    {
      assertion = config.languages.rust.enable;
      message = "dioxus.enable should enable languages.rust.";
    }
    {
      assertion = config.languages.rust.targets == [ "wasm32-unknown-unknown" ];
      message = "dioxus should add the WebAssembly target automatically.";
    }
  ];
}
