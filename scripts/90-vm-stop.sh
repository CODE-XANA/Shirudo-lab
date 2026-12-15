#!/bin/bash
# Lab Shirudo : arrete la VM cible (son disque et son TPM logiciel sont conserves).
#   wsl -d shirudo-lab -- bash $LAB_DIR/scripts/90-vm-stop.sh
# Remise a zero complete de la VM : ajouter "clean"  (make vm-clean : nouveau disque, nouveau TPM, nouvelles cles)
LAB_DIR="${LAB_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
. ~/shirudo-env.sh >/dev/null
make -s -C testing vm-stop VM_NAME=quickstart
if [ "${1:-}" = clean ]; then make -s -C testing vm-clean VM_NAME=quickstart; fi
