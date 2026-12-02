---
type: Decision
title: Disk layouts
description: Fixed over-provisioning gap, swapfile over swap partition, no snapshot subvolumes, TPM2 unlock enrolled by hand — the choices behind `custom.disko.layout.*`.
tags: [decision, disko, ssd, luks, hibernate]
generated:
  by: claude-code/claude-opus-5
  at: 2026-12-02T00:00:00Z
---

# Over-provisioning is a hard reserve

Desktop disks end `main` short of the disk (`-100G`, about 10 %) instead of relying on TRIM plus a soft "stay under 85 %" rule: a full filesystem then still leaves the controller spare area. The gap only counts if the controller knows it is empty, so the drive is discarded before partitioning — see [install-nixos](/workflows/install-nixos.md#4-install).

# Swapfile, not a swap partition

Hibernate resumes from the btrfs swapfile without `resume=` or `boot.resumeDevice`: systemd writes the image's device and offset to the `HibernateLocation` EFI variable and the initrd resumes from it. This needs UEFI; a non-UEFI host would need an explicit resume offset.

# No snapshot subvolumes

Nothing is snapshotted — data worth keeping is backed up off-machine — so there are no separate `/var` subvolumes.

# TPM2 unlock is enrolled, not declared

Desktops enroll a TPM2 token into the LUKS2 header once after install, bound to PCRs 0+7. The initrd's `systemd-cryptsetup` tries header tokens on its own, so no `crypttab` option exists in the layout.
