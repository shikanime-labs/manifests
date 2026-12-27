{
  description = "Kubernetes manifests for self-hosted applications";

  inputs = {
    devenv = {
      inputs = {
        flake-parts.follows = "flake-parts";
        git-hooks.follows = "git-hooks";
        nixpkgs.follows = "nixpkgs";
      };
      url = "github:cachix/devenv";
    };

    devlib = {
      inputs = {
        devenv.follows = "devenv";
        flake-parts.follows = "flake-parts";
        git-hooks.follows = "git-hooks";
        nixpkgs.follows = "nixpkgs";
        treefmt-nix.follows = "treefmt-nix";
      };
      url = "github:shikanime-labs/devlib";
    };

    flake-parts = {
      inputs.nixpkgs-lib.follows = "nixpkgs";
      url = "github:hercules-ci/flake-parts";
    };

    git-hooks = {
      inputs.nixpkgs.follows = "nixpkgs";
      url = "github:cachix/git-hooks.nix";
    };

    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";

    treefmt-nix = {
      inputs.nixpkgs.follows = "nixpkgs";
      url = "github:numtide/treefmt-nix";
    };
  };

  nixConfig = {
    extra-substituters = [
      "https://cachix.cachix.org"
      "https://devenv.cachix.org"
      "https://shikanime.cachix.org"
      "https://shikanime-studio.cachix.org"
    ];
    extra-trusted-public-keys = [
      "cachix.cachix.org-1:eWNHQldwUO7G2VkjpnjDbWwy4KQ/HNxht7H4SSoMckM="
      "devenv.cachix.org-1:w1cLUi8dv3hnoSPGAuibQv+f9TZLr6cv/Hm9XgU50cw="
      "shikanime.cachix.org-1:OrpjVTH6RzYf2R97IqcTWdLRejF6+XbpFNNZJxKG8Ts="
      "shikanime-studio.cachix.org-1:KxV6aDFU81wzoR9u6pF1uq0dQbUuKbodOSP8/EJHXO0="
    ];
  };

  outputs =
    inputs@{
      devenv,
      devlib,
      flake-parts,
      git-hooks,
      treefmt-nix,
      ...
    }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        devenv.flakeModule
        devlib.flakeModule
        git-hooks.flakeModule
        treefmt-nix.flakeModule
      ];

      perSystem = { lib, pkgs, ... }: with lib;
        {
          checks.kubeconform =
            let
              crdSchemas = pkgs.fetchFromGitHub {
                owner = "datreeio";
                repo = "CRDs-catalog";
                rev = "b2fda0af6c83ddb67f0f3190d0170c5daac622e6";
                hash = "sha256-piYmmbYL7HSA3poZFeS2L8ZalOCYJ+ZbFltWAmcgm/4=";
              };

              kubernetesSchemas = pkgs.fetchFromGitHub {
                owner = "yannh";
                repo = "kubernetes-json-schema";
                rev = "d1c4696e4196b30341bd6831f1eaead0585ce936";
                sparseCheckout = [ "master-standalone-strict" ];
                hash = "sha256-gXl+OWo+cywIDgFlKfFmEJO0U19df8f9rz8l7XossJ8=";
              };

              validate = pkgs.writeShellApplication {
                name = "validate";
                runtimeInputs = [
                  pkgs.kubeconform
                  pkgs.kustomize
                ];
                text = ''
                  dir="$(dirname "$1")"
                  if ! output="$(
                    exec 2>&1
                    kustomize build "$dir" | kubeconform \
                      -ignore-missing-schemas \
                      -schema-location '${kubernetesSchemas}/master-standalone-strict/{{.ResourceKind}}{{.KindSuffix}}.json' \
                      -schema-location '${crdSchemas}/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json' \
                      -strict
                  )"; then
                    printf '%s:\n%s\n' "$dir" "$output"
                    exit 1
                  fi
                '';
              };
            in
            # KubeVirt and CDI load their upstream release files by URL, which the
            # sandbox can't reach.
            pkgs.runCommand "kubeconform-check" { src = ./.; } ''
              cd "$src"
              find . -name kustomization.yaml \
                -not -path '*/components/*' \
                -not -path '*/cdi/*' \
                -not -path '*/kubevirt/*' \
                -print0 \
                | xargs -0 -n 1 -P "$NIX_BUILD_CORES" ${getExe validate}
              touch "$out"
            '';

          devenv = {
            modules = [
              {
                sops = {
                  enable = true;
                  settings =
                    let
                      # Workstations (Included in all environments)
                      nixtar = "age1x9v4ps90txy9mk4392uya93tyzx40te4dvns4chg5s6q8mfy03ns74jpay";
                      workstations = [ nixtar ];

                      # Overlays mapping definition
                      overlays = [
                        {
                          name = "nishir";
                          keys = [ "age180env8qky8pun6hdys9ql5m5epnr09ag8g4h72q9mesujryy3gnsm9e85p" ];
                        }
                      ];

                      # Helper function to generate rules for a specific overlay environment
                      makeRulesForOverlay =
                        env:
                        let
                          keyGroup = [ { age = workstations ++ env.keys; } ];
                        in
                        [
                          {
                            path_regex = "apps/bazarr/overlays/${env.name}(.*)?/bazarr/config\\.enc\\.yaml";
                            encrypted_regex = "^(apikey|api_key|password|token|cookies|passkey|flask_secret_key|encryption_key|hashed_password|anti_captcha_key|gemini_key)$";
                            key_groups = keyGroup;
                          }
                          {
                            path_regex = "apps/authelia/overlays/${env.name}(.*)?/authelia/configuration\\.enc\\.yaml";
                            encrypted_regex = "^(key|secret|password|encryption_key|jwt_secret|hmac_secret|client_secret)$";
                            key_groups = keyGroup;
                          }
                          {
                            path_regex = "apps/hermes-agent/overlays/${env.name}(.*)?/hermes-agent/hosts\\.enc\\.yaml";
                            encrypted_regex = "^(oauth_token)$";
                            key_groups = keyGroup;
                          }
                          {
                            path_regex = "apps/immich/overlays/${env.name}(.*)?/immich/config\\.enc\\.yaml";
                            encrypted_regex = "^(clientSecret|password)$";
                            key_groups = keyGroup;
                          }
                          {
                            path_regex = "apps/forgejo/overlays/${env.name}(.*)?/forgejo/app\\.enc\\.ini";
                            encrypted_regex = "^(PASSWD|SECRET_KEY|INTERNAL_TOKEN|LFS_JWT_SECRET|JWT_SECRET|PASSWORD)$";
                            key_groups = keyGroup;
                          }
                          {
                            path_regex = "apps/synapse/overlays/${env.name}(.*)?/synapse/homeserver\\.enc\\.yaml";
                            encrypted_regex = "^(registration_shared_secret|form_secret|macaroon_secret_key|client_secret)$";
                            key_groups = keyGroup;
                          }
                          {
                            path_regex = "apps/mautrix/.+/overlays/${env.name}(.*)?/matrix-.+/config\\.enc\\.yaml";
                            encrypted_regex = "^(avatar_proxy_key|as_token|hs_token|pickle_key|server_key|shared_secret|signing_key|login_shared_secret_map|secrets)$";
                            key_groups = keyGroup;
                          }
                          {
                            path_regex = "apps/mautrix/.+/overlays/${env.name}(.*)?/matrix-.+/(registration|doublepuppet)\\.enc\\.yaml";
                            encrypted_regex = "^(as_token|hs_token)$";
                            key_groups = keyGroup;
                          }
                          {
                            path_regex = "(apps|configs|infrastructure)/.+/overlays/${env.name}(.*)?/.*\\.enc(\\..*)?";
                            key_groups = keyGroup;
                          }
                          {
                            path_regex = "clusters/${env.name}/overlays/.+/.*\\.enc(\\..*)?";
                            key_groups = keyGroup;
                          }
                        ];
                    in
                    {
                      creation_rules = concatMap makeRulesForOverlay overlays;
                    };
                };
              }
            ];
            shells.default = {
              imports = [
                devlib.devenvModules.alchemy
                devlib.devenvModules.git
                devlib.devenvModules.nix
                devlib.devenvModules.shell
              ];

              languages.lua.enable = true;

              packages = [
                pkgs.age
                pkgs.caddy
                pkgs.clusterctl
                pkgs.docker
                pkgs.egctl
                pkgs.fluxcd
                pkgs.fluxcd-operator
                pkgs.gatekeeper
                pkgs.gcx
                pkgs.grafanactl
                pkgs.kubectl
                pkgs.kubevirt
                pkgs.kubernetes-helm
                pkgs.kustomize
                pkgs.prometheus-alertmanager
                pkgs.ssh-to-age
                pkgs.skaffold
                pkgs.victorialogs
              ];

              treefmt.config.settings = {
                formatter.oxfmt.options = [ "--no-error-on-unmatched-pattern" ];
                global.excludes = [ "*.excalidraw" ];
              };
            };
          };
        };

      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
    };
}
