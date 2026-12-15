#!/bin/bash
# Lab Shirudo : arrete la pile backend.
#   wsl -d shirudo-lab -e bash $LAB_DIR/scripts/62-stack-down.sh          # arrete les conteneurs (donnees gardees)
#   wsl -d shirudo-lab -e bash $LAB_DIR/scripts/62-stack-down.sh purge    # make stack-down : registre, arbre,
#                                                                                     # tables ClickHouse et CA effaces
LAB_DIR="${LAB_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
. ~/shirudo-env.sh >/dev/null
if [ "${1:-}" = purge ]; then
	make stack-down
	echo "NB : la VM fait confiance a l'ancienne CA ; elle sera recreee au prochain 60-stack-up.sh"
	bash $LAB_DIR/scripts/90-vm-stop.sh clean
else
	podman stop shirudo-dev-collector shirudo-dev-clickhouse shirudo-dev-registry
fi
