{ config, lib, ... }:

let
  githubString =
    variable: description:
    lib.mkOption {
      type = lib.types.str;
      default = if config.ciContext.github.enabled then builtins.getEnv variable else "";
      defaultText = lib.literalExpression ''if ci.github.enabled then builtins.getEnv "${variable}" else ""'';
      inherit description;
    };
in
{
  imports = [ ./defaults/languages/rust.nix ];

  # devenv reserves config.ci for the list of packages built by ciDerivation.
  config._module.args.ci = config.ciContext;

  options.ciContext = {
    enabled = lib.mkOption {
      type = lib.types.bool;
      default = builtins.getEnv "CI" == "true" || config.ciContext.github.enabled;
      defaultText = lib.literalExpression ''builtins.getEnv "CI" == "true" || ci.github.enabled'';
      description = "Whether devenv is running in CI.";
    };

    defaults.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Apply CI-specific defaults when running in CI.";
    };

    github = {
      enabled = lib.mkOption {
        type = lib.types.bool;
        default = builtins.getEnv "GITHUB_ACTIONS" == "true";
        defaultText = lib.literalExpression ''builtins.getEnv "GITHUB_ACTIONS" == "true"'';
        description = "Whether devenv is running in GitHub Actions.";
      };

      actor = githubString "GITHUB_ACTOR" "The account that triggered the initial workflow run.";
      event.name = githubString "GITHUB_EVENT_NAME" "The event that triggered the workflow.";
      ref.full = githubString "GITHUB_REF" "The fully qualified Git ref for the workflow run.";
      ref.name = githubString "GITHUB_REF_NAME" "The short name of the Git ref for the workflow run.";
      repository = githubString "GITHUB_REPOSITORY" "The repository in `owner/name` format.";
      sha = githubString "GITHUB_SHA" "The commit SHA for the workflow run.";
      job.id = githubString "GITHUB_JOB" "The job ID defined in the workflow file.";
    };
  };
}
