#!/bin/bash
# Lab Shirudo - etape 3 : compile shirudo (operateur) + helper de signature,
# et installe l'environnement du lab dans ~/.bashrc de l'utilisateur lab.
#   wsl -d shirudo-lab -- bash $LAB_DIR/scripts/30-build.sh
LAB_DIR="${LAB_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
set -euo pipefail
cd ~/shirudo

# Environnement du lab, charge par chaque shell interactif
cat > ~/shirudo-env.sh <<'EOF'
# --- environnement du lab Shirudo ---
cd ~/shirudo 2>/dev/null || true
[ -f build/vm-toolchain.env ] && . build/vm-toolchain.env
export PATH="$HOME/shirudo:$HOME/shirudo/tools/shirudo-build:$HOME/.bun/bin:$PATH"
# Cles privees hors de /tmp (WSL vide /tmp a chaque redemarrage)
export TEST_VM_HOST_PRIVATE_DIR=$HOME/.shirudo-private
export KEYS=$TEST_VM_HOST_PRIVATE_DIR/operator-keys/keys
export TEST_VM_STACK_PRIVATE_DIR=$HOME/.shirudo-stack-private   # cles TLS de la pile backend
[ -f build/test-vm/stack/env ] && . build/test-vm/stack/env      # TREE, BPM_OCI_CA_FILE, CLICKHOUSE_CLIENT
export TREE BPM_OCI_CA_FILE CLICKHOUSE_CLIENT 2>/dev/null || true
# shirudo verrouille sa memoire : il faut memlock illimite dans chaque shell
if [ "$(ulimit -l)" != unlimited ]; then
	sudo prlimit --pid $$ --memlock=unlimited:unlimited 2>/dev/null
fi
EOF
grep -q shirudo-env.sh ~/.bashrc || echo '. ~/shirudo-env.sh' >> ~/.bashrc
. ~/shirudo-env.sh

# bun (pour xtop, la console terminal du backend) : release officielle GitHub oven-sh/bun
if [ ! -x ~/.bun/bin/bun ]; then
	d=$(mktemp -d); curl -fsSL -o "$d/bun.zip" https://github.com/oven-sh/bun/releases/latest/download/bun-linux-x64.zip
	python3 -I -c "import zipfile,sys; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])" "$d/bun.zip" "$d"
	mkdir -p ~/.bun/bin && install -m 0755 "$d/bun-linux-x64/bun" ~/.bun/bin/bun && rm -rf "$d"
fi

openssl version
make -j"$(nproc)"
make shirudo-build -j"$(nproc)"
./shirudo version || ./shirudo --version || true
echo "BUILD OK"
