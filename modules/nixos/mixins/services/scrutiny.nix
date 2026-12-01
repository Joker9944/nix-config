{ mkMixinModule, ... }:
{ config, ... }:
let
  port = 18742;
  socket = "/run/scrutiny-web.sock";
in
mkMixinModule "scrutiny" {
  services = {
    scrutiny = {
      enable = true;
      # tailscale0 bypasses nixos-fw, so the bind is what keeps the UI off the
      # tailnet except through the service below.
      settings.web.listen = {
        host = "127.0.0.1";
        inherit port;
      };
    };

    tailscale.serve = {
      enable = true;
      # A target's scheme sets both the served protocol and the backend's, and
      # only a unix target escapes that. Scrutiny listens on host:port alone,
      # hence the socket proxy below.
      services.mother-scrutiny.endpoints."tcp:443" = "https://unix:${socket}";
    };
  };

  systemd = {
    sockets.scrutiny-web-proxy = {
      wantedBy = [ "sockets.target" ];
      listenStreams = [ socket ];
      socketConfig.SocketMode = "0600";
    };

    services.scrutiny-web-proxy = {
      requires = [ "scrutiny.service" ];
      after = [ "scrutiny.service" ];
      serviceConfig = {
        ExecStart = "${config.systemd.package}/lib/systemd/systemd-socket-proxyd 127.0.0.1:${toString port}";
        DynamicUser = true;
      };
    };
  };
}
