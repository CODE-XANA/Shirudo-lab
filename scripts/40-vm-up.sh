#!/bin/bash
# Lab Shirudo - etape 4 : demarre la VM cible "quickstart" (QEMU/KVM + swtpm, noyau bpf-next signe).
#   wsl -d shirudo-lab -- bash $LAB_DIR/scripts/40-vm-up.sh
# La VM de test est jetable : le projet n'a pas de "reprise". Si un etat ancien existe et que
# la VM ne tourne plus (ex. apres un redemarrage de WSL/Windows), on le nettoie et on reboote.
# Le bundle (binaire cible, image dm-verity, cles de signature) est en cache : ~1-2 min.
LAB_DIR="${LAB_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
set -euo pipefail
. ~/shirudo-env.sh
echo "memlock: $(ulimit -l)"
STATE=build/test-vm/vms/quickstart
running() { systemctl --user is-active -q shirudo-vm-quickstart-qemu.service 2>/dev/null ||
	systemctl is-active -q shirudo-vm-quickstart-qemu.service 2>/dev/null; }
if running; then
	echo "VM deja demarree."; exit 0
fi
if [ -d "$STATE" ]; then
	echo "Etat d'une VM arretee trouve : nettoyage (vm-clean) avant redemarrage."
	make -s -C testing vm-clean VM_NAME=quickstart
fi
make -C testing vm VM_NAME=quickstart
# Nouvelle VM = nouveau TPM = nouvelles cles : si la pile backend tourne, on reenrole la cible
if podman container inspect -f '{{.State.Running}}' shirudo-dev-clickhouse 2>/dev/null | grep -q true; then
	. build/test-vm/stack/env
	make -s vm-enroll VM_NAME=quickstart | grep -E 'enrolled|allowed'
fi
echo "VM UP"
