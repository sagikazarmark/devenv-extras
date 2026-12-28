{ lib, runCommand }:

{
  name,
  version,
  binaries ? { },
  artifacts ? { },
  archive ? { },
  checksums ? "none",
}:

let
  # Names are single components, both on disk and inside the tarballs.
  component =
    value:
    lib.throwIfNot (
      builtins.match "[a-zA-Z0-9_][a-zA-Z0-9_.+-]*" value != null
    ) "mkReleaseArtifacts: invalid file name or component '${value}'" value;

  copyFiles =
    directory: files:
    lib.concatStrings (
      lib.mapAttrsToList (filename: source: ''
        cp -L -- ${lib.escapeShellArg "${source}"} "${directory}/${component filename}"
      '') files
    );

  packageTarget = target: package: ''
    found=false
    for binary in ${lib.escapeShellArg "${lib.getBin package}/bin"}/*; do
      [[ -f "$binary" && -x "$binary" ]] || continue
      found=true
      file=''${binary##*/}
      if [[ ! "$file" =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.+-]*$ || -e "stage/$file" ]]; then
        echo "mkReleaseArtifacts: invalid or duplicate archive entry: $file" >&2
        exit 1
      fi
      install -m755 "$binary" "stage/$file"
      (
        cd stage
        tar --format=gnu --mtime=@0 --owner=0 --group=0 --numeric-owner \
          --mode=u+rwX,go=rX -cf - -- * \
          | gzip -n -9 > "$out/''${file}_${component version}_${component target}.tar.gz"
      )
      rm "stage/$file"
    done
    if ! "$found"; then
      echo "mkReleaseArtifacts: no executables in bin/ for ${component target}" >&2
      exit 1
    fi
  '';

  writeChecksums = ''
    cd "$out"
    ${lib.optionalString (checksums == "individual") ''
      for asset in *; do
        sha256sum -- "$asset" > "$asset.sha256"
      done
    ''}
    ${lib.optionalString (checksums == "combined") ''
      sha256sum -- * > SHA256SUMS
    ''}
  '';

  releaseName = "${component name}-release-${component version}";
  targets = lib.mapAttrs (
    target: package:
    runCommand "${releaseName}-${component target}" { } ''
      set -o noclobber -o pipefail
      export LC_ALL=C
      mkdir "$out" stage
      ${copyFiles "stage" (archive.extraFiles or { })}
      ${packageTarget target package}
      ${writeChecksums}
    ''
  ) binaries;
in
assert lib.assertMsg (
  binaries != { } || artifacts != { }
) "mkReleaseArtifacts: no binaries or artifacts";
assert lib.assertMsg (builtins.elem checksums [
  "none"
  "individual"
  "combined"
]) "mkReleaseArtifacts: unsupported checksums mode '${checksums}'";
assert lib.assertMsg (
  (archive.format or "tar.gz") == "tar.gz"
) "mkReleaseArtifacts: only tar.gz is supported";
runCommand releaseName { passthru = { inherit targets; }; } ''
  # Never overwrite an artifact with a generated archive or checksum.
  set -o noclobber -o pipefail
  export LC_ALL=C
  mkdir "$out"
  ${copyFiles "$out" artifacts}

  # Collect only archives: the release checksums also cover standalone artifacts.
  for dir in ${lib.escapeShellArgs (lib.attrValues targets)}; do
    for asset in "$dir"/*.tar.gz; do
      cat "$asset" > "$out/''${asset##*/}"
    done
  done
  ${writeChecksums}
''
