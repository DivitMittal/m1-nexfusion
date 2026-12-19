{
  inputs,
  lib,
  ...
}: let
  customLib = import (inputs.infra-nixCfg + "/lib/custom.nix") {inherit (inputs.nixpkgs) lib;};
in {
  imports = [inputs.devshell.flakeModule];

  perSystem = {
    pkgs,
    config,
    ...
  }: let
    apm = customLib.mkApmBin pkgs;
    # convert.yml builds with Temurin 21; the converter itself targets JVM 17.
    jdk = pkgs.jdk21;
  in {
    devshells.default = {
      devshell = rec {
        name = "morphe-nexfusion";
        motd = "{202}Welcome to {91}${name} {202}devshell!{reset} \n $(menu)";
        startup = {
          git-hooks.text = ''
            ${config.pre-commit.installationScript}
          '';
          apm-init.text = customLib.mkApmInit pkgs apm;
        };
        packages = lib.attrsets.attrValues {
          inherit
            (pkgs)
            ### LSPs & Formatters
            ## Nix
            nixd
            alejandra
            ## Kotlin
            kotlin-language-server
            ;
          ## JVM (Gradle comes from ./gradlew)
          inherit jdk;
          ## AI context
          inherit apm;
        };
      };
      env = [
        {
          name = "JAVA_HOME";
          value = jdk.home;
        }
      ];
    };
  };
}
