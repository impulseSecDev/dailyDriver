{ config, pkgs, lib, ... }:
let
  rootUuid = "2a6e36dc-90b0-47bd-82c4-ac2d5fc1f281";
in
{
  # Tools for EFI inspection, signature verification, MOK enrollment, and gaming
  environment.systemPackages = with pkgs; [
    efibootmgr
    efitools
    mokutil
    sbsigntool
    sbctl
    heroic
  ];

  # Isolates standard nix system from EAC
  specialisation.eac.configuration = {
    boot.kernelParams = [
      "lockdown=integrity"
      "iommu.passthrough=0"
      "intel_iommu=on"
      "amd_iommu=on"
      "module.sig_enforce=1"
      "sysctl.kernel.kexec_load_disabled=1"
    ];

    boot.kernel.sysctl."kernel.kexec_load_disabled" = 1;
    security.lsm = [ "landlock" "lockdown" "yama" "integrity" "bpf" ];
  };

  # Pure flake activation script: reads /var/lib/eac-files on normal rebuilds,
  # and fetches/extracts Debian Trixie packages when EAC=1 is set.
  system.activationScripts.setupEacBoot = {
    deps = [ ];
    text = ''
      SRC_DIR="/var/lib/eac-files"
      DEST="/boot/EFI/eac-debian"
      WORK="/var/cache/eac-deb-sync"
      TRIGGER="$SRC_DIR/.update-now"

      copy_if_changed() {
        if [ -f "$1" ] && { [ ! -f "$2" ] || ! ${pkgs.diffutils}/bin/cmp -s "$1" "$2"; }; then
          cp -f "$1" "$2"
        fi
      }

      mkdir -p "$SRC_DIR"

      if [ "''${EAC:-0}" = "1" ] || [ -f "$TRIGGER" ]; then
        echo "Fetching latest Debian Trixie (amd64) EAC boot chain packages..."
        mkdir -p "$WORK/extracted"

        IDX_URL="https://deb.debian.org/debian/dists/trixie/main/binary-amd64/Packages.xz"
        if ${pkgs.curl}/bin/curl -fsSL "$IDX_URL" -o "$WORK/Packages.xz"; then
          ${pkgs.xz}/bin/xz -dkf "$WORK/Packages.xz"

          ${pkgs.python3}/bin/python3 - "$WORK/Packages" "$WORK/urls.txt" <<'PYEOF'
import re, sys

pkg_file, out_file = sys.argv[1], sys.argv[2]
with open(pkg_file, "r", encoding="utf-8", errors="replace") as f:
    blocks = f.read().split("\n\n")

packages = {}
for b in blocks:
    m_pkg = re.search(r"^Package:\s*(.+)$", b, re.M)
    m_fn = re.search(r"^Filename:\s*(.+)$", b, re.M)
    if m_pkg and m_fn:
        packages[m_pkg.group(1).strip()] = m_fn.group(1).strip()

meta = ""
for b in blocks:
    if re.search(r"^Package:\s*linux-image-amd64$", b, re.M):
        meta = b
        break

kernel_pkg = None
m_dep = re.search(r"^Depends:\s*(.+)$", meta, re.M)
if m_dep:
    for part in m_dep.group(1).split(","):
        cand = part.strip().split()[0]
        if re.match(r"^linux-image-6\..*-amd64$", cand) and cand in packages:
            kernel_pkg = cand
            break

targets = ["shim-signed", "systemd-boot-efi-amd64-signed"]
if kernel_pkg:
    targets.append(kernel_pkg)

with open(out_file, "w", encoding="utf-8") as out:
    for name in targets:
        if name in packages:
            out.write(f"{name}\thttps://deb.debian.org/debian/{packages[name]}\n")
PYEOF

          while IFS=$'\t' read -r pkg_name deb_url; do
            deb_path="$WORK/''${pkg_name}.deb"
            ${pkgs.curl}/bin/curl -fsSL "$deb_url" -o "$deb_path"
            ${pkgs.dpkg}/bin/dpkg-deb -x "$deb_path" "$WORK/extracted"
          done < "$WORK/urls.txt"

          SHIM_SRC="$(find "$WORK/extracted" -name 'shimx64.efi.signed' -print -quit)"
          MM_SRC="$(find "$WORK/extracted" -name 'mmx64.efi*' -print -quit)"
          SB_SRC="$(find "$WORK/extracted" -name 'systemd-bootx64.efi.signed' -print -quit)"
          VMLINUZ_SRC="$(find "$WORK/extracted/boot" -name 'vmlinuz-6.*-amd64' -print -quit)"
          INITRD_SRC="$(find "$WORK/extracted/boot" -name 'initrd.img-6.*-amd64' -print -quit)"

          [ -n "$SHIM_SRC" ] && copy_if_changed "$SHIM_SRC" "$SRC_DIR/shimx64.efi"
          [ -n "$MM_SRC" ] && copy_if_changed "$MM_SRC" "$SRC_DIR/mmx64.efi"
          [ -n "$SB_SRC" ] && copy_if_changed "$SB_SRC" "$SRC_DIR/systemd-bootx64.efi"
          [ -n "$VMLINUZ_SRC" ] && copy_if_changed "$VMLINUZ_SRC" "$SRC_DIR/vmlinuz"
          [ -n "$INITRD_SRC" ] && copy_if_changed "$INITRD_SRC" "$SRC_DIR/initrd"

          rm -f "$TRIGGER"
        else
          echo "Warning: Could not download Debian Trixie package index; using existing files in $SRC_DIR."
        fi
      fi

      if ${pkgs.util-linux}/bin/mountpoint -q /boot && [ -d "$SRC_DIR" ]; then
        echo "Checking EAC Linux v2 signed boot chain in $DEST..."
        mkdir -p "$DEST"

        copy_if_changed "$SRC_DIR/shimx64.efi"         "$DEST/shimx64.efi"
        copy_if_changed "$SRC_DIR/mmx64.efi"           "$DEST/mmx64.efi"
        copy_if_changed "$SRC_DIR/systemd-bootx64.efi" "$DEST/grubx64.efi"
        copy_if_changed "$SRC_DIR/vmlinuz"             "$DEST/vmlinuz-eac"
        copy_if_changed "$SRC_DIR/initrd"              "$DEST/initrd-eac"

        if [ -e /nix/var/nix/profiles/system/specialisation/eac ]; then
          EAC_INIT="$(readlink -f /nix/var/nix/profiles/system/specialisation/eac)/init"
          mkdir -p /boot/loader/entries
          cat > /boot/loader/entries/eac-v2.conf <<EOF
title   NixOS (EAC Linux v2)
linux   /EFI/eac-debian/vmlinuz-eac
initrd  /EFI/eac-debian/initrd-eac
options init=$EAC_INIT root=UUID=${rootUuid} lockdown=integrity sysctl.kernel.kexec_load_disabled=1 iommu.passthrough=0 intel_iommu=on amd_iommu=on module.sig_enforce=1
EOF
        fi
      fi
    '';
  };
}

