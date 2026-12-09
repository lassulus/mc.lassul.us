# The pack's overrides (config/, resourcepacks/, ...) plus the locked files for
# one side: everything for "client", everything not client-only for "server".
{
  lib,
  fetchurl,
  runCommand,
  unzip,
  lock,
  side,
}:
let
  dirs = {
    mod = "mods";
    datapack = "datapacks";
    resourcepack = "resourcepacks";
  };
  files = builtins.filter (m: side == "client" || m.side != "client") lock.mods;
in
runCommand "airships-and-axploration-${side}-${lock.version}" { nativeBuildInputs = [ unzip ]; } ''
  unzip -q ${fetchurl lock.pack} 'overrides/*'
  chmod -R u=rwX,go=rX overrides
  mv overrides $out
  mkdir -p $out/mods $out/datapacks $out/resourcepacks
  ${lib.concatMapStrings (m: ''
    ln -s ${
      fetchurl {
        name = lib.strings.sanitizeDerivationName m.file;
        inherit (m) url hash;
      }
    } $out/${dirs.${m.type}}/${lib.escapeShellArg m.file}
  '') files}
''
