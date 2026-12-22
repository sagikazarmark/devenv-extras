{ ci, lib, ... }:

let
  inherit (ci) github;
in
{
  enterTest = ''
    set -euo pipefail

    if [[ ''${GITHUB_ACTIONS:-} == true ]]; then
      test ${lib.boolToString ci.enabled} = true
      test ${lib.boolToString github.enabled} = true
      test ${lib.escapeShellArg github.actor} = "''${GITHUB_ACTOR:-}"
      test ${lib.escapeShellArg github.event.name} = "''${GITHUB_EVENT_NAME:-}"
      test ${lib.escapeShellArg github.ref.full} = "''${GITHUB_REF:-}"
      test ${lib.escapeShellArg github.ref.name} = "''${GITHUB_REF_NAME:-}"
      test ${lib.escapeShellArg github.repository} = "''${GITHUB_REPOSITORY:-}"
      test ${lib.escapeShellArg github.sha} = "''${GITHUB_SHA:-}"
      test ${lib.escapeShellArg github.job.id} = "''${GITHUB_JOB:-}"
    else
      test ${lib.boolToString github.enabled} = false
      test -z ${lib.escapeShellArg github.repository}
      if [[ ''${CI:-} == true ]]; then
        test ${lib.boolToString ci.enabled} = true
      else
        test ${lib.boolToString ci.enabled} = false
      fi
    fi
  '';
}
