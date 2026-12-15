#!/bin/bash
# Execute un script en root sur la VM cible "quickstart" et filtre la banniere SSH.
#   wsl -d shirudo-lab -- bash $LAB_DIR/scripts/on-target.sh <script-cible.sh>
# Sans argument : ouvre un shell root interactif sur la cible (alias shirudo=shirudo-runtime).
LAB_DIR="${LAB_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
. ~/shirudo-env.sh >/dev/null
# (re)demarre la VM si elle ne tourne pas (rapide si elle tourne deja)
bash $LAB_DIR/scripts/40-vm-up.sh > ~/vm-up.log 2>&1 || { echo "VM non demarree, voir ~/vm-up.log" >&2; exit 1; }
if [ $# -eq 0 ]; then exec make -s -C testing vm-ssh VM_NAME=quickstart; fi
make -s -C testing vm-ssh VM_NAME=quickstart < "$1" 2>&1 |
	awk 'f; /^(Enable ESM|See https:\/\/ubuntu.com\/esm)/ {f=1}' |
	grep -v -e '^See https://ubuntu.com/esm' -e '^Pseudo-terminal will not'
