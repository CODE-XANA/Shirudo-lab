#!/bin/bash
# Lab Shirudo - DEMO 1 : cycle de vie d'un upatch + ce que root ne peut PAS faire.
#   wsl -d shirudo-lab -- bash $LAB_DIR/scripts/51-demo-cycle-de-vie.sh
# Prerequis : VM "quickstart" demarree (40-vm-up.sh).
LAB_DIR="${LAB_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
set -euo pipefail
. ~/shirudo-env.sh
OUT=build/lab; mkdir -p "$OUT"
step() { printf '\n\033[1;36m=== %s ===\033[0m\n' "$*"; }
target() { make -s -C testing vm-ssh VM_NAME=quickstart; }   # script sur stdin -> root sur la cible

step "OPERATEUR : compiler + signer (ML-DSA-87) testing/fixtures/basic.bpf.c"
shirudo build testing/fixtures/basic.bpf.c --keys-dir "$KEYS" \
	--vmlinux vendor/linux/vmlinux.h -o "$OUT/basic.upatch"
shirudo upatch info "$OUT/basic.upatch"
PAYLOAD=$(shirudo upatch info "$OUT/basic.upatch" | awk '/[Pp]ayload/ && /[0-9a-f]{64}/ {for(i=1;i<=NF;i++) if ($i ~ /^[0-9a-f]{64}$/) {print $i; exit}}')
shirudo build --unload basic --payload-sha256 "$PAYLOAD" --keys-dir "$KEYS" -o "$OUT/basic.unload.upatch"

step "OPERATEUR : fabriquer un upatch FALSIFIE (1 octet modifie dans la zone signee)"
cp "$OUT/basic.upatch" "$OUT/basic.tampered.upatch"
size=$(stat -c %s "$OUT/basic.tampered.upatch")
off=$((size / 2))
printf '\xff' | dd of="$OUT/basic.tampered.upatch" bs=1 seek=$off conv=notrunc status=none
echo "octet $off modifie"

step "CIBLE (root) : etat, attaques, chargement, dechargement"
target <<'EOS'
R=/run/shirudo/runtime/usr/bin/shirudo   # seul binaire de confiance
cd /workspace/shirudo
h() { printf '\n\033[1;33m--- %s\033[0m\n' "$*"; }
h "1. status (binaire de confiance)"; $R status
h "2. la copie non fiable du MEME binaire est refusee"; /usr/local/bin/shirudo status 2>&1 || true
h "3. root tente de lire les maps BPF de shirudo"; cat /run/shirudo/bpffs/tamper 2>&1 || true
h "4. root tente de charger un upatch FALSIFIE"; $R upatch load build/lab/basic.tampered.upatch 2>&1 || true
h "5. root tente de charger un programme BPF non signe"
python3 - <<'PY' 2>&1 || true
import ctypes, os
libc = ctypes.CDLL(None, use_errno=True)
# BPF_PROG_LOAD (5) d'un programme socket_filter minimal "r0=0; exit"
insns = (ctypes.c_uint64 * 2)(0x00000000000000b7, 0x0000000000000095)
lic = ctypes.create_string_buffer(b"GPL")
attr = (ctypes.c_uint8 * 256)()
ctypes.memmove(ctypes.addressof(attr), (ctypes.c_uint32 * 2)(1, 2), 8)        # prog_type=SOCKET_FILTER, insn_cnt=2
ctypes.memmove(ctypes.addressof(attr) + 8, (ctypes.c_uint64 * 2)(ctypes.addressof(insns), ctypes.addressof(lic)), 16)
fd = libc.syscall(321, 5, ctypes.byref(attr), 256)   # __NR_bpf = 321 (x86-64)
print("bpf(BPF_PROG_LOAD) ->", fd, os.strerror(ctypes.get_errno()) if fd < 0 else "CHARGE (!)")
PY
h "6. chargement du upatch SIGNE"; $R upatch load build/lab/basic.upatch
$R upatch list
h "7. compteurs de tentatives (tamper) apres nos attaques"; $R status | sed -n '/Tamper attempts/,/Loaded upatches/p'
h "8. dechargement (lui aussi doit etre signe)"; $R upatch unload build/lab/basic.unload.upatch; $R upatch list
EOS
