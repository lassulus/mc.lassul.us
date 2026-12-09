{
  description = "Airships and Axploration (Minecraft modpack) server and client for mc.lassul.us";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nix-minecraft.url = "github:Infinidoge/nix-minecraft";
    nix-minecraft.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    {
      self,
      nixpkgs,
      nix-minecraft,
    }:
    let
      inherit (nixpkgs) lib;
      lock = lib.importJSON ./pack.lock.json;
      linux = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      all = linux ++ [ "aarch64-darwin" ];
      forSystems = systems: f: lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
      v = lib.replaceStrings [ "." ] [ "_" ];
    in
    {
      packages =
        lib.recursiveUpdate
          (forSystems all (pkgs: {
            client = pkgs.callPackage ./client.nix {
              inherit lock;
              pack = pkgs.callPackage ./pack.nix {
                inherit lock;
                side = "client";
              };
            };
          }))
          (
            forSystems linux (pkgs: {
              server = pkgs.callPackage ./server.nix {
                neoforge =
                  nix-minecraft.legacyPackages.${pkgs.stdenv.hostPlatform.system}.neoforgeServers."neoforge-${v lock.minecraft}-${v lock.neoforge}";
                pack = pkgs.callPackage ./pack.nix {
                  inherit lock;
                  side = "server";
                };
              };
            })
          );

      nixosModules.default = import ./module.nix self;

      checks = forSystems linux (pkgs: {
        server = pkgs.testers.runNixOSTest (import ./test.nix self);
      });

      formatter = forSystems all (pkgs: pkgs.nixfmt-tree);
    };
}
