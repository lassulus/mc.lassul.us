# Runs the server in the current directory. Arguments are passed to java.
# mods/ and datapacks/ are links into the store; files the pack ships in
# config/ are overwritten on every start, everything else is left alone.
{
  lib,
  writeShellApplication,
  coreutils,
  neoforge,
  pack,
}:
writeShellApplication {
  name = "airships-server";
  runtimeInputs = [ coreutils ];
  text = ''
    ln -sfnT ${pack}/mods mods
    ln -sfnT ${pack}/datapacks datapacks
    mkdir -p config
    cp -rT --no-preserve=mode ${pack}/config config
    exec ${lib.getExe neoforge} "$@"
  '';
}
