#!/bin/bash
# Lab Shirudo - pile backend : registre OCI + collecteur OpenTelemetry + ClickHouse (backend d'exemple),
# en conteneurs Podman sur le loopback de la distro. Puis enrolement de la VM cible dans le backend.
#   wsl -d shirudo-lab -- bash $LAB_DIR/scripts/60-stack-up.sh
LAB_DIR="${LAB_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
set -euo pipefail
. ~/shirudo-env.sh
W=build/test-vm/stack
# Podman (contrairement a Docker) ne cree pas les dossiers montes en volume ; en rootless les
# utilisateurs des conteneurs sont des sous-UID : dossiers ouverts en ecriture (distro dediee au lab).
mkdir -p $W/registry $W/clickhouse $W/out
chmod 0777 $W/registry $W/clickhouse $W/out 2>/dev/null || true   # deja repris par un conteneur
make stack-up
bash $LAB_DIR/scripts/40-vm-up.sh | tail -1
. $W/env
make vm-enroll VM_NAME=quickstart
echo "STACK UP"
