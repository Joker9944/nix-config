---
type: Host
title: nyx cluster
description: Four headless x86_64-linux machines running k3s — tars/case/kipp as servers, mother as a NAS agent — migrated off Talos + TrueNAS.
tags: [host, server, k3s, zfs, longhorn]
generated:
  by: claude-code/claude-opus-5
  at: 2026-12-02T00:00:00Z
sources:
  - id: longhorn-2166
    resource: https://github.com/longhorn/longhorn/issues/2166
    title: "longhorn#2166 — NixOS support: nsenter cannot find host binaries"
---

# Machines

| Host | Address | k3s role | Deltas |
|---|---|---|---|
| tars | 192.168.1.21/23 | server, `clusterInit` | deploys the kube-vip manifest |
| case | 192.168.1.22/23 | server | — |
| kipp | 192.168.1.23/23 | server | — |
| mother | 192.168.1.24/23 | agent | `zfs` + `nfs` + `smartd` + `scrutiny` mixins, `hostId`, `chronos` pool |

All four select `profile = "server"` (see [profiles](/architecture/profiles.md)); their `mixins.nix` files hold only the role deltas and a CPU-vendor capability — `intelCpu` on tars/kipp/mother, `amdCpu` on case, each carrying that vendor's microcode and kvm module. The router serves 192.168.0.0/23 with its gateway and resolver at 192.168.0.254; the cluster sits in the upper half, out of the 192.168.0.0/24 range the rest of the LAN uses. Static addressing is per host under `systemd.network.networks."10-lan"`, since the profile only turns systemd-networkd on; moving any of it afterwards is [renumber-nodes](/workflows/renumber-nodes.md), not a rebuild. `tars` and `mother` name their exact interface rather than globbing `en*`: the glob also matches the unpopulated second onboard NIC each has, which then inherits `RequiredForOnline` and hangs `systemd-networkd-wait-online` for its full timeout before failing — and would take a duplicate copy of the static address the day anyone cables it. `case` and `kipp` have one NIC and keep the glob.

# The kube-vip endpoint

`tars` bootstraps the cluster and deploys kube-vip as an auto-deploy manifest (`services.k3s.manifests.kube-vip.content`, a list of Kubernetes objects). It claims **192.168.1.20** in ARP mode, so `case`/`kipp`/`mother` register against a `serverAddr` that survives losing `tars`.

The kube-vip image tag is a literal at the top of `modules/nixos/hosts/tars/default.nix`. `vip_interface` is deliberately left unset: the DaemonSet is one object scheduled onto every control-plane node, and the wired interface is not named the same on each (`enp2s0` on tars, an `en*` glob on case and kipp), so no single literal is correct. kube-vip then binds the default-route interface, which on each node is the one holding the VIP's own subnet.

Each server also passes `--tls-san=<vip>` through `services.k3s.extraFlags`. This is a guard, not the join mechanism: dynamiclistener already learns SANs from incoming requests, so a cert reissued while joiners are connecting picks the VIP up on its own. The flag is what makes it declarative — a cert regenerated before anything asks for the VIP (a cold bootstrap where the first server comes up alone) would otherwise omit it and lock the joiners out. The flag is per host, not in the k3s mixin — it is environment-specific, and `k3s agent` does not define it, so `mother` must not receive it.

`services.k3s.disable` is server-only for the same reason — `k3s agent` rejects `--disable` outright — but its value is identical on every server, so the mixin keeps it and gates it on `role == "server"` instead of repeating the list in three hosts. Server-only k3s settings belong in the mixin behind that gate when they are uniform, and on the host when the value varies.

# GPU on mother

A GTX 1660 SUPER, the only GPU in the cluster. `mother` takes the `nvidia` mixin without `nvidiaCuda`: Jellyfin wants NVENC/NVDEC, which the driver provides, and nothing here runs CUDA compute — see [decisions/cuda-opt-in](/decisions/cuda-opt-in.md).

`hardware.nvidia-container-toolkit.enable` runs a boot oneshot writing a CDI spec to `/run/cdi/nvidia-container-toolkit.json`, declaring `nvidia.com/gpu=0` and `=all`. containerd 2.2, which k3s 1.35 bundles, enables CDI by default over `/var/run/cdi`, so a `cdi.k8s.io/<key>: nvidia.com/gpu=0` pod annotation claims the device with nothing else in place.

