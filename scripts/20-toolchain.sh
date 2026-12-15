#!/bin/bash
# Lab Shirudo - etape 2 : toolchain (en root, dans la distro dediee shirudo-lab uniquement).
#   wsl -d shirudo-lab -u root -- bash $LAB_DIR/scripts/20-toolchain.sh
# Reprend le script CI officiel .github/scripts/vm-toolchain.sh :
# clang/LLVM 23 (apt.llvm.org, cle verifiee), OpenSSL 3.5.10 (SHA-256 verifie), libtpms,
# puis les paquets de la VM de test listes dans Documentation/start/quickstart.rst.
LAB_DIR="${LAB_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
set -euo pipefail
REPO=/home/lab/shirudo
cd "$REPO"
export DEBIAN_FRONTEND=noninteractive

BPF_VMLINUX_BTF=$REPO/artifacts/bpf-next-kernel-debs/vmlinux.btf \
	sh .github/scripts/vm-toolchain.sh

apt-get install -y --no-install-recommends \
	qemu-system-x86 qemu-utils swtpm swtpm-tools tpm2-tools libtss2-tcti-swtpm0t64 \
	cloud-image-utils libguestfs-tools dracut-core cryptsetup-bin e2fsprogs \
	openssh-client iproute2 isc-dhcp-client curl kmod file jq openssl \
	libelf-dev zlib1g-dev libzstd-dev libluajit-5.1-dev libc6-dev \
	libbpf-dev podman catatonit golang-github-containernetworking-plugin-dnsname uidmap slirp4netns fuse-overlayfs dpkg-dev socat

# Correctif documente pour le dracut 060 d'Ubuntu 24.04
[ -e /usr/lib/systemd/systemd-pcrphase ] || ln -s systemd-pcrextend /usr/lib/systemd/systemd-pcrphase

# libguestfs a besoin de lire le noyau de l'hote
chmod 0644 /boot/vmlinuz-* 2>/dev/null || true

# Podman joue le role de "docker" (wrapper : voir docker-shim.sh)
rm -f /usr/local/bin/docker
install -m 0755 $LAB_DIR/scripts/docker-shim.sh /usr/local/bin/docker

# Les services systemd de "lab" (QEMU, swtpm de la VM) doivent survivre a la fermeture de ses sessions
loginctl enable-linger lab

chown -R lab:lab "$REPO"
echo "TOOLCHAIN OK: $(clang -dumpversion)"
