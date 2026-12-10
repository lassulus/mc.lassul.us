# Boots the full server pack and waits until it answers a status ping.
self:
{ pkgs, ... }:
{
  name = "airships-and-axploration";
  nodes.machine = {
    imports = [ self.nixosModules.default ];
    services.airships-and-axploration = {
      enable = true;
      eula = true;
      openFirewall = true;
      jvmOpts = [ "-Xmx4G" ];
    };
    virtualisation.memorySize = 6144;
    virtualisation.cores = 4;
    virtualisation.diskSize = 4096;
    environment.systemPackages = [ pkgs.python3Packages.mcstatus ];
  };
  testScript = ''
    machine.wait_for_unit("airships-and-axploration.service")
    machine.wait_until_succeeds("grep -q 'Done (' /var/lib/airships-and-axploration/logs/latest.log", timeout=1200)
    # FML skips jars it cannot load with only a warning; every pack jar must load.
    machine.fail("grep 'is not a valid mod file' /var/lib/airships-and-axploration/logs/latest.log")
    machine.wait_for_open_port(25565)
    # Mods still run startup tasks right after "Done" and may drop the first connection.
    print(machine.wait_until_succeeds("mcstatus localhost:25565 status", timeout=60))
    machine.succeed("systemctl stop airships-and-axploration.service")
    machine.succeed("test -f /var/lib/airships-and-axploration/world/level.dat")
  '';
}
