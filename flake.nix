{
  inputs = {
    devenv = {
      url = "github:cachix/devenv";
      inputs = {
        flake-parts.follows = "flake-parts";
        git-hooks.follows = "git-hooks";
        nixpkgs.follows = "nixpkgs";
      };
    };

    devlib = {
      url = "github:shikanime-labs/devlib";
      inputs = {
        devenv.follows = "devenv";
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
        git-hooks.follows = "git-hooks";
        treefmt-nix.follows = "treefmt-nix";
      };
    };

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    git-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";

    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    wharf = {
      url = "github:shikanime-labs/wharf";
      inputs = {
        devenv.follows = "devenv";
        devlib.follows = "devlib";
        flake-parts.follows = "flake-parts";
        git-hooks.follows = "git-hooks";
        nixpkgs.follows = "nixpkgs";
        treefmt-nix.follows = "treefmt-nix";
      };
    };
  };

  nixConfig = {
    extra-substituters = [
      "https://cachix.cachix.org"
      "https://devenv.cachix.org"
      "https://shikanime.cachix.org"
    ];
    extra-trusted-public-keys = [
      "cachix.cachix.org-1:eWNHQldwUO7G2VkjpnjDbWwy4KQ/HNxht7H4SSoMckM="
      "devenv.cachix.org-1:w1cLUi8dv3hnoSPGAuibQv+f9TZLr6cv/Hm9XgU50cw="
      "shikanime.cachix.org-1:OrpjVTH6RzYf2R97IqcTWdLRejF6+XbpFNNZJxKG8Ts="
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
        devlib.flakeModule
        devenv.flakeModule
        git-hooks.flakeModule
        treefmt-nix.flakeModule
      ];
      perSystem =
        {
          lib,
          pkgs,
          system,
          ...
        }:
        with lib;
        {
          packages = optionalAttrs (system == "x86_64-linux" || system == "aarch64-linux") {
            inference-normalize-oci-image = pkgs.callPackage ./pkgs/inference-normalize-oci-image/default.nix {
              inference-normalize = pkgs.callPackage ./pkgs/inference-normalize/default.nix { };
            };
          };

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
                          keys = [ "age1f4yuh4j3gqafjduusfpxz3na9xtwth9s6gznq043mfex0zglp5jqkkdm64" ];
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
                            path_regex = "apps/qbittorrent/overlays/${env.name}(.*)?/qbittorrent/qBittorrent\\.enc\\.conf";
                            encrypted_regex = "^(WebUI\\\\Password_PBKDF2|MailNotification\\\\password|WebUI\\\\ServerDomains)$";
                            key_groups = keyGroup;
                          }
                          {
                            path_regex = "apps/hermes-agent/gateway/overlays/${env.name}(.*)?/hermes-agent-ssh/id_ed25519\\.enc\\.yaml";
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
                devlib.devenvModules.git
                devlib.devenvModules.nix
                devlib.devenvModules.opentofu
                devlib.devenvModules.rust
                devlib.devenvModules.shell
              ];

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
                pkgs.skaffold
                pkgs.ssh-to-age
                pkgs.victorialogs
                inputs.wharf.packages.${pkgs.system}.default
              ];

              tasks = {
                "manifests:kubeconform" = {
                  before = [ "devenv:enterTest" ];
                  exec = ''
                    for file in "$@"; do
                      ${pkgs.kustomize}/bin/kustomize build "$(dirname "$file")" | \
                        ${pkgs.kubeconform}/bin/kubeconform \
                          -exit-on-error \
                          -strict
                    done
                  '';
                };
              };

              treefmt.config.settings.global.excludes = [
                "*.excalidraw"
                "*.enc.xml"
              ];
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
