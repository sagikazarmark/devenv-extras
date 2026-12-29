{ pkgs }:

let
  tools = pkgs.runCommand "tools" { } ''
    mkdir -p "$out/bin"
    echo hello > "$out/bin/hello"
    chmod +x "$out/bin/hello"
    ln -s hello "$out/bin/alias"
    touch "$out/bin/ignored"
  '';
  worker = pkgs.writeText "worker.tar.gz" "already packaged";
  license = pkgs.writeText "LICENSE" "example license";
  release = pkgs.mkReleaseArtifacts {
    name = "example";
    version = "1.2.3";
    artifacts."worker.tar.gz" = worker;
  };
  mustNotBuild = pkgs.runCommand "unrelated-release-input" { } "exit 1";
  isolated = pkgs.mkReleaseArtifacts {
    name = "example";
    version = "1.2.3";
    binaries = {
      x86_64-linux = tools;
      aarch64-darwin = mustNotBuild;
    };
    archive.extraFiles.LICENSE = license;
    artifacts."worker.tar.gz" = mustNotBuild;
  };
  build =
    checksums:
    pkgs.mkReleaseArtifacts {
      inherit checksums;
      name = "example";
      version = "1.2.3";
      binaries = {
        x86_64-linux = tools;
        aarch64-darwin = tools;
      };
      archive.extraFiles.LICENSE = license;
      artifacts."worker.tar.gz" = worker;
    };
in
pkgs.runCommand "check-release-artifacts" { } ''
  cd ${release}
  test "$(ls)" = worker.tar.gz
  test ! -L worker.tar.gz
  cmp worker.tar.gz ${worker}

  cd ${isolated.targets.x86_64-linux}
  test "$(ls | wc -l)" -eq 2
  for file in hello alias; do
    archive="''${file}_1.2.3_x86_64-linux.tar.gz"
    cmp "$archive" "${build "combined"}/$archive"
  done

  cd ${(build "combined").targets.aarch64-darwin}
  test "$(ls | wc -l)" -eq 3
  test "$(wc -l < SHA256SUMS)" -eq 2
  sha256sum --check SHA256SUMS

  cd ${(build "individual").targets.x86_64-linux}
  test "$(ls | wc -l)" -eq 4
  sha256sum --check ./*.sha256

  cd ${build "combined"}
  test "$(ls | wc -l)" -eq 6
  test "$(wc -l < SHA256SUMS)" -eq 5
  sha256sum --check SHA256SUMS
  for file in hello alias; do
    archive="''${file}_1.2.3_x86_64-linux.tar.gz"
    cmp "$archive" "''${file}_1.2.3_aarch64-darwin.tar.gz"
    mkdir "$TMPDIR/$file"
    tar -xzf "$archive" -C "$TMPDIR/$file"
    test "$(ls "$TMPDIR/$file" | wc -l)" -eq 2
    test -x "$TMPDIR/$file/$file"
    test ! -L "$TMPDIR/$file/$file"
    cmp "$TMPDIR/$file/$file" ${tools}/bin/hello
    cmp "$TMPDIR/$file/LICENSE" ${license}
  done

  cd ${build "individual"}
  test "$(ls | wc -l)" -eq 10
  for asset in *.tar.gz; do
    sha256sum --check "$asset.sha256"
    cmp "$asset" "${build "combined"}/$asset"
  done
  touch "$out"
''
