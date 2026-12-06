# `nix run .#vm`: boots the installer ISO in QEMU with UEFI and a 60 GB disk,
# to try the installer without touching real hardware. The disk is kept in
# ~/.cache/dots-vm; delete that folder to start over.
{
  writeShellApplication,
  qemu_kvm,
  OVMF,
  coreutils,
  iso,
}:

writeShellApplication {
  name = "dots-vm";
  runtimeInputs = [
    qemu_kvm
    coreutils
  ];
  text = ''
    dir=''${XDG_CACHE_HOME:-$HOME/.cache}/dots-vm
    mkdir -p "$dir"
    [ -f "$dir/disk.qcow2" ] || qemu-img create -f qcow2 "$dir/disk.qcow2" 60G
    [ -f "$dir/OVMF_VARS.fd" ] || install -m 644 ${OVMF.fd}/FV/OVMF_VARS.fd "$dir/OVMF_VARS.fd"
    isos=(${iso}/iso/*.iso)

    exec qemu-system-x86_64 \
      -enable-kvm -machine q35 -cpu host -smp 4 -m 8G \
      -drive if=pflash,format=raw,readonly=on,file=${OVMF.fd}/FV/OVMF_CODE.fd \
      -drive if=pflash,format=raw,file="$dir/OVMF_VARS.fd" \
      -drive file="$dir/disk.qcow2",if=virtio \
      -cdrom "''${isos[0]}" \
      -nic user,model=virtio-net-pci \
      -vga virtio -display gtk \
      "$@"
  '';
}
