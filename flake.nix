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
      perSystem = { lib, pkgs, ... }: with lib;
        {
          devenv = {
            modules = [
              {
                sops = {
                  enable = true;
                  settings =
                    let
                      # Workstations (Included in all environments)
                      telsha = "age17q5ljstyzkvqtejwfnyf5jvqduars2yauw7vtgu5fcf54tm2jf0sspvt3c";
                      nixtar = "age1x9v4ps90txy9mk4392uya93tyzx40te4dvns4chg5s6q8mfy03ns74jpay";
                      workstations = [
                        telsha
                        nixtar
                      ];

                      # Overlays mapping definition
                      overlays = [
                        {
                          name = "telsha";
                          keys = [ "age1eak84xcr44yfqsg843rfu2xajxsyvjwh67a630htpnd0scy7yu5szjfh8d" ];
                        }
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
                            encrypted_regex = "^(key|secret|password|encryption_key|jwt_secret|hmac_secret)$";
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
                            encrypted_regex = "^(registration_shared_secret|form_secret|macaroon_secret_key)$";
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
                devlib.devenvModules.shell
                devlib.devenvModules.shikanime
              ];

              github.workflows.skaffold.enable = true;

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

              tasks = {
                "manifests:bootstrap:telsha".exec = ''
                  ${getExe pkgs.kubectl} apply -k $DEVENV_ROOT/bootstraps/telsha

                  if ! ${getExe pkgs.kubectl} -n flux-system get secret sops-age >/dev/null 2>&1; then
                    ssh_key_file="/etc/ssh/ssh_host_ed25519_key"

                    sudo ${getExe pkgs.ssh-to-age} -private-key -i "$ssh_key_file" | \
                      ${getExe pkgs.kubectl} \
                        -n flux-system \
                        create secret generic sops-age \
                        --from-file=age.agekey=/dev/stdin
                  fi
                '';
              };

              treefmt.config.settings.global.excludes = [
                "*.excalidraw"
                "*.enc.xml"
              ];
            };
          };
          checks =
            let
              openapi2jsonschema =
                pkgs.runCommand "openapi2jsonschema"
                  {
                    env = {
                      python = pkgs.python3.withPackages (ps: [
                        ps.pyyaml
                        ps.click
                        ps.jsonref
                        ps.colorama
                      ]);
                    };
                    src = pkgs.fetchzip {
                      url = "https://github.com/instrumenta/openapi2jsonschema/archive/d697cbff8a25f520e125e3a5f79cb4e9b972e8ce.tar.gz";
                      hash = "sha256-2+mOLPamlmMu8u4e85Kddz2hoFR71eFscRpjAYquRiI=";
                    };
                  }
                  ''
                                    mkdir -p $out/lib $out/bin
                                    cp -r "$src/openapi2jsonschema" $out/lib/openapi2jsonschema
                                    cat > $out/bin/openapi2jsonschema <<EOF
                    #!$python/bin/python3
                    import sys

                    sys.path.insert(0, "$out/lib")
                    from openapi2jsonschema.command import default

                    default()
                    EOF
                                    chmod +x $out/bin/openapi2jsonschema
                  '';

              kubeconformSchemas =
                pkgs.runCommand "kubeconform-schemas"
                  {
                    nativeBuildInputs = [ openapi2jsonschema ];
                    swagger = pkgs.fetchurl {
                      url = "https://raw.githubusercontent.com/kubernetes/kubernetes/v1.35.8/api/openapi-spec/swagger.json";
                      hash = "sha256-SDUAFJ7lLOV1PXX1Y5EB2YW7T16QLMBbG6didGXWJEY=";
                    };
                  }
                  ''
                    mkdir -p $out
                    openapi2jsonschema --kubernetes --strict --stand-alone --output $out "$swagger"
                    for f in $out/*.json; do
                      mv "$f" "''${f%.json}-strict.json"
                    done
                  '';

              crdCatalog = pkgs.fetchzip {
                url = "https://github.com/datreeio/CRDs-catalog/archive/a156431e79b70bc42c4a280a90abc1d5f1045e69.tar.gz";
                hash = "sha256-dHjPZ/8T980e2NExeoDMH6+dAY2lpsS5jx182Wm8uf0=";
              };
            in
            {
              kubeconform =
                pkgs.runCommand "kubeconform"
                  {
                    nativeBuildInputs = [
                      pkgs.kustomize
                      pkgs.kubeconform
                    ];
                    manifests = ./.;
                    inherit kubeconformSchemas crdCatalog;
                  }
                  ''
                    set -o pipefail

                    validate() {
                      kustomize build "$1" |
                        kubeconform \
                          -exit-on-error \
                          -strict \
                          -ignore-missing-schemas \
                          -schema-location "$kubeconformSchemas/{{ .ResourceKind }}{{ .StrictSuffix }}.json" \
                          -schema-location "$crdCatalog/{{ .Group }}/{{ .ResourceKind }}_{{ .ResourceAPIVersion }}.json" \
                          > /dev/null
                    }

                    while IFS= read -r -d ''' kustomization; do
                      directory=$(dirname "$kustomization")
                      case "$directory" in
                        */components/*) continue ;;
                      esac
                      validate "$directory"
                    done < <(find "$manifests" -name kustomization.yaml -print0)

                    touch $out
                  '';
            };
        };
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
    };
}
