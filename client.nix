# Writes a PrismLauncher instance for the pack into Prism's normal data
# directory (so the Microsoft login is shared with a regular Prism install)
# and launches it, joining mc.lassul.us.
{
  lib,
  stdenv,
  writeShellApplication,
  writeText,
  runCommand,
  coreutils,
  prismlauncher,
  jdk21,
  lock,
  pack,
}:
let
  instance = "airships-and-axploration";
  instanceCfg = writeText "instance.cfg" ''
    InstanceType=OneSix
    name=${lock.name}
    OverrideJavaLocation=true
    JavaPath=${lib.getExe' jdk21 "java"}
    OverrideMemory=true
    MinMemAlloc=2048
    MaxMemAlloc=8192
  '';
  mmcPack = writeText "mmc-pack.json" (
    builtins.toJSON {
      formatVersion = 1;
      components = [
        {
          uid = "net.minecraft";
          version = lock.minecraft;
          important = true;
        }
        {
          uid = "net.neoforged";
          version = lock.neoforge;
        }
      ];
    }
  );
  # Uncompressed NBT: {servers: [{name: "mc.lassul.us", ip: "mc.lassul.us"}]}
  serversDat = runCommand "servers.dat" { } ''
    printf '\x0a\x00\x00\x09\x00\x07servers\x0a\x00\x00\x00\x01\x08\x00\x04name\x00\x0cmc.lassul.us\x08\x00\x02ip\x00\x0cmc.lassul.us\x00\x00' > $out
  '';
in
writeShellApplication {
  name = "airships-client";
  runtimeInputs = [ coreutils ];
  text = ''
    data=${
      if stdenv.hostPlatform.isDarwin then
        ''"$HOME/Library/Application Support/PrismLauncher"''
      else
        ''"''${XDG_DATA_HOME:-$HOME/.local/share}/PrismLauncher"''
    }
    inst="$data/instances/${instance}"
    mkdir -p "$inst/minecraft"
    cp --no-preserve=mode ${instanceCfg} "$inst/instance.cfg"
    cp --no-preserve=mode ${mmcPack} "$inst/mmc-pack.json"
    cd "$inst/minecraft"
    # A real directory: FML only finds service mods (Sinytra Connector, Sodium)
    # in mods/ when mods/ itself is not a symlink.
    rm -rf mods
    mkdir mods
    ln -s ${pack}/mods/* mods/
    ln -sfnT ${pack}/datapacks datapacks
    cp -rT --no-preserve=mode ${pack}/config config
    cp -rT --no-preserve=mode ${pack}/configureddefaults configureddefaults
    cp -rLT --no-preserve=mode ${pack}/resourcepacks resourcepacks
    [ -e servers.dat ] || cp --no-preserve=mode ${serversDat} servers.dat
    exec ${
      if stdenv.hostPlatform.isDarwin then
        "${prismlauncher}/Applications/PrismLauncher.app/Contents/MacOS/prismlauncher"
      else
        lib.getExe prismlauncher
    } --dir "$data" --launch ${instance} --server mc.lassul.us "$@"
  '';
}
