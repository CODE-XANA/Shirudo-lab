#!/bin/bash
# Lab Shirudo - etape 1 : telecharge le noyau de test bpf-next (verifie SHA-256).
# A lancer en tant que "lab" :  wsl -d shirudo-lab -- bash $LAB_DIR/scripts/10-fetch-kernel.sh
LAB_DIR="${LAB_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
set -euo pipefail
cd ~/shirudo
testing/vm/kernel-artifact.sh fetch
echo "--- fichiers BTF / vmlinux disponibles :"
find . -path ./vendor/linux/vmlinux.h -prune -o \( -name 'vmlinux*' -o -name '*.btf' \) -newer README.md -print 2>/dev/null | grep -v '^./vendor/linux/vmlinux.h$' | head