For a runtime handler instead: k3s locates runtimes with `exec.LookPath`, so the `k3s` mixin puts `pkgs.nvidia-container-toolkit.tools` on the unit's `PATH` wherever the toolkit is enabled, and k3s emits `nvidia` and `nvidia-cdi` handlers into its generated containerd config. Use `nvidia-cdi` — plain `nvidia` runs in auto mode and falls back to legacy libnvidia-container, which has no FHS driver tree here. k3s creates no `RuntimeClass` object, so that resource is still yours to apply. Do not reach for `services.k3s.containerdConfigTemplate`: nixpkgs writes it to `config.toml.tmpl`, which k3s reads as the v2 generation and downgrades the whole containerd config off v3. The v3 drop-in dir is `/var/lib/rancher/k3s/agent/etc/containerd/config-v3.toml.d/`.

# Remote access

All three servers advertise `192.168.1.20/32` into the tailnet — `services.tailscale.useRoutingFeatures = "server"` for the forwarding sysctl, `extraSetFlags = [ "--advertise-routes=…" ]` for the `tailscaled-set.service` oneshot. Advertising from every server rather than one lets Tailscale's primary-router election fail the tailnet route over the same way kube-vip fails the VIP over at L2.

Two halves are outside nix. The route must be **approved** before any client sees it — the tailnet policy's `autoApprovers` does that for `tag:nyx`; and `tailscale set` writes persistent prefs, so deleting the nix lines only removes the unit — unadvertising needs an explicit `tailscale set --advertise-routes=` on the node.

Linux clients ignore subnet routes unless told otherwise, so [wintermute](wintermute.md) carries the matching `useRoutingFeatures = "client"` + `--accept-routes`. Phones and macOS accept by default.

The **tailnet policy** lives in the admin console, not in this repo, and is default-deny. Untagged devices are clients: SSH to everything, `6443` on the VIP route, `443` on every service. Servers (`tag:nyx`), the edge (`tag:edge`) and the ephemeral CI runners (`tag:ci`) reach `svc:attic` and nothing else. Clients are granted services through `tag:nyx-internal`, which the operator puts on every service, so a new Ingress needs no policy change — `svc:*` is not valid syntax. The console's policy tests cannot see a tag grant to a service: an `accept` test on `svc:<name>` fails while traffic passes, so only the deny side is tested. A node denied a service cannot resolve its name either.

`192.168.1.20/32` is the **only** advertised route, and it exists for `kubectl` alone. There is no load-balancer pool, so nothing else needs reaching off-LAN and `mother` advertises no route. Public ingress does not use the tailnet either: [wopr](wopr.md) reaches Traefik over its own WireGuard tunnel.

Internal services are **tailnet services provisioned by the Tailscale operator** — `longhorn.<tailnet>.ts.net` and friends, each a MagicDNS name with a Tailscale-managed certificate. That is why no `hosts` mixin pins subdomains to a cluster address any more: MagicDNS resolves them, so a client without Tailscale up simply cannot name them. The operator's L7 path was rejected for *public* ingress because it serves no custom domain ([edge-not-a-cluster-node](/decisions/edge-not-a-cluster-node.md)); for internal services a `*.ts.net` name is exactly what is wanted.

The one host-published service is `svc:mother-scrutiny`: the `scrutiny` mixin binds the UI to loopback and publishes it through `services.tailscale.serve`, with mother approved as its host by a tag in the console. The operator's tag is not on it, so clients need their own grant. In the serve config a target's scheme sets both the served protocol and the one spoken to the backend, and only a unix-socket target escapes that — so HTTPS in front of scrutiny's plain-HTTP port goes through a `systemd-socket-proxyd` socket. Serve state persists in tailscaled — removing the nix lines leaves a service advertised until the unit's next `set-config --all`, and the daemon refuses to change a port's serve type (`http` → `https`) in place, so that change needs `tailscale serve clear svc:<name>` first.

Each server is also a **spoke** of that tunnel. The `k3s` mixin gates it on `isServer`, since the config is uniform and only differs by the host's own entry in `flake.lib.network.wgEdge`; `mother` is an agent, runs no Traefik pod and is not a spoke. The servers dial out because wopr holds the only public address, and `persistentKeepalive` is what holds the conntrack entry on the CGNAT'd uplink open so the hub can reach back in. Private keys live in the mixin's `secrets/wireguard.yaml`, keyed to the three servers only — wopr's key is in its own file so neither side can decrypt the other's.

