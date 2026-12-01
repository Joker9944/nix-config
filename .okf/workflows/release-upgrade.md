---
type: Playbook
title: Release upgrade — deferred changes
description: How deferred "do this at the next nixpkgs/home-manager release" changes are tracked via UPGRADE(<release>) code markers, and the steps to run at a release bump.
tags: [workflow, upgrade, nixpkgs, home-manager]
generated:
  by: claude-code/claude-opus-5
  at: 2026-12-01T00:00:00Z
---

# Trigger

A flake bump to a new nixpkgs / home-manager release (see
[decisions/release-policy](/decisions/release-policy.md)), or a workaround being added that can be
dropped or simplified once a newer release lands.

# The convention

Some code exists only because an upstream feature isn't in the *current* pinned release yet. Rather
than carry that knowledge in your head, mark the site with a greppable token that encodes the
release it can be revisited in:

```nix
# UPGRADE(26.11): drop this local renderer; home-manager unstable exposes the
# Hyprland Lua generator as a lib function.
```

Token shape: `UPGRADE(<target-release>)` — one of the four markers in
[architecture/comment-markers](/architecture/comment-markers.md), and the only one taking a release
rather than an id. The release in the parens is the *earliest* release at
which the change becomes possible. One marker per site, co-located with the code it concerns so the
"why is this weird" answer is right there.

NixOS cuts a release every **May and November**, so the only valid release strings are
`<yy>.05` and `<yy>.11` (e.g. `26.05`, `26.11`, `27.05`). Pick the target accordingly — there is
no `.06` or `.10`.

# Backporting a single module

When the gap is one home-manager module, the marker can sit beside a fix rather than a promise:
displace the released module with the same file from a revision that has it. `builtins.fetchGit`
keeps this inside the mixin, so the whole backport is one marker in one file rather than a flake
input plus an override to find separately.

```nix
homeManagerVicinae = builtins.fetchGit {
  url = "https://github.com/nix-community/home-manager";
  rev = "979bfee6e1a7996fc395270d54c9b59e88762494";
  shallow = true;
};
# ...
disabledModules = [ "programs/vicinae" ];
imports = [ "${homeManagerVicinae}/modules/programs/vicinae" ];
```

A full 40-character `rev` is its own content address, so pure flake eval accepts the fetch with no
hash — nothing to hand-maintain, unlike `fetchTarball`. With `shallow` the clone is a couple of MiB.
The cost is that the revision lives outside `flake.lock`, so `nix flake update` and renovate never
see it, and evaluation needs network the first time.

A relative `disabledModules` string resolves against home-manager's `modules/` directory, and a
module that is a directory is keyed without `/default.nix`. `imports` and `disabledModules` are
structural keys, so `mkConditionalModule` passes them through ungated — the swap applies to every
configuration that loads the mixin, not just those enabling it.

# Steps at a release bump

Only two inputs are pinned to a release; everything else follows `nixpkgs`/unstable.

0. On the old lock, build every `nixosConfigurations.<host>` toplevel, every
   `homeConfigurations."<user>@<host>"` activation package, and `hm-options` / `nixos-options`,
   each with its own `--out-link result-old.<name>` (`/result*` is gitignored). Name the link at
   build time: renaming an out-link afterwards orphans its auto GC root.
1. Bump the two pinned inputs in `flake.nix` to the new release, then
   `nix flake update nixpkgs home-manager` — only those two, so the step 3 diff shows the release
   and nothing else:
   * `nixpkgs.url = "github:NixOS/nixpkgs/nixos-<new-release>"`
   * `home-manager.url = "github:nix-community/home-manager/release-<new-release>"`

   (Note the differing branch prefixes: `nixos-` for nixpkgs, `release-` for home-manager.)
   `nixpkgs-unstable` and the hyprland input are not release-pinned and need no change here.

   The dev shell's `hm-options` / `nixos-options` rebuild against the new pin on the next
   `direnv reload`. From here until the upgrade is done they are the only non-stale account of what
   the options are — surface and traps in `.claude/skills/{home-manager-options,nixos-options}/SKILL.md`.
2. Build the same set into `result-new.<name>` and fix until all build and `nix flake check` passes
   — see the traps below.
3. `nix store diff-closures result-old.<name> result-new.<name>` per closure. Done before the
   markers, so it shows upstream movement only. An entry going `→ ∅` is usually a second version
   collapsing into one, not a removal; confirm with `nix path-info -r`.
4. `grep -rn 'UPGRADE(<new-release>)' .` — deterministic, and any older `UPGRADE(<older>)` tokens
   that are now ≤ the new release are also actionable. Work each hit: apply the change and remove
   the marker. The comment at the site says what to do.
5. Move `pkgs-unstable` users back to `pkgs` where the new stable carries an adequate version.
6. Rebuild and verify per [rebuild](rebuild.md).
7. Once mother runs the new kernel module, `zpool upgrade` (no arguments) lists features the pools do
   not have yet. Enabling one is irreversible and an older ZFS (rescue media, a TrueNAS import) can
   no longer import the pool, so it is a decision, not a chore. `zpool upgrade <pool>` enables the
   rest; features marked `(*)` need `zpool set feature@<name>=enabled`.

# Traps at a bump

* **Infinite recursion in every configuration** — upstream wrapped a whole namespace we declare
  extension options under in `mkRenamedOptionModule` (`programs.regreet` →
  `services.displayManager.regreet` in 26.11). The alias forwards our `mkIf`-guarded definitions
  back into the option the guard reads. Move our options to the new path; a nested `mkDefault`
  written to the old path also fails, as a type error, since the alias does not discharge it.
* **A pname rename** breaks anything keyed by pname — `allowUnfreePackages`, and lookups such as
  the `jetbrains.idea` → `intellij-idea` one in `modules/home/public/jetbrains.nix`.
* **Newer linters** in the pre-commit hooks fail `nix flake check` on untouched files
  ([formatting-and-cspell](formatting-and-cspell.md)).

# Related

* [decisions/release-policy](/decisions/release-policy.md) — the stable-nixpkgs / matching-hm policy
  that creates these version gaps in the first place.
* [rebuild](rebuild.md) — how to build and switch after applying an upgrade.
* [track-upstream-blockers](track-upstream-blockers.md) — the sibling convention, for code waiting on
  an upstream bug rather than on a release.
