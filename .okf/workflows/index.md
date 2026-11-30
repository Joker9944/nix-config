# Workflows

Playbooks for the concrete tasks that come up when working in this repo.

# Playbooks

* [rebuild](rebuild.md) — Rebuild the NixOS system or home-manager environment.
* [install-nixos](install-nixos.md) — Declare a new host and install it once, harvesting hardware facts from the live installer.
* [nyx-bootstrap](nyx-bootstrap.md) — *(deprecated — rollout complete)* Order and per-host facts for how the four cluster machines were brought up.
* [renumber-nodes](renumber-nodes.md) — move cluster nodes to new LAN addresses without partitioning the cluster or breaking etcd.
* [add-mixin](add-mixin.md) — Add a new home-manager or NixOS mixin the correct way.
* [develop-yas](develop-yas.md) — the edit-run-check loop for the [yas](/apps/yas.md) shell in `apps/yas`.
* [secrets](secrets.md) — sops-nix layout, age keys, and how to add a new secret.
* [release-upgrade](release-upgrade.md) — track deferred "do at next release" changes via `UPGRADE(<release>)` markers; the release-bump steps.
* [track-upstream-blockers](track-upstream-blockers.md) — issue links as the marker for workarounds waiting on an upstream bug; no scanner is wired up.
* [diagnose-disk-faults](diagnose-disk-faults.md) — Tell a dying drive from a bad cable when ZFS faults a pool member.
* [formatting-and-cspell](formatting-and-cspell.md) — What the pre-commit hooks enforce and how to whitelist technical words in the project dictionary.
* [dependency-updates](dependency-updates.md) — Which driver keeps each class of dependency current, and on what cadence.
