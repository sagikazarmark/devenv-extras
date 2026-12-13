{
  config,
  pkgs,
  ...
}:

{
  worker-build.enable = true;

  assertions = [
    {
      assertion = config.worker-build.cargoLock == null && config.worker-build.version == null;
      message = "Without a Cargo.lock, worker-build.version should default to null.";
    }
    {
      # The module adds zstd to worker-build 0.8.7 when nixpkgs does not have it.
      assertion = config.worker-build.package.name == pkgs.worker-build.name;
      message = "worker-build.package should default to pkgs.worker-build.";
    }
    {
      assertion = builtins.all (p: builtins.elem p config.packages) [
        config.worker-build.package
        pkgs.wasm-bindgen-cli
        pkgs.binaryen
      ];
      message = "worker-build.enable should install worker-build, wasm-bindgen-cli and binaryen.";
    }
    {
      assertion = config.languages.rust.enable;
      message = "worker-build.enable should enable languages.rust.";
    }
    {
      assertion =
        config.languages.rust.wasm.enable
        && builtins.elem "wasm32-unknown-unknown" config.languages.rust.targets;
      message = "worker-build should enable Rust WebAssembly support.";
    }
    {
      # Only evaluated, not built.
      assertion =
        let
          member = config.worker-build.import ./workspace { buildAndTestSubdir = "member"; };
        in
        member.pname == "member" && member.version == "1.2.3";
      message = "worker-build.import should read a version inherited from the workspace.";
    }
  ];
}
