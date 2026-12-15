#!/bin/bash
# Lab Shirudo - DEMO 2 : Apache/PHP vulnerable (php2shell simule) avec et sans shield app-sandbox.
#   wsl -d shirudo-lab -- bash $LAB_DIR/scripts/52-demo-sandbox-apache.sh
LAB_DIR="${LAB_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
set -euo pipefail
S=$LAB_DIR/scripts
bash $S/52-prepare-apache.sh | tail -1
bash $S/on-target.sh $S/target/apache-attack.sh
