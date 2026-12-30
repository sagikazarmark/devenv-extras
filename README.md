# devenv-extras

[![GitHub Workflow Status](https://img.shields.io/github/actions/workflow/status/sagikazarmark/devenv-extras/ci.yaml?style=flat-square)](https://github.com/sagikazarmark/devenv-extras/actions/workflows/ci.yaml)

Extra packages and modules for [devenv](https://devenv.sh/).

## Quickstart

Add `devenv-extras` to `devenv.yaml` and import its modules:

```yaml
inputs:
  nixpkgs:
    url: github:cachix/devenv-nixpkgs/rolling
  extras:
    url: github:sagikazarmark/devenv-extras
    # Add overlays if needed
    # overlays:
    #   - default

imports:
  - extras/modules
```

Then enable the modules you need in `devenv.nix`:

```nix
{ ... }:

{
  languages.dang.enable = true;
  # languages.blood.enable = true;
  # languages.tailwindcss.enable = true;
  # languages.php.frankenphp.enable = true;
  # languages.rust.dist.enable = true;
  # languages.rust.wasm.enable = true;
  # browsers.firefox.enable = true;
  # dagger.enable = true;
  # dioxus.enable = true;
  # php-ext-rs.enable = true;
  # rust-cross.enable = true;
  # worker-build.enable = true;
  # wrangler.enable = true;
  # services.litellm.enable = true;
  # services.openbao.enable = true;
  # services.restate.enable = true;
  # services.sandbox-agent.enable = true;
}
```

Dang works without an overlay: it uses `pkgs.dang` when available and otherwise
builds the bundled package. Override `languages.dang.package` to choose a different
package explicitly.

If you only need modules that do not require an overlay, you can also add
`flake: false` to the `extras` input.

## Release artifacts

Enable the `release` or `default` overlay in `devenv.yaml` to use
`pkgs.mkReleaseArtifacts`. Choose the output name in `devenv.nix`:

```nix
{ config, pkgs, ... }:

{
  outputs.release = pkgs.mkReleaseArtifacts {
    name = "mytool";
    version = "1.2.3";
    binaries = {
      x86_64-linux = config.outputs.app-x86_64-linux;
      aarch64-linux = config.outputs.app-aarch64-linux;
    };
    archive.extraFiles.LICENSE = ./LICENSE;
    artifacts."worker.tar.gz" = "${config.outputs.cloudflare}/worker.tar.gz";
    checksums = "individual";
  };
}
```

Build the full release or just one of the keys from `binaries`:

```sh
devenv build outputs.release
devenv build outputs.release.targets.x86_64-linux
```

Each `release.targets.<target>` is an independent derivation. It packages only
that target's executables and `archive.extraFiles`, with checksums scoped to
that target. The full release collects those archives and any standalone
`artifacts` into a flat directory and computes checksums over the entire set.

For a local `result` symlink, run:

```sh
out=$(devenv build --no-tui outputs.release | jq -er '."outputs.release"')
nix build "$out" --out-link result
```

- `binaries` maps target labels to packages. Each executable in `bin/` gets
  its own reproducible `<binary>_<version>_<target>.tar.gz`, with the executable
  and any `archive.extraFiles` at the archive root. Use binaries that run
  outside the Nix store: packaging does not bundle their dependencies.
- `artifacts` maps upload names to existing files, copied as-is. Either
  `artifacts` or `binaries` can be used alone. `name` names the Nix output.
- `checksums` defaults to `"none"`. `"individual"` writes a `.sha256` file
  alongside each asset; `"combined"` writes one `SHA256SUMS`. Both work
  with `sha256sum --check` from the output directory.

In a plain flake, use `extras.lib.mkReleaseArtifacts pkgs` directly or enable
`overlays.release`. Attest and publish the resulting files in your release workflow.

## Options

### CI

Automatic CI detection and GitHub Actions metadata use `builtins.getEnv`.
With devenv 2.5 or later, set `impure: true` in `devenv.yaml` or pass
`--impure` on the command line to let Nix read the runner's environment.

Use the `ci` module argument to check for CI (`ci.enabled`) or specifically
for GitHub Actions (`ci.github.enabled`):

```nix
{ ci, ... }:

{
  dotenv.enable = !ci.enabled;
}
```

`ci.enabled` defaults to true when `CI=true` or GitHub Actions is detected
(`GITHUB_ACTIONS=true`). In GitHub Actions, `ci.github` also exposes
`actor`, `event.name`, `ref.full`, `ref.name`, `repository`, `sha` and `job.id`
from the [runner's default environment variables](https://docs.github.com/en/actions/reference/workflows-and-actions/variables#default-environment-variables).
These strings default to `""` outside GitHub Actions or when the variable is
unset.

`ci` is shorthand for `config.integrations.ci`. To simulate GitHub Actions
locally, set `integrations.ci.github.enabled = true;` in `devenv.nix`.

#### CI defaults

When `ci.enabled` and `ci.defaults.enable` are true, projects with
`languages.rust.enable` get `CARGO_TERM_COLOR=always` so Cargo keeps colors
in CI logs. Override it with `env.CARGO_TERM_COLOR = "never";` or set
`integrations.ci.defaults.enable = false;` to disable all CI defaults while keeping
CI detection available.

### Vale

Enable Vale, its language server, and the built-in git hook:

The hook uses devenv's `git-hooks` input. If it is not already configured, add
`git-hooks` with URL `github:cachix/git-hooks.nix` to `devenv.yaml` inputs.

```nix
vale.enable = true;
```

Without settings, `vale.config.file` defaults to `null` for discovery. When both
are null, devenv seeds `.vale.ini` with the quickstart's Microsoft and Vale styles
for Markdown, omitting `StylesPath` to use the devenv-local default. This uses
`files.".vale.ini".copyMode = "seed"`: existing regular files and later edits are
preserved. Devenv's seed mode replaces Nix-store symlinks with writable files.
The seed destination does not set `VALE_CONFIG_PATH`; Vale still discovers its
configuration, though a new `.vale.ini` can shadow a parent-directory config.

Set `vale.config.file = "docs/.vale.ini"` to select an
existing file explicitly without seeding or changing it. Selected paths are exported as absolute
`VALE_CONFIG_PATH` values, including when generated files use symlink mode.

Automatic style downloads are opt-in: set `vale.sync.enable = true` to run
`vale sync` on shell entry. Like devenv's `uv.sync` and JavaScript install
options, this defaults to false. Run `vale sync` manually or enable it before
linting with the starter's Microsoft rules.

To manage the configuration in Nix instead:

```nix
vale = {
  enable = true;
  sync.enable = true;
  config.settings = {
    globalSection = {
      MinAlertLevel = "suggestion";
      Packages = [ "Microsoft" ];
    };
    sections."*.md".BasedOnStyles = [ "Vale" "Microsoft" ];
  };
};
```

Explicit settings use `copy` mode: devenv overwrites the writable file on each
shell entry and adds a generated-file header. The filename defaults to `.vale.ini`
when settings are supplied. Commit the generated output and
check for drift in CI with `devenv shell -- true && git diff --exit-code .vale.ini`.
`vale.config.copyMode` chooses `copy` (default) or `symlink`; it only
affects generated settings. File selection, settings, and materialization are
grouped under `vale.config`. The `copyMode` name matches devenv's
`files.<name>.copyMode` API; `seed` is reserved for the automatic starter rather
than declarative settings.

Settings accept both strings and nonempty lists. Lists are rendered as
comma-separated values, so `[ "Vale" "Microsoft" ]` and `"Vale, Microsoft"`
produce the same INI value.

#### Downloaded and custom styles

`vale.stylesPath` defaults to `"${config.devenv.state}/vale/styles"`. Devenv creates
that directory and exports its absolute path as `VALE_STYLES_PATH`. **An INI
`StylesPath` takes precedence**, including for downloads: omit it to use this
devenv-local directory. Outside devenv, the same config uses Vale's normal
user-level styles directory. Contributors can install Vale and run `vale sync`.

Keep custom rules and vocabularies in a local Vale package, for example:

```text
vale-local/
└── styles/
    ├── House/
    │   └── Terms.yml
    └── config/vocabularies/Project/
        └── accept.txt
```

Add it alongside remote packages and select its styles:

```nix
vale.config.settings = {
  globalSection = {
    Packages = [ "Microsoft" "./vale-local" ];
    Vocab = "Project";
  };
  sections."*.md".BasedOnStyles = [ "Vale" "Microsoft" "House" ];
};
```

Sync copies both sources into the writable styles directory, preserving the
committed originals. Run `vale sync` again after editing custom resources.
Relative package paths are resolved from the working directory; the shell-entry
sync task runs from the devenv root. Use distinct style names to avoid collisions.
See [the source-backed research](docs/research/vale-paths.md) for path precedence
and why multiple search paths or symlink trees are not equivalent to this layout.

Disable the language server with
`vale.lsp.enable = false`, or the hook with `git-hooks.hooks.vale.enable = false`.

### Rust WebAssembly

`languages.rust.wasm.enable` enables Rust and adds `wasm32-unknown-unknown`
alongside your other targets. Enable only the tools you need:

```nix
languages.rust.wasm = {
  enable = true;
  wasm-bindgen.enable = true; # generate JavaScript bindings
  wasm-opt.enable = true;     # optimize WebAssembly with binaryen
  wasm-pack.enable = true;    # package a crate for JavaScript
  wasm-tools.enable = true;   # inspect and validate .wasm files
  wasm-bindgen-test-runner.enable = true;
};
```

The module defaults to the `stable` channel because `nixpkgs` cannot add
targets. Add the Rust overlay if your project doesn't already have it:

```sh
devenv inputs add rust-overlay github:oxalica/rust-overlay --follows nixpkgs
```

If you set `languages.rust.toolchainFile`, list `wasm32-unknown-unknown` in
that file instead. Set `languages.rust.enable = false` to use an external
toolchain.

`wasm-bindgen-cli` must match the `wasm-bindgen` crate exactly. By default,
the module reads its version from `Cargo.lock` at the project root. Use
`languages.rust.wasm.cargoLock` to select another file.

`wasm-bindgen-test-runner.enable` installs the same `wasm-bindgen-cli` package
and sets `CARGO_TARGET_WASM32_UNKNOWN_UNKNOWN_RUNNER` so you can run
`cargo test --target wasm32-unknown-unknown`. You don't need to enable
`wasm-bindgen` separately. For the default Node.js test environment, add
`languages.javascript.enable = true` or provide `node` on `PATH`.

`wasm-pack` and `wasm-tools` use nixpkgs by default. Each accepts a `version`
or a `package` override.

Dioxus and worker-build each enable Rust WASM, `wasm-bindgen` and `wasm-opt`
by default. Set either
tool's `enable` to `false` to omit it from the shell. Their offline `import`
builds still use the configured packages. Both integrations pass their
`cargoLock` to `languages.rust.wasm.cargoLock` by default. If they use
different lockfiles, set the shared option explicitly.

### Dioxus

Add the [Dioxus](https://dioxuslabs.com/) CLI (`dx`) and the tools it runs:
`wasm-bindgen-cli`, esbuild and `wasm-opt` (from binaryen). The Nix build of `dx`
does not download esbuild or `wasm-opt` itself:

```nix
dioxus.enable = true;
```

`dx` must match the `dioxus` crate exactly, so `dioxus.version` defaults to its
version in `Cargo.lock` at the project root. Point `dioxus.cargoLock` at another
lockfile, for example in a workspace subdirectory. Without a lockfile, the
versions are null and `pkgs.dioxus-cli` and `pkgs.wasm-bindgen-cli` are installed.

A version comes from nixpkgs when it has it, including versioned attributes such
as `pkgs.wasm-bindgen-cli_0_2_100`. Otherwise it comes from
[nixpkgs-multiverse](https://github.com/fzakaria/nixpkgs-multiverse) through
devenv's `multiverse` argument, which needs the input:

```sh
devenv inputs add nixpkgs-multiverse github:fzakaria/nixpkgs-multiverse
```

Set `dioxus.esbuild.version` or `languages.rust.wasm.wasm-opt.version` (a
binaryen version) to pin those the same way. Each tool also has a `package` option that overrides its
version. Disable esbuild with `dioxus.esbuild.enable = false`. See
[Rust WebAssembly](#rust-webassembly) for the Rust toolchain and shared tools.

`dioxus.serve.enable` adds a `dioxus` process that runs `dx serve`, which
rebuilds and hot-reloads the app as you edit it:

```nix
dioxus = {
  enable = true;
  serve = {
    enable = true;
    # directory = "app";              # the crate, relative to the project root
    # extraArgs = [ "--hot-patch" ];
  };
};
```

The dev server listens on `127.0.0.1` at a port allocated from 8080; set
`dioxus.serve.host` and `dioxus.serve.port` to change them.
`config.processes.dioxus.ports.http.value` has the allocated port.

For HTTPS, use the [devenv proxy](https://devenv.sh/processes/), which serves the
app with a certificate from the project's mkcert certificate authority. Hot
reloading works through it, because the app connects to the dev server's
WebSocket on the page's own host, with `wss:` on HTTPS pages:

```nix
process.proxy.enable = true;

processes.dioxus.proxy = {
  hostname = "app.localhost";
  https.enable = true;
};
```

When the project has no certificate authority yet, devenv runs `mkcert -install`,
which adds it to the system trust stores so browsers accept the certificate.

`dioxus.import` builds an app with `dx bundle` as a Nix package, for devenv
[outputs](https://devenv.sh/outputs/). Dependencies are vendored from
`Cargo.lock` and `dx` uses the tools above (and the `languages.tailwindcss`
package, if enabled), so the build runs offline:

```nix
{ config, ... }:

{
  dioxus.enable = true;

  outputs.web = config.dioxus.import ./. { };
}
```

`devenv build outputs.web` then builds the bundle: the web app in `public`, and
for fullstack apps the `server` executable next to it. dx reads `Dioxus.toml` as
usual. The second argument takes:

- `platform` (default `"web"`). Other platforms need packaging tools that may
  not work in the Nix sandbox.
- `fullstack = true` builds the server even when the `fullstack` feature of
  `dioxus` is not enabled. dx always builds it when that feature is enabled,
  either on the `dioxus` dependency or through a crate feature in
  `buildFeatures`, so keep it out of those for a client-only bundle.
- `release` (default `true`).
- `buildFeatures` and `buildNoDefaultFeatures` for cargo features.
- `dxFlags`: more flags for `dx bundle`.
- `rustPlatform` to build without the devenv Rust toolchain.

Other arguments go to `rustPlatform.buildRustPackage`, such as
`buildAndTestSubdir` for a crate in a workspace subdirectory, or `buildInputs`
for libraries the server links to.

### worker-build

Add [worker-build](https://github.com/cloudflare/workers-rs), which builds Rust
Cloudflare Workers:

```nix
worker-build.enable = true;
```

`worker-build` is released together with the `worker` crate, so
`worker-build.version` defaults to the version of `worker` in `Cargo.lock`, the
same way as Dioxus: set `worker-build.cargoLock` to read another lockfile, and a
version missing from nixpkgs comes from nixpkgs-multiverse. Without a lockfile,
`pkgs.worker-build` is installed. `worker-build.package` overrides the version.

Like Dioxus, `worker-build.enable` enables [Rust WebAssembly](#rust-webassembly)
and both of its tools by default.

`worker-build.import` builds a worker the same way as `dioxus.import`, and
returns the contents of worker-build's `build` directory:

```nix
outputs.worker = config.worker-build.import ./. { };
```

worker-build would download wasm-bindgen, esbuild and `wasm-opt`, so the build
points it at `languages.rust.wasm.wasm-bindgen.package` (matching `wasm-bindgen` in
`Cargo.lock`), `worker-build.esbuild.package` and `languages.rust.wasm.wasm-opt.package`
instead. The second argument takes `release` (default `true`; `false` builds
with `--dev`), `buildFeatures`, `buildNoDefaultFeatures`, `rustPlatform`, and
`workerBuildFlags` for more worker-build flags. Other arguments go to
`rustPlatform.buildRustPackage`.

### dist

Add [dist](https://github.com/axodotdev/cargo-dist) (cargo-dist), which builds
and publishes releases of Rust projects, to `languages.rust`:

```nix
languages.rust = {
  enable = true;
  dist.enable = true;
};
```

dist refuses to generate CI with a version other than the one its config pins,
so `languages.rust.dist.version` defaults to `cargo-dist-version` in the dist
config at the project root: `[dist]` in `dist-workspace.toml` or `dist.toml`, or
`[workspace.metadata.dist]` or `[package.metadata.dist]` in `Cargo.toml`, in the
order dist looks for them. Point `languages.rust.dist.configFile` at another
config. A version missing from nixpkgs comes from nixpkgs-multiverse, the same
way as Dioxus. Without a config, `pkgs.cargo-dist` is installed.

`languages.rust.dist.package` overrides the version, and needs no
nixpkgs-multiverse input. `languages.rust.dist` does nothing while
`languages.rust` is disabled.

### Rust cross-compilation

Add [cargo-zigbuild](https://github.com/rust-cross/cargo-zigbuild), which
cross-compiles Rust projects with Zig as the linker, so no C toolchain for the
target is needed:

```nix
languages.rust = {
  channel = "stable";
  targets = [ "aarch64-unknown-linux-musl" ];
};

rust-cross.enable = true;
```

`rust-cross.enable` enables `languages.rust` and `languages.zig` (without the Zig
language server) by default, and cargo-zigbuild uses the `languages.zig` compiler.
Add each target to `languages.rust.targets`, then build with
`cargo zigbuild --target aarch64-unknown-linux-musl`.

nixpkgs' cargo-zigbuild cannot link `cdylib` crates for macOS with Zig 0.16 or
later, so `rust-cross.package` uses the prebuilt cargo-zigbuild 0.24.0 release
until nixpkgs has it.

`rust-cross.import` builds a Cargo project for one target as a Nix package, for
devenv [outputs](https://devenv.sh/outputs/). Build one package per target:

```nix
{ config, ... }:

{
  languages.rust = {
    channel = "stable";
    targets = [
      "x86_64-unknown-linux-musl"
      "aarch64-unknown-linux-gnu"
    ];
  };

  rust-cross.enable = true;

  outputs = {
    app-x86_64-linux = config.rust-cross.import ./. { target = "x86_64-unknown-linux-musl"; };
    app-aarch64-linux = config.rust-cross.import ./. { target = "aarch64-unknown-linux-gnu.2.17"; };
  };
}
```

The package has the binaries of the workspace packages in `bin`, and their
`cdylib`, `dylib` and `staticlib` libraries in `lib`. A build for the host target
uses `cargo build`, and builds for any other target use `cargo zigbuild`.
Dependencies are vendored from `Cargo.lock`, so the build runs offline.

The second argument takes:

- `target`: the Rust target. `*-linux-gnu` targets take a glibc version suffix,
  such as `.2.17`; the toolchain needs the target without it. The build fails
  when the devenv Rust toolchain does not have the target.
- `release` (default `true`).
- `buildFeatures` and `buildNoDefaultFeatures` for cargo features.
- `cargoBuildFlags`: more flags for cargo, such as `[ "--bin" "server" ]`.
- `rustPlatform` to build without the devenv Rust toolchain.

Other arguments go to `rustPlatform.buildRustPackage`, such as
`buildAndTestSubdir` for a crate in a workspace subdirectory.

On macOS, builds for macOS targets link against the SDK in
[`apple.sdk`](https://devenv.sh/reference/options/#applesdk). nixpkgs has no
macOS SDK on Linux, so there only crates that do not link Apple frameworks build
for macOS. `universal2-apple-darwin` is not supported: build
`x86_64-apple-darwin` and `aarch64-apple-darwin` separately.

### PHP extensions in Rust

Develop PHP extensions written in Rust with
[ext-php-rs](https://github.com/extphprs/ext-php-rs):

```nix
php-ext-rs.enable = true;
```

`php-ext-rs.enable` enables `languages.rust` and `languages.php` by default, and
points ext-php-rs at the PHP in `php-ext-rs.php` (by default
`languages.php.package`) and bindgen at libclang, so `cargo build` builds the
extension. On macOS it also lets the extension link without PHP's symbols, which
PHP provides when it loads the extension.

`php-ext-rs.import` builds an extension for one PHP package and target as a Nix
package, for devenv [outputs](https://devenv.sh/outputs/):

```nix
{ config, pkgs, ... }:

{
  languages.rust = {
    channel = "stable";
    targets = [ "aarch64-unknown-linux-gnu" ];
  };

  outputs = {
    ext = config.php-ext-rs.import ./. { php = pkgs.php84; };
    ext-aarch64-linux = config.php-ext-rs.import ./. {
      php = pkgs.php84;
      target = "aarch64-unknown-linux-gnu.2.17";
    };
  };
}
```

The package has the extension in `lib/php/extensions/<name>.so`, which nixpkgs'
`php.withExtensions` loads:

```nix
languages.php.package = pkgs.php84.withExtensions ({ enabled, ... }: enabled ++ [ config.outputs.ext ]);
```

`php` is required: an extension only loads into a PHP with the same version,
thread safety (ZTS) and debug mode, such as `pkgs.php84.override { ztsSupport = true; }`
for ZTS. Do not build against `languages.php.package` when the extension is also
added to it.

The name of the extension is `php-ext.extension-name` in `composer.json`, or the
crate name with `-` replaced by `_`; set it with `extensionName`. A crate in a
subdirectory is built from `php-ext.build-path` in `composer.json`, or
`buildAndTestSubdir`. Other arguments go to `rustPlatform.buildRustPackage`.

A build for the host target uses the devenv Rust toolchain and the headers of the
`php` package. Builds for `x86_64-unknown-linux-gnu`, `aarch64-unknown-linux-gnu`
(with an optional glibc version suffix), `x86_64-apple-darwin` and
`aarch64-apple-darwin` cross-compile with `rust-cross.import`, against PHP headers
from PHP's source configured for the target with Zig, so PHP is not built for the
target. Add each target to `languages.rust.targets`.

`php-ext-rs.matrix` builds every combination of PHP packages, variants and
targets, into `php-<version>[-zts]/<target>/<name>.so`:

```nix
outputs.ext = config.php-ext-rs.matrix ./. {
  phps = [ pkgs.php84 pkgs.php85 ];
  variants = [ "nts" "zts" ];
  targets = [ "x86_64-unknown-linux-gnu" "aarch64-unknown-linux-gnu" "aarch64-apple-darwin" ];
};
```

A ZTS build for the host target builds PHP with ZTS, which nixpkgs does not cache;
ZTS builds for other targets only configure PHP.

Outside devenv, `overlays.php-ext-rs` (and `overlays.default`) adds
`buildPhpRustExtension`, `rustPlatform.buildRustPackage` with `php` and
`extensionName` arguments, for the host platform:

```nix
pkgs.buildPhpRustExtension {
  php = pkgs.php84;
  extensionName = "hello";
  version = "0.1.0";
  src = ./.;
  cargoLock.lockFile = ./Cargo.lock;
}
```

Its `passthru.tests.load` checks that PHP loads the extension.

### Wrangler

Add [Wrangler](https://developers.cloudflare.com/workers/wrangler/), and run
workers locally with `wrangler dev`:

```nix
wrangler = {
  enable = true;
  dev = {
    api = { };                          # the worker in ./api
    app.directory = "workers/app";
  };
};
```

Each worker runs in its own `wrangler-<name>` process, with `wrangler --cwd`
set to its directory, so its configuration and custom build (such as
`worker-build`) work unchanged. Ports are allocated from 8787 for HTTP and 9229
for the inspector, counting up in the order of the workers; set `port` and
`inspectorPort` to change them, `config` for a configuration file other than
`wrangler.toml`, `wrangler.json` or `wrangler.jsonc`, `environment` for a
Wrangler environment (`--env`), `vars` for variables (`--var`, taking precedence
over the configuration and `.dev.vars`), and `extraArgs` for more `wrangler dev`
flags. `url` has the local URL of a worker, with its allocated port:

```nix
wrangler.dev.app = {
  environment = "dev";
  vars.PUBLIC_URL = config.wrangler.dev.app.url;
};
```

With an environment, Wrangler names the worker `<name>-<environment>`, which
service bindings and `script_name` in other workers have to use.

A worker is ready when it responds to HTTP: `wrangler dev` accepts connections
before the worker is built, and holds requests until it runs. The probe requests
`/cdn-cgi/local/platform-proxy`, which Wrangler answers without running the
worker; set `ready.path` to probe the worker instead (any response counts), or
`null` to only wait for the port. Processes and tasks with
`after = [ "devenv:processes:wrangler-<name>" ]` start when it is ready.

Local data, such as D1, KV and R2, is kept per worker in
`$DEVENV_STATE/wrangler/state/<name>`; `persistTo` changes the directory. To
apply D1 migrations before the worker starts, list its databases, by binding or
name, in `d1.migrate`. They run with the same directory, configuration and
environment as `wrangler dev`, from the `migrations_dir` of the database:

```nix
wrangler.dev.app.d1.migrate = [ "DB" ];
```

Workers with the same `persistTo` share data with the same IDs, such as a D1
database. Wrangler does not support this across `wrangler dev` sessions: they
crash when they open the directory at the same time, so workers sharing one
start one after the other, each when the one before it is ready. Concurrent
writes to the same database may still fail with `SQLITE_BUSY`. Wrangler
supports sharing data within one session: `wrangler dev -c app/wrangler.toml -c
api/wrangler.toml`, though only the first worker gets a URL.

The sessions reach each other through Wrangler's dev registry: a worker can call
another through a service binding, or use a Durable Object defined in another
with `script_name`. The registry is in the devenv state directory, so workers of
other projects stay apart; `WRANGLER_REGISTRY_PATH` points to it in the shell as
well, and `wrangler.registry = null` uses Wrangler's global one.

With `worker-build.enable`, the processes point worker-build at esbuild and
`wasm-opt` from Nix, and at wasm-bindgen too when its version is known from
`Cargo.lock`, instead of downloading them.

For HTTPS, use the [devenv proxy](https://devenv.sh/processes/) the same way as
for Dioxus. Without a `hostname`, a worker's URL is
`wrangler-<name>.<project>.localhost`, after its process; its inspector gets
`inspector.` in front of that:

```nix
process.proxy.enable = true;

processes.wrangler-app.proxy = {
  hostname = "app.localhost";
  https.enable = true;
};
```

The proxy terminates TLS: `wrangler dev` still receives HTTP, and devenv adds
`X-Forwarded-Proto: https` to HTTPS requests.

### Browsers

Add browsers for testing, with their WebDriver servers:

```nix
browsers = {
  firefox.enable = true;   # Firefox and geckodriver
  chrome.enable = true;    # Chrome and chromedriver
};
```

The shell exports `FIREFOX_BIN` and `CHROME_BIN` with the browser executables.
WebDriver servers find the browser themselves, and on macOS they prefer the one
in `/Applications`, so pass the executable to them, for example as
`moz:firefoxOptions.binary` or `goog:chromeOptions.binary`.
`browsers.<name>.executable` has it in Nix. Turn the WebDriver servers off with
`browsers.<name>.driver.enable = false`.

nixpkgs builds Firefox for Linux and macOS. On macOS it is an app bundle, so a
`firefox` command that runs it is installed as well.

nixpkgs only builds Chromium for Linux, so `browsers.chrome` installs Chromium
on Linux and Google Chrome on macOS. Google Chrome is unfree; allow it in
`devenv.yaml`:

```yaml
nixpkgs:
  permitted_unfree_packages:
    - google-chrome
```

chromedriver only supports the Chrome version with the same major version.
nixpkgs updates Google Chrome and chromedriver for macOS separately, so devenv
warns when they differ. Set `browsers.chrome.package` and
`browsers.chrome.driver.package` to use other packages.

#### Playwright

Install the browsers for [Playwright](https://playwright.dev/), instead of the
ones it downloads:

```nix
browsers.playwright.enable = true;
```

Playwright only finds the browsers of its own version, so
`browsers.playwright.version` defaults to the version of `playwright-core` in
`package-lock.json` at the project root (`browsers.playwright.packageLock`
changes the lockfile), and the browsers come from `playwright-driver` at that
version. Like Dioxus, a version missing from nixpkgs comes from
nixpkgs-multiverse. When neither has it, they come from the newest patch release
of the same minor version, which usually has the same browsers, and devenv
warns. Set the version explicitly for other package managers or for Playwright
for Python.

The shell exports `PLAYWRIGHT_BROWSERS_PATH` and turns off Playwright's
downloads and host requirement checks. Chromium, Firefox and WebKit are installed
by default; choose some of them to download less:

```nix
browsers.playwright = {
  enable = true;
  # Headless Chromium runs chromium-headless-shell.
  browsers = [ "chromium-headless-shell" "firefox" ];
};
```

#### Puppeteer

Point [Puppeteer](https://pptr.dev/) at Chrome from `browsers.chrome`, instead
of the one it downloads:

```nix
browsers.puppeteer.enable = true;
```

This enables `browsers.chrome`, and the shell exports
`PUPPETEER_EXECUTABLE_PATH`, `PUPPETEER_BROWSER` and `PUPPETEER_SKIP_DOWNLOAD`.
Set `browsers.puppeteer.browser = "firefox"` to use Firefox instead. Puppeteer is
tested with one Chrome version, but other recent versions usually work.
`puppeteer-core` does not read these variables: pass
`executablePath: process.env.PUPPETEER_EXECUTABLE_PATH` to `launch` yourself.

#### Lightpanda

Add [Lightpanda](https://lightpanda.io/), a headless browser for automation,
and its server for Puppeteer, Playwright and WebDriver clients:

```nix
browsers.lightpanda = {
  enable = true;
  serve.enable = true;
};
```

`browsers.lightpanda.package` defaults to `lightpanda-bin`, the binaries of a
Lightpanda release for Linux and macOS. Lightpanda's telemetry is turned off
with `LIGHTPANDA_DISABLE_TELEMETRY`; set
`browsers.lightpanda.telemetry.enable = true` to keep it.

To build Lightpanda from source instead, with its flake (Linux only), add the
flake as an input:

```sh
devenv inputs add lightpanda github:lightpanda-io/browser
```

```nix
{ pkgs, inputs, ... }:

{
  browsers.lightpanda.package = inputs.lightpanda.packages.${pkgs.stdenv.hostPlatform.system}.lightpanda;
}
```

The flake builds Lightpanda's main branch, which does not always build with
Nix; when an update breaks it, pin the input to an earlier commit with
`github:lightpanda-io/browser/<commit>`.

`lightpanda fetch` works without the server. Lightpanda is not launched by its
clients but runs as a server that they connect to, so `serve.enable` adds a
`lightpanda` process that runs `lightpanda serve`. `devenv up` starts it, and so
does `devenv test`, before the tests run. It listens on `127.0.0.1` at a port
allocated from 9222; set `browsers.lightpanda.serve.host` and
`browsers.lightpanda.serve.port` to change them. The shell exports
`LIGHTPANDA_URL` with its URL:

```js
// Puppeteer
const browser = await puppeteer.connect({ browserURL: process.env.LIGHTPANDA_URL });
// Playwright
const browser = await chromium.connectOverCDP(process.env.LIGHTPANDA_URL);
```

It serves the Chrome DevTools Protocol by default. Add `webdriver` to
`browsers.lightpanda.serve.protocols` for WebDriver BiDi and classic WebDriver
sessions on the same port, and pass more `lightpanda serve` flags in
`browsers.lightpanda.serve.extraArgs`.

### Blood

Add [blood-nix](https://github.com/grisetio/blood-nix) to your project's
`devenv.yaml`:

```sh
devenv inputs add blood-nix github:grisetio/blood-nix --follows nixpkgs
```

Then enable [Blood](https://github.com/anomalyco/blood) in `devenv.nix`:

```nix
languages.blood.enable = true;
```

The shell includes Blood, Git, LLD and, on Linux, Clang. Blood supports
`x86_64-linux` (x86-64-v3), `aarch64-linux` and `aarch64-darwin` (macOS 15+).
Use `blood test` to run tests and `blood lsp` for your editor.

The compiler comes from the
`toolchain` pin in `workspace.blood` or `package.blood`, then the Blood release
in `package.lock`, then the default release in your locked `blood-nix` input.
Set `languages.blood.projectRoot` if the project is in a subdirectory, or
`languages.blood.version` to override the pin.

On shell entry, blood-nix populates Blood's cache with supported dependencies
from `package.lock` so `blood test --frozen` can run offline. Set
`languages.blood.seedDeps = false` for private dependencies.

To build a package with `devenv build outputs.hello`, pass the project directory
and [buildBloodPackage arguments](https://github.com/grisetio/blood-nix#build-a-blood-package)
to `languages.blood.import`:

```nix
{ config, ... }:

{
  languages.blood.enable = true;

  outputs.hello = config.languages.blood.import ./. {
    pname = "hello";
    version = "0.1.0";
  };
}
```

`languages.blood.package` overrides the compiler for the shell and builds.
With a package override you can omit the `blood-nix` input if you only need
the compiler. The extra tools, cache setup and `import` helper need the input.

### Tailwind CSS

Add the Tailwind CSS CLI and its language server:

```nix
languages.tailwindcss.enable = true;
```

The CLI defaults to `pkgs.tailwindcss_4`; override `languages.tailwindcss.package`
to use a different version. Disable the language server with
`languages.tailwindcss.lsp.enable = false`, or choose another one with
`languages.tailwindcss.lsp.package`.

### FrankenPHP

Add [FrankenPHP](https://frankenphp.dev/), the PHP app server built on Caddy, to
devenv's PHP support:

```nix
languages.php.frankenphp.enable = true;
```

This enables `languages.php` by default. FrankenPHP embeds PHP, so it is built
with `languages.php.package` and loads the same extensions and `ini` directives
as the `php` CLI:

```nix
languages.php = {
  extensions = [ "redis" ];
  ini = ''
    memory_limit = 512M
  '';
  frankenphp.enable = true;
};
```

FrankenPHP needs a thread safe (ZTS) PHP with the embed SAPI, built from
`languages.php.package` with its extensions. The ZTS PHP of nixpkgs' FrankenPHP and
its default extensions come from the binary cache. The FrankenPHP binary and
any extensions added with `languages.php.extensions` are built locally.
Set `languages.php.frankenphp.package` to use another build.

If you set `languages.php.package` yourself, take extensions from the `all`
argument of its extensions function, including patched ones such as
`all.redis.overrideAttrs …`: they are then rebuilt for FrankenPHP's PHP. An
extension built for another PHP, such as one from `pkgs.php.extensions`, fails
evaluation, because FrankenPHP's PHP could not load it.

To run `frankenphp php-server` with `devenv up`:

```nix
languages.php.frankenphp = {
  enable = true;
  serve = {
    enable = true;
    root = "public";
    ini = ''
      display_errors = On
    '';
  };
};
```

The server listens over HTTP on `127.0.0.1` (`languages.php.frankenphp.serve.host`),
on a port allocated from `languages.php.frankenphp.serve.port` (default `8000`);
`config.processes.frankenphp.ports.http.value` has it, and the shell exports its
URL as `FRANKENPHP_URL`, such as `http://127.0.0.1:8000`. The document root is
relative to the devenv root and defaults to it. Caddy's state is kept in
`.devenv/state/frankenphp`.

`serve.ini` holds `php.ini` directives for the server only, like
`languages.php.fpm.phpOptions` for PHP-FPM. They are loaded after
`languages.php.ini`, so they override it, and changing them does not rebuild
FrankenPHP.

To run the application in [worker mode](https://frankenphp.dev/docs/worker/),
set the worker script:

```nix
languages.php.frankenphp.serve.worker.file = "public/index.php";
```

A worker keeps the code it booted with, so the workers restart when files
matching `serve.worker.watch` change. The default is FrankenPHP's pattern,
`./**/*.{env,php,twig,yaml,yml}`; set it to `[ ]` to disable watching.
`serve.worker.count` sets the number of workers, two per CPU by default.

Paths are strings relative to the devenv root, not Nix paths: a Nix path is
copied to the Nix store, so the server would run and watch that copy instead of
your files. Pass more `frankenphp php-server` flags in `serve.extraArgs`.

#### Caddyfile

For configuration that `php-server` has no flags for, such as `index`, thread
limits or several sites, run a Caddyfile with `frankenphp run` instead:

```nix
languages.php.frankenphp.serve = {
  enable = true;
  root = "public";
  caddyfile = "Caddyfile";
};
```

devenv restarts the server when the Caddyfile changes; add more files to restart
for, such as imported ones, to `processes.frankenphp.watch.paths`. A Caddyfile in
the Nix store is not watched. The process sets the variables that
[FrankenPHP's Caddyfile](https://github.com/php/frankenphp/blob/main/caddy/frankenphp/Caddyfile)
reads, so that file works unchanged:

- `SERVER_NAME` is `http://:<port>`, a site on the allocated port for any host.
- `SERVER_ROOT` is `serve.root`.
- `CADDY_GLOBAL_OPTIONS` is `default_bind <serve.host>`.

Serve `{$SERVER_NAME}` in your own Caddyfile too, so that `FRANKENPHP_URL` and
the readiness check reach it. Override these variables, or set others such as
`FRANKENPHP_CONFIG`, in `processes.frankenphp.env`. Configure workers in the
Caddyfile: `serve.worker` only applies to `php-server`.

Caddy's admin API listens on a Unix socket, `$DEVENV_RUNTIME/frankenphp-admin.sock`,
instead of port 2019, so several projects can run at once. Reach it with
`curl --unix-socket "$DEVENV_RUNTIME/frankenphp-admin.sock" http://localhost/config/`.

#### HTTPS and `.localhost` URLs

devenv's [process proxy](https://devenv.sh/processes/#friendly-localhost-urls)
gives the server a stable URL, `http://frankenphp.<project>.localhost`, whatever
port it gets. It also serves HTTPS with a local mkcert certificate authority:

```nix
process.proxy.enable = true;
processes.frankenphp.proxy.https.enable = true;
```

Use the proxy rather than FrankenPHP's `--domain` flag, which switches the server
to port 443 and to Caddy's own certificate authority. `FRANKENPHP_URL` still
points at the server itself. Behind the proxy, PHP sees plain HTTP requests with
`X-Forwarded-Proto`, `X-Forwarded-Host` and `X-Forwarded-For` headers: configure
your framework to trust the proxy, such as Symfony's `trusted_proxies` or
Laravel's `TrustProxies` middleware, to generate HTTPS URLs.

#### Testing several PHP versions and modes

To run the same application on several PHP versions, or with and without
worker mode, define a [profile](https://devenv.sh/profiles/) for each version
and mode:

```nix
languages.php.frankenphp = {
  enable = true;
  serve = {
    enable = true;
    root = "public";
  };
};

profiles = {
  php84.module.languages.php.version = "8.4";
  php85.module.languages.php.version = "8.5";
  worker.module.languages.php.frankenphp.serve.worker.file = "public/index.php";
};
```

Profiles compose, so each combination is a set of flags rather than another
profile:

```sh
devenv --profile php84 up
devenv --profile php85 --profile worker up
```

FrankenPHP follows the profile's PHP version, with the extensions and `ini`
directives of `languages.php`. Each combination of profiles has its own state
and runtime directories. In CI, run one combination per job of a matrix, such as
`devenv --profile php84 --profile worker test`: each job then builds only its
own PHP. A PHP version other than nixpkgs' default is built from source, so
push the builds to a binary cache, such as with
[cachix-action](https://github.com/cachix/cachix-action), to build each version once.

### LiteLLM

Run a [LiteLLM](https://docs.litellm.ai/) proxy with `devenv up`:

```nix
services.litellm = {
  enable = true;
  settings.model_list = [
    {
      model_name = "claude-sonnet";
      litellm_params = {
        model = "anthropic/claude-sonnet-4-5";
        api_key = "os.environ/ANTHROPIC_API_KEY";
      };
    }
  ];
};
```

`services.litellm.settings` is rendered to the proxy's
[config file](https://docs.litellm.ai/docs/proxy/configs). The server port is
allocated from `services.litellm.port` (default `4000`). The shell exports
`LITELLM_PROXY_URL` (read by the `litellm-proxy` CLI) and `LITELLM_PROXY_API_BASE`
(read by the LiteLLM SDK for `litellm_proxy/` models) pointing at the managed
server. Telemetry is disabled by default.

LiteLLM 1.106 and later refuse to start without a master key. The proxy listens
on `127.0.0.1` by default, so `services.litellm.permitWeakOrUnsetMasterKey` lets
it start without one, accepting every request. On any other `host` the option
defaults to `false`, and the proxy needs a master key in `LITELLM_MASTER_KEY`.
Keep it out of `devenv.nix` (the Nix store is world-readable), for example with
devenv's [dotenv integration](https://devenv.sh/integrations/dotenv/) and a
`.env` file:

```nix
dotenv.enable = true;

services.litellm = {
  enable = true;
  host = "0.0.0.0";
};
```

Clients then authenticate with `Authorization: Bearer <master key>`.

When devenv's [Ollama service](https://devenv.sh/services/ollama/) is enabled as
well, LiteLLM routes `ollama/<model>` to the managed Ollama server and starts after
Ollama is ready:

```nix
services.ollama = {
  enable = true;
  loadModels = [ "gemma3" ];
};

services.litellm.enable = true;
```

Models in `services.ollama.loadModels` are listed explicitly so clients discover
them through `/v1/models`; any other pulled model is reachable through a wildcard
route. Change the prefix with `services.litellm.ollama.prefix`, the listed models
with `services.litellm.ollama.models`, or disable the integration with
`services.litellm.ollama.enable = false`.

devenv-extras used to provide `services.ollama`; it moved to devenv with the same
options. If the option is missing, update devenv's modules with `devenv update`.

### OpenBao

Run an [OpenBao](https://openbao.org/) server with `devenv up`:

```nix
services.openbao.enable = true;
```

Unlike `bao server -dev`, the server keeps its data across restarts. On the first
start, it initializes itself with
[self-initialization](https://openbao.org/docs/configuration/self-init/) and
unseals itself on every start with a
[static seal](https://openbao.org/docs/configuration/seal/static/) key, generated
in `.devenv/state/openbao/unseal.key`. There are no unseal keys or root token to
copy: self-initialization creates a token with the root policy and the ID from
`services.openbao.token` (default `root`), and mounts a KV version 2 secrets engine
at `secret/`, like the development server.

The API port is allocated from `services.openbao.port` (default `8200`), and the
cluster listener, which OpenBao always starts, from `services.openbao.clusterPort`
(default `8201`). The shell exports `BAO_ADDR` and `BAO_TOKEN`, so `bao` works
without extra configuration:

```sh
bao kv put secret/app api_key=secret
```

It also exports `VAULT_ADDR` and `VAULT_TOKEN` for clients that only support
Vault, such as Terraform. Disable them with `services.openbao.exportVaultEnv = false`.
The web UI is served at `$BAO_ADDR/ui`.

Add your own requests to run during self-initialization, such as enabling auth
methods or writing secrets. Requests can read the server's environment, set with
`services.openbao.environmentVariables`:

```nix
services.openbao = {
  enable = true;
  environmentVariables.ADMIN_PASSWORD = "admin";
  initialize = [
    {
      name = "userpass";
      requests = [
        {
          name = "enable-userpass";
          operation = "update";
          path = "sys/auth/userpass";
          data.type = "userpass";
        }
        {
          name = "add-admin";
          operation = "update";
          path = "auth/userpass/users/admin";
          data = {
            password = {
              eval_source = "env";
              eval_type = "string";
              env_var = "ADMIN_PASSWORD";
            };
            token_policies = [ "root" ];
          };
        }
      ];
    }
  ];
};
```

Self-initialization only runs against empty storage, so changes to `token`, `kv`
or `initialize` apply only after removing the data directory. Devenv prints a
warning with the directory to remove when they change.

Data is stored with the `pebbledb` backend on OpenBao 2.7 and later, which removed
the `file` backend, and with `file` before. Each backend has its own directory
under `.devenv/state/openbao`. Set `services.openbao.storage.backend = "raft"` to
use integrated storage instead; its first start takes several seconds. Use
`services.openbao.settings` for any other
[server configuration](https://openbao.org/docs/configuration/), such as
`log_level`.

The server listens on plain HTTP. For HTTPS, use the
[devenv proxy](https://devenv.sh/processes/), which serves OpenBao with a
certificate from the project's mkcert certificate authority. The client variables
are defaults, so pointing them at the proxy is a plain override:

```nix
process.proxy.enable = true;

processes.openbao.proxy = {
  hostname = "openbao.localhost";
  https.enable = true;
};

# Optional: point clients at the proxy instead of the direct port.
env.BAO_ADDR = "https://openbao.localhost";
```

`VAULT_ADDR` and `VAULT_TOKEN` follow `BAO_ADDR` and `BAO_TOKEN`. If the
certificate authority is not trusted by the system, also set
`env.BAO_CACERT = "${config.env.DEVENV_STATE}/mkcert/rootCA.pem"`.

### Restate

Run a [Restate](https://restate.dev/) server with `devenv up`.

Restate is unfree, and nixpkgs builds it from source, which takes a long time.
[nix-restate](https://github.com/sagikazarmark/nix-restate) packages the official
release binaries as `restate-bin`. Add it to `devenv.yaml`:

```yaml
inputs:
  nix-restate:
    url: github:sagikazarmark/nix-restate
    inputs:
      nixpkgs:
        follows: nixpkgs
```

Then enable the service with that package:

```nix
{ pkgs, inputs, ... }:

{
  services.restate = {
    enable = true;
    package = inputs.nix-restate.packages.${pkgs.stdenv.hostPlatform.system}.restate-bin;
  };
}
```

The default, `pkgs.restate`, requires `nixpkgs.allow_unfree: true` (or
`nixpkgs.permitted_unfree_packages: [ restate ]`) in `devenv.yaml`.

The ingress port is allocated from `services.restate.port` (default `8080`), the
admin API from `services.restate.adminPort` (default `9070`) and node-to-node
communication from `services.restate.nodePort` (default `5122`). The shell exports
`RESTATE_ADMIN_URL`, `RESTATE_INGRESS_URL` and `RESTATECTL_ADDRESS`, so `restate`
and `restatectl` work without extra configuration. It also sets
`RESTATE_ENVIRONMENT=local`, so that a CLI environment selected in
`~/.config/restate`, such as a Restate Cloud one, does not apply to the managed
server. The web UI is served at `$RESTATE_ADMIN_URL/ui`.

Data is stored in `.devenv/state/restate`, under a fixed node name
(`services.restate.nodeName`, default `devenv`): Restate defaults to the hostname,
and the node's data becomes unusable when it changes. The server listens on TCP only, because
Unix sockets created under the data directory easily exceed the socket path length
limit. Telemetry is disabled, and the server provisions 4 partitions with 512 MiB
of RocksDB memory instead of the production defaults. Use
`services.restate.settings` for any other
[server configuration](https://docs.restate.dev/references/server-config):

```nix
services.restate.settings = {
  default-journal-retention = "7d";
  worker.invoker.inactivity-timeout = "5m";
};
```

Partitions are only provisioned on the first start: remove the data directory to
change them.

Register service deployments once Restate and the processes serving them are ready:

```nix
{ config, ... }:

{
  processes.greeter = {
    exec = "npm run dev";
    ports.http.allocate = 9080;
    env.PORT = toString config.processes.greeter.ports.http.value;
  };

  services.restate.deployments.greeter = {
    uri = "http://127.0.0.1:${toString config.processes.greeter.ports.http.value}";
    after = [ "devenv:processes:greeter" ];
  };
}
```

Each deployment is registered by a `devenv:restate:register-<name>` task with
`restate deployments register`, replacing an earlier registration of the same
endpoint (disable with `force = false`). A process in `after` needs a
[ready probe](https://devenv.sh/processes/#ready-probes) or allocated ports.
Registration runs when Restate starts: after changing services, register them
again with `restate deployments register --force <uri>`. Before devenv 2.3.2,
`devenv up` skips tasks that run after a process: use `devenv up --mode all`.
Set `http1 = true` for endpoints that only support HTTP/1.1, such as `wrangler dev`.

The client variables are defaults, so you can point them at the
[devenv proxy](https://devenv.sh/processes/), like with OpenBao.

### Reference

See the generated option reference: [docs/reference/options.md](docs/reference/options.md).

Regenerate it after changing module options:

```sh
devenv shell -- generate-docs
```

## Testing

Run all fixture tests:

```sh
devenv test
```

Run flake checks:

```sh
nix flake check
```