Each spoke also carries the node label `vonarx.online/ingress-spoke=true`, which is what the Traefik DaemonSet selects on: the edge's NodePort is `externalTrafficPolicy: Local`, so a node without a local Traefik pod cannot serve and the label has to track the tunnel exactly. It is gated on `isServer` because the mixin's `wgSpoke` assertion already makes server and spoke equivalent. Like every label here it applies at registration only — see [nyx-bootstrap](/workflows/nyx-bootstrap.md).

The tailnet is also the *only* way in to `6443`: the firewall scopes the API server to the node addresses plus the tailnet CGNAT range, so `kubectl` from a desktop on the cluster LAN is refused. [HAL9000](HAL9000.md) is on a different subnet entirely and only ever reached the cluster this way.

# API authentication

kube-apiserver trusts Kanidm through a structured `AuthenticationConfiguration` that the `k3s` mixin writes to `/etc/rancher/k3s/authentication-config.yaml` on servers, with users and groups both carrying the `oidc:` prefix. Kanidm gives each OAuth2 client its own issuer URL, so every client that talks to the API server (currently `headlamp`) is its own `jwt` entry. That is why this uses the structured file rather than `--oidc-*` flags, which allow only one issuer and cannot be combined with the file.

# Storage

Disks come from the `custom.disko.layout.server` [layout module](/architecture/mixin-pattern.md#mutually-exclusive-categories): no LUKS, an ESP, an **optional** dedicated plain-xfs `/var/lib/longhorn`, then btrfs `root`/`home`/`nix`. It is `size`-based rather than `end`-based like the desktop templates, and the 100 % btrfs partition auto-sorts last under disko's priority 9001. `size.longhorn` defaults to `null`, so the partition disappears once a dedicated Longhorn disc lands and the mount moves to a sibling disk block.

`mother` additionally imports the pre-existing `chronos` pool through `boot.zfs.extraPools`: raidz2 over 8×SATA HDD plus a log vdev on an Intel Optane (`nvme1n1`). That pool is **never** disko-managed, and because the machine has two NVMe devices its `disks.nix` addresses the OS SSD by-id so a wipe cannot reach the Optane. [workflows/diagnose-disk-faults](/workflows/diagnose-disk-faults.md) covers what to do when a member faults.

The `zfs` mixin alerts on that pool through ZED's own Gotify backend — no mail bridge — with `ZED_NOTIFY_VERBOSE` on, since a clean scrub is otherwise silent and silence cannot be told apart from a dead zed. The app token is a `$(cat …)` command substitution over a sops secret rather than a plain `zed.settings` value: zed.rc is sourced by each zedlet, so the substitution runs there, while the value itself would land in the world-readable `/etc/zfs/zed.d/zed.rc`. `EnvironmentFile` on `zfs-zed.service` is not an alternative — zed builds its children's environment from scratch and preserves only `TZ`.

Longhorn's node prerequisites sit in the `k3s` mixin so every node gets them: `services.openiscsi`, `boot.supportedFilesystems.nfs` for the `mount.nfs` that RWX volumes and pod-level NFS shares need, and `dm_crypt` in `boot.kernelModules` — the node check reports it missing on a cluster with no encrypted volume, and nothing here autoloads it.

Installing them is not enough. longhorn-manager reaches host tools with `nsenter <host ns> <tool>`, which keeps the *container's* PATH — and no directory on that PATH exists here — while its RWX path hardcodes `/usr/bin` outright[^longhorn-2166]. The mixin therefore symlinks `iscsiadm`, `mount`, `umount` and the NFS mount helpers into `/usr/bin`, the one FHS directory NixOS already populates (`env`), which satisfies both. Without them the manager crashloops on `exit status 127` naming a tool that is in fact installed — and a PATH-only workaround, such as giving `iscsid` a private mount namespace with `BindPaths`, clears that crash while leaving RWX broken.

`mother` exports `/chronos/media-data` over **NFSv4 only** — the `nfs` mixin opens 2049 and nothing else, so rpcbind's 111 is closed and `showmount` reports nothing on a server that is working fine. Clients must not fall back to v3. Export ACL and firewall are both generated from the node list, so only the four nodes can mount it and neither list can drift from the other.

Ownership on that dataset predates the machine, as numeric uids plus gid 6000. `users.nix` names them — group `media`, and an `isSystemUser` per uid — which grants nothing, since NFSv4 `sec=sys` maps by number; it keeps `ls -l` readable and keeps NixOS from handing one of those uids to an unrelated service. The uids belong to the cluster's media apps and are owned by [k8s-config](https://github.com/Joker9944/k8s-config), so a uid here can outlive the app that made it. The dataset roots are `root:media` mode 2775: setgid holds new files in the group, group-write is what the apps and `joker9944` use, and `root` is the one owner no app can be assigned.

# Firewall exposure

Nothing the cluster needs goes in `allowedTCPPorts` — that opens a port to every source on every interface, and each of these has a known set of peers. The `k3s` mixin builds `networking.firewall.extraCommands` from `flake.lib.network.mkAllowFrom` instead, one `-m multiport` rule per source and protocol. `cni0` and `flannel.1` stay trusted interfaces, so pod-local traffic short-circuits ahead of all of it.

| Ports | Sources |
|---|---|
| udp 8472 | nodes — flannel VXLAN |
| tcp 10250, 9100, 10249 | nodes + `10.42.0.0/16` — kubelet API, node-exporter, kube-proxy |
| tcp 6443, servers only | nodes + `100.64.0.0/10` |
| tcp 2379 + 2380, servers only | nodes |
| tcp 30443, servers only | the tunnel hub only — traefik `websecure-proxied` |
| udp `wgEdge.udpForwards` NodePorts, servers only | the tunnel hub only — the edge's UDP forwards |

The table governs the **LAN path only**. Nothing arriving on `tailscale0` is filtered by `networking.firewall` at all, so a wildcard-bound port answers any tailnet peer whatever the rules say — see [decisions/firewall-source-scoping](/decisions/firewall-source-scoping.md). `wg0` is **not** in `trustedInterfaces`, so host-bound ports *are* governed on the tunnel — that is what drops `6443`/`10250`/`9100` for the edge. The two hub rows are the exception and are belt-and-braces only: a DNATed NodePort traverses `FORWARD`, and `nixos-fw` is jumped from `INPUT` alone. Verified both ways — reaching a node's `30443` from another node's LAN address, which the rule does not admit, and the ruleset having no `FORWARD` jump to `nixos-fw`.

The node addresses are `flake.lib.network.nyxNodes`, not a mixin option: every node needs the whole set rather than its own entry, and a host that enables the mixin without an entry there fails at eval. `mother` reads the same list for its NFS rule and export ACL. The `nfs` mixin itself opens nothing — who may reach 2049 is the same decision as who appears in the export ACL, and exports are a host delta.

Prometheus runs in-cluster and scrapes all four nodes, so any *host* port it reads crosses the LAN and lands on an interface outside `trustedInterfaces` — only the scrape of the node Prometheus itself sits on arrives via `cni0`. Flannel's `ipMasq` SNATs those packets to the sending node's address, so the node set alone carries the scrapes; the pod CIDR entry is redundant insurance rather than load-bearing. `10250` is reachable for the kubelet API anyway, which makes the symptom misleading — cross-node kubelet targets stay up while node-exporter is never once scrapeable, so "kubelet works, therefore the firewall is fine" is the wrong inference.

kube-proxy binds its metrics to `127.0.0.1` by default, hence `--kube-proxy-arg=metrics-bind-address=<node address>` in the mixin — the node address rather than `0.0.0.0` keeps the listener off `tailscale0` and every other interface. That flag is ungated, unlike `--disable`: k3s tags it `(agent/flags)` and both subcommands accept it, and `extraFlags` lists from the mixin and from a host concatenate, so it coexists with the per-host `--tls-san`. kube-controller-manager (`10257`), kube-scheduler (`10259`) and etcd (`2381`) stay loopback-only; reaching those needs their own bind-address flags and `--etcd-expose-metrics`, not firewall changes.

Why `extraCommands` on the iptables backend rather than nftables' `extraInputRules` is in [decisions/firewall-source-scoping](/decisions/firewall-source-scoping.md).

# Rollout state

All four are installed and running k3s; TrueNAS is gone. [workflows/nyx-bootstrap](/workflows/nyx-bootstrap.md) keeps the order and per-host facts for a rebuild from scratch.

# Related

* [architecture/profiles](/architecture/profiles.md) — why these are one profile plus mixins rather than four roles.
* [decisions/host-profiles](/decisions/host-profiles.md) — the multi-role case that keeps `k3s`/`zfs`/`nfs` as mixins.
* [architecture/entry-points](/architecture/entry-points.md) — how the `flake.nix` records become `nixosConfigurations`. These are headless, so they have no `homeConfigurations`.
