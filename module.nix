self:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.airships-and-axploration;
in
{
  options.services.airships-and-axploration = {
    enable = lib.mkEnableOption "the Airships and Axploration Minecraft server";
    eula = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether you agree to the Minecraft EULA (https://aka.ms/MinecraftEULA).";
    };
    openFirewall = lib.mkEnableOption "TCP port 25565 in the firewall";
    jvmOpts = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "-Xmx6G" ];
      description = "Java options for the server.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.eula;
        message = "services.airships-and-axploration.eula must be true to run the Minecraft server.";
      }
    ];

    networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [ 25565 ];

    # Not DynamicUser: systemd mounts its state directories noexec, and Sable,
    # JNA, ... load native libraries they unpack into the working directory.
    users.users.airships-and-axploration = {
      isSystemUser = true;
      group = "airships-and-axploration";
      home = "/var/lib/airships-and-axploration";
    };
    users.groups.airships-and-axploration = { };

    # World, server.properties, ops.json, ... live in /var/lib/airships-and-axploration.
    systemd.services.airships-and-axploration = {
      description = "Airships and Axploration Minecraft server";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];
      preStart = "echo eula=true > eula.txt";
      serviceConfig = {
        ExecStart = "${
          lib.getExe self.packages.${pkgs.stdenv.hostPlatform.system}.server
        } ${lib.escapeShellArgs cfg.jvmOpts}";
        User = "airships-and-axploration";
        Group = "airships-and-axploration";
        StateDirectory = "airships-and-axploration";
        WorkingDirectory = "/var/lib/airships-and-axploration";
        Restart = "on-failure";
        # Give the server time to save the world on stop.
        TimeoutStopSec = 120;
        ProtectHome = true;
        PrivateTmp = true;
        NoNewPrivileges = true;
      };
    };
  };
}
