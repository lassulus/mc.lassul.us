# mc.lassul.us

The CurseForge modpack
[Airships and Axploration](https://www.curseforge.com/minecraft/modpacks/airships-and-axploration)
(Minecraft 1.21.1, NeoForge) as a Nix flake: a dedicated server, a NixOS module
for it and a client that joins `mc.lassul.us`.

`pack.lock.json` pins the pack version, NeoForge version and every mod, data
pack and resource pack (URL, SRI hash, side). Server and client are built from
it; client-only mods are left out of the server.

## Client

```sh
nix run github:lassulus/mc.lassul.us#client
```

Linux (x86_64, aarch64) and macOS (aarch64). This writes a
[Prism Launcher](https://prismlauncher.org) instance "Airships and Axploration"
into Prism's normal data directory and starts it, joining `mc.lassul.us`. On the
first start Prism asks you to add your Microsoft account. Minecraft and NeoForge
themselves are downloaded by Prism; the mods come from the Nix store. Files the
pack ships in `config/` are reset on every start.

## Server

```nix
# flake.nix: inputs.mc-lassul-us.url = "github:lassulus/mc.lassul.us";
{
  imports = [ inputs.mc-lassul-us.nixosModules.default ];
  services.airships-and-axploration = {
    enable = true;
    eula = true; # https://aka.ms/MinecraftEULA
    openFirewall = true;
    # jvmOpts = [ "-Xmx8G" ]; # default -Xmx6G
  };
}
```

Port 25565, online mode, no whitelist. The world, `server.properties`,
`ops.json` etc. live in `/var/lib/airships-and-axploration`; files the pack
ships in `config/` are reset on every start. The server has no console; to make
someone operator, set `enable-rcon=true` and `rcon.password` in
`server.properties`, restart, and run `op <name>` with an RCON client
(e.g. `nix run nixpkgs#mcrcon -- -p <password> "op <name>"`).

Without NixOS, run it in an empty directory (Java options are passed through):

```sh
echo eula=true > eula.txt
nix run github:lassulus/mc.lassul.us#server -- -Xmx6G
```

## Updating the pack

```sh
nix shell nixpkgs#python3 -c ./update.py            # latest pack release
nix shell nixpkgs#python3 -c ./update.py 8843086    # a specific CurseForge file id
nix flake check
```

`update.py` reads the pack's `manifest.json` and downloads every file once to
hash it. Files that are byte-identical on Modrinth are fetched from the
Modrinth CDN and take their client/server side from Modrinth, the rest come
from the CurseForge CDN and use CurseForge's Client/Server tags. Wrong side
metadata is corrected in `SIDE_OVERRIDES`. If NeoForge changes, the new version
must exist in [nix-minecraft](https://github.com/Infinidoge/nix-minecraft)
(`nix flake update nix-minecraft`).
