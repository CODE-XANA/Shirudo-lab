#!/bin/bash
# Lab Shirudo - DEMO 3 : les limites du shield app-sandbox (ce qu'il NE fait PAS).
#   wsl -d shirudo-lab -- bash $LAB_DIR/scripts/53-demo-limites.sh
LAB_DIR="${LAB_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
set -euo pipefail
S=$LAB_DIR/scripts
[ -d ~/shirudo/build/lab/app-sandbox-1.0.0 ] || bash $S/52-prepare-apache.sh | tail -1
cp $S/target/limits.php ~/shirudo/build/lab/limits.php
bash $S/on-target.sh $S/target/limits.sh
