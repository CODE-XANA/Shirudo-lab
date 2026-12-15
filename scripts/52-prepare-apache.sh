#!/bin/bash
# Lab Shirudo - DEMO 2 (preparation) : image Apache+PHP "vulnerable" + paquet app-sandbox signe.
#   wsl -d shirudo-lab -- bash $LAB_DIR/scripts/52-prepare-apache.sh
LAB_DIR="${LAB_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
set -euo pipefail
. ~/shirudo-env.sh
mkdir -p build/tutorial build/lab
[ -s build/tutorial/apache-php.tar ] || upatches/app-sandbox/demo/build.sh build/tutorial/apache-php.tar
# Paquet signe (.bee) construit depuis le Beefile ; bpm build cherche bpf/ dans le dossier courant
cd build/lab
[ -e bpf ] || ln -s ../../bpf bpf
rm -f app-sandbox-*.bee
shirudo bpm build ../../upatches/app-sandbox --version 1.0.0 --keys-dir "$KEYS" \
	--vmlinux ../../vendor/linux/vmlinux.h
ls -l app-sandbox-*.bee
# bpm install exige un depot OCI ; pour le lab on extrait le .upatch signe et on le charge directement
rm -rf app-sandbox-1.0.0 && tar -xzf app-sandbox-1.0.0.bee
ls app-sandbox-1.0.0/upatches
