#!/bin/bash
# Lab Shirudo - DEMO 5 : observabilite runtime (kernel-obs) - une intrusion reconstituee depuis le noyau.
#   wsl -d shirudo-lab -e bash $LAB_DIR/scripts/70-demo-observabilite.sh [--keep]
# Prerequis : pile backend (60-stack-up.sh). --keep : laisse kernel-obs charge a la fin.
LAB_DIR="${LAB_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
set -uo pipefail
. ~/shirudo-env.sh >/dev/null
S=$LAB_DIR/scripts
. $S/lib-backend.sh
CAT=build/lab/obs.json; NS=oci://127.0.0.1:15444/observability
OUT=$LAB_DIR/resultats; mkdir -p $OUT
step() { printf '\n\033[1;36m=== %s ===\033[0m\n' "$*"; }
SQL() { podman exec -i shirudo-dev-clickhouse clickhouse-client --param_start="$START" --param_end="$END" < "$S/sql/$1"; }

fail() { printf '\033[1;31mECHEC : %s\033[0m\n' "$*"; exit 1; }
ensure_stack || exit 1

step "1. Deploiement de kernel-obs via l'arbre signe (35 programmes eBPF, observation pure : rien n'est bloque)"
if echo "/run/shirudo/runtime/usr/bin/shirudo upatch list" | T | grep -qE '^ +kernel-obs +yes'; then
	echo "kernel-obs deja charge."
	V=$(jq -r '.shields[0].version // empty' $CAT 2>/dev/null); D=$(digest kernel-obs 2>/dev/null)
else
	V=$(next_version); publish $NS $V upatches/kernel-obs || fail "publication de kernel-obs dans le registre"
	D=$(digest kernel-obs); [ -n "$D" ] || fail "digest de kernel-obs introuvable dans $CAT"
	tree_op add $NS/kernel-obs:$V $D || fail "ajout de kernel-obs dans l'arbre signe"
	wait_upatch kernel-obs yes || fail "kernel-obs n'a pas ete charge par la cible"
fi
echo "/run/shirudo/runtime/usr/bin/shirudo upatch map kernel-obs | sed -n '1,12p'" | T

step "2. Intrusion simulee sur la cible (compte webapp compromis -> root -> persistance)"
bash $S/on-target.sh $S/target/intrusion.sh | tee /tmp/intrusion.out
START=$(awk '/^START/{print $2}' /tmp/intrusion.out); END=$(awk '/^END/{print $2}' /tmp/intrusion.out)
echo "Attente de l'export des tables (timer 5 s -> OpenTelemetry -> ClickHouse)..."
for _ in $(seq 1 20); do
	n=$(SQL detections.sql | grep -c 'T1611') ; [ "$n" -ge 1 ] && break; sleep 5
done

step "3. Vue SOC : detections MITRE ATT&CK reconstituees depuis le noyau"
SQL detections.sql | tee $OUT/detections.txt

step "4. Volume et delai d'export"
SQL stats.sql | tee $OUT/stats.txt
SQL timeline.sql > $OUT/chronologie-complete.txt
echo "Chronologie brute complete ($(grep -c '│ [0-9]' $OUT/chronologie-complete.txt) evenements) : C:\\Labs\\shirudo\\resultats\\chronologie-complete.txt"

if [ "${1:-}" != --keep ] && [ -n "${D:-}" ]; then
	step "5. Fin de l'observation : operation 'delete' signee"
	tree_op delete $NS/kernel-obs:$V $D
	wait_upatch kernel-obs none
	echo "(les enregistrements deja exportes restent dans ClickHouse)"
fi
