{ config, ... }:

{
  languages.blood.enable = true;

  outputs.hello = config.languages.blood.import ./. {
    pname = "hello";
    version = "0.1.0";
  };

  env.BLOOD_TEST_OUTPUT = config.outputs.hello;

  enterTest = ''
    set -euo pipefail
    blood --version | grep -F 'blood ${config.languages.blood.package.version}'
    blood test --frozen
    test "$(blood run --frozen)" = "Hello from Blood!"
    test "$("$BLOOD_TEST_OUTPUT/bin/hello")" = "Hello from Blood!"
  '';
}
