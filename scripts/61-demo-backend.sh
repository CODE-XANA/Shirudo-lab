#!/bin/bash
# Lab Shirudo - DEMO 4 : chaine complete "production" avec la pile backend.
#   wsl -d shirudo-lab -e bash $LAB_DIR/scripts/61-demo-backend.sh
# Prerequis : 60-stack-up.sh (registre OCI + collecteur + ClickHouse, VM enrolee).
#
#   operateur : build+signe 3 shields -> push registre OCI -> catalogue au backend
#             -> "tree append" (arbre signe d'operations)  ==> RIEN n'est lance a la main sur la cible
#   cible     : timer shirudo-bpm-tree-sync (10 s) verifie l'arbre, tire le paquet, charge l'upatch
#   backend   : keepalives attestes TPM -> checks signed/fresh/reported/chain/head/set
LAB_DIR="${LAB_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
set -uo pipefail
. ~/shirudo-env.sh >/dev/null
. build/test-vm/stack/env
export BPM_OCI_CA_FILE CLICKHOUSE_CLIENT="podman exec -i shirudo-dev-clickhouse clickhouse-client"
S=$LAB_DIR/scripts
NS=oci://127.0.0.1:15444/prod
N=$(( $(cat ~/.shirudo-demo-version 2>/dev/null || echo 1) + 1 )); echo $N > ~/.shirudo-demo-version
VERSION=1.0.$N                    # l'index n'accepte une version qu'une fois
CAT=build/lab/catalog.json
rm -f $CAT
mkdir -p build/lab
step() { printf '\n\033[1;36m=== %s ===\033[0m\n' "$*"; }
T() { make -s -C testing vm-ssh VM_NAME=quickstart 2>/dev/null | awk 'f; /^(Enable ESM|See https:\/\/ubuntu.com\/esm)/{f=1}' | grep -v '^See https://ubuntu.com/esm'; }
CH() { $CLICKHOUSE_CLIENT --query "$1"; }
# NB : --tenant est absent des guides officiels ; sans lui, l arbre ne vaut que pour les noeuds non enroles
checks() {
	tools/backend/jobs/tree-ingest --tenant acme --shirudo "$PWD/shirudo" --cert "$KEYS/cert.der" "$TREE" 2>&1 | tail -1
	sleep 12   # au moins un keepalive apres l'operation
	CH "SYSTEM REFRESH VIEW shirudo.node_status_mv; SYSTEM WAIT VIEW shirudo.node_status_mv"
	CH "SELECT node_id, status, trust, loaded FROM shirudo.node_status FORMAT PrettyCompactMonoBlock"
	CH "SELECT arrayJoin(log) FROM shirudo.node_status"
}
wait_upatch() { # nom yes|none : attend que la cible ait (de)charge l'upatch via la synchro de l'arbre
	local t0=$SECONDS
	for _ in $(seq 1 30); do
		if [ "$2" = yes ]; then
			echo "/run/shirudo/runtime/usr/bin/shirudo upatch list" | T | grep -qE "^ +$1 +yes" && break
		else
			echo "/run/shirudo/runtime/usr/bin/shirudo upatch list" | T | grep -qE "^ +$1 " || break
		fi
		sleep 3
	done
	echo "(cible synchronisee en $((SECONDS - t0)) s, sans commande lancee sur la cible)"
}
probe_kernel='python3 /workspace/shirudo/upatches/kernel-cve/sources/cve-2026-31431-crypto-algif-aead-copy-fail/reproducer/cve-2026-31431-splice-probe.py'
probe_java='sh /workspace/shirudo/testing/end2end/guarded-jvm.sh /workspace/shirudo/upatches/test/badDecoder.jar 2>&1 | grep -E "badDecoder|guard|status"'
probe_web='sh /workspace/shirudo/upatches/app-sandbox/demo/apache.sh stop >/dev/null 2>&1; sh /workspace/shirudo/upatches/app-sandbox/demo/apache.sh start >/dev/null 2>&1; sleep 2; curl -s -k https://127.0.0.1:8443/attack.php | grep -E "shell.php|command|1.1.1.1"'

step "0. Preparation : programme de test Java, Apache installe sur la cible"
upatches/test/build.sh >/dev/null
[ -s build/tutorial/apache-php.tar ] || bash $S/52-prepare-apache.sh >/dev/null
echo "[ -d /var/lib/app-sandbox-demo ] || sh /workspace/shirudo/upatches/app-sandbox/demo/apache.sh install /workspace/shirudo/build/tutorial/apache-php.tar >/dev/null" | T

step "1. CIBLE NON PROTEGEE : les 3 failles sont exploitables"
{ echo "echo '[noyau Copy Fail CVE-2026-31431]'; $probe_kernel"
  echo "echo '[JVM java2shell]'; $probe_java"
  echo "echo '[web php2shell]'; $probe_web"; } | T

step "2. OPERATEUR : build + signature + publication des 3 shields (version $VERSION)"
# --new-index seulement si le namespace n'a pas encore d'index signe
NEW=--new-index
curl -fs --cacert "$BPM_OCI_CA_FILE" https://127.0.0.1:15444/v2/prod/bpm-index/tags/list >/dev/null && NEW=
tools/put-shields --version "$VERSION" --keys-dir "$KEYS" --catalog "$CAT" $NEW "$NS" \
	upatches/kernel-cve/cve-2026-31431-alg-splice-block.bee upatches/java-base64 upatches/app-sandbox 2>&1 |
	grep -E 'pushed|put-shields:'
[ -s $CAT ] || { echo "ECHEC de la publication des shields"; exit 1; }
D_CVE=$(jq -r 'first(.shields[] | select(.package == "cve-2026-31431-alg-splice-block")).manifest_digest' $CAT)
D_JAVA=$(jq -r 'first(.shields[] | select(.package == "java-base64")).manifest_digest' $CAT)
D_WEB=$(jq -r 'first(.shields[] | select(.package == "app-sandbox")).manifest_digest' $CAT)
step "3. BACKEND : catalogue des shields disponibles (et des CVE qu'ils couvrent)"
tools/backend/jobs/shields-put $CAT

step "4. DEPLOIEMENT : ajout des 3 shields a l'arbre signe que suit la cible"
for p in "cve-2026-31431-alg-splice-block $D_CVE" "java-base64 $D_JAVA" "app-sandbox $D_WEB"; do
	set -- $p
	shirudo bpm tree append "$NS/$1:$VERSION" --package-digest "$2" "$TREE" --tree-id local-tree --keys-dir "$KEYS"
done
wait_upatch cve-2026-31431-alg-splice-block yes
wait_upatch java-base64 yes
wait_upatch app-sandbox yes
echo "/run/shirudo/runtime/usr/bin/shirudo upatch list" | T

step "5. CIBLE PROTEGEE : memes attaques (ni reboot, ni redemarrage, ni modification du code)"
{ echo "echo '[noyau Copy Fail CVE-2026-31431]'; $probe_kernel"
  echo "echo '[JVM java2shell]'; $probe_java"
  echo "echo '[web php2shell]'; $probe_web"; } | T

step "6. BACKEND : conformite de la cible par rapport a l'arbre"
checks
echo "--- catalogue des shields connus du backend (et CVE couvertes)"
CH "SELECT package, version, fixes FROM shirudo.shield_catalog FINAL ORDER BY put_at DESC LIMIT 3 FORMAT PrettyCompactMonoBlock"
echo "--- CVE couvertes par l'arbre de la cible"
CH "SELECT DISTINCT advisory, id AS shield FROM shirudo.upatch_fixes WHERE tenant='acme' ORDER BY advisory FORMAT PrettyCompactMonoBlock"
echo "NB : 'reported: FAIL, tamper +N' = les compteurs anti-falsification ont monte depuis le boot."
echo "     Dans ce lab, chaque demarrage d'un gestionnaire systemd utilisateur (connexion, su -, tests JVM) ajoute 6"
echo "     (systemd tente de charger son propre BPF, refuse par shirudo) : le controle n'a pas de seuil."

step "7. RETRAIT (le correctif definitif est deploye) : operations 'delete' signees"
for p in "cve-2026-31431-alg-splice-block $D_CVE" "java-base64 $D_JAVA" "app-sandbox $D_WEB"; do
	set -- $p
	shirudo bpm tree append "$NS/$1:$VERSION" --package-digest "$2" "$TREE" --tree-id local-tree --keys-dir "$KEYS" --op delete
done
wait_upatch app-sandbox none
echo "sh /workspace/shirudo/upatches/app-sandbox/demo/apache.sh stop >/dev/null 2>&1; /run/shirudo/runtime/usr/bin/shirudo upatch list" | T
checks
