# Fonctions communes aux demos backend (sourcer apres ~/shirudo-env.sh)
LAB_DIR="${LAB_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
. build/test-vm/stack/env
export BPM_OCI_CA_FILE CLICKHOUSE_CLIENT="podman exec -i shirudo-dev-clickhouse clickhouse-client"
CH() { $CLICKHOUSE_CLIENT --query "$1"; }
T() { make -s -C testing vm-ssh VM_NAME=quickstart 2>/dev/null | awk 'f; /^(Enable ESM|See https:\/\/ubuntu.com\/esm)/{f=1}' | grep -v '^See https://ubuntu.com/esm'; }
next_version() { local n=$(( $(cat ~/.shirudo-demo-version 2>/dev/null || echo 1) + 1 )); echo $n > ~/.shirudo-demo-version; echo 1.0.$n; }
# publie des paquets dans un namespace ; ecrit le catalogue $CAT
publish() { # namespace version beefile...
	local ns=$1 v=$2; shift 2; local new=--new-index
	curl -fs --cacert "$BPM_OCI_CA_FILE" "https://127.0.0.1:15444/v2/${ns#oci://127.0.0.1:15444/}/bpm-index/tags/list" >/dev/null && new=
	rm -f "$CAT"
	tools/put-shields --version "$v" --keys-dir "$KEYS" --catalog "$CAT" $new "$ns" "$@" 2>&1 | grep -E 'pushed|put-shields:'
	[ -s "$CAT" ] && tools/backend/jobs/shields-put "$CAT"
}
digest() { jq -r --arg p "$1" 'first(.shields[] | select(.package == $p)).manifest_digest' "$CAT"; }
tree_op() { # add|delete ref digest
	shirudo bpm tree append "$2" --package-digest "$3" "$TREE" --tree-id local-tree --keys-dir "$KEYS" --op "$1" >/dev/null
}
wait_upatch() { # nom yes|none
	local t0=$SECONDS
	for _ in $(seq 1 30); do
		if [ "$2" = yes ]; then echo "/run/shirudo/runtime/usr/bin/shirudo upatch list" | T | grep -qE "^ +$1 +yes" && { echo "(cible synchronisee en $((SECONDS - t0)) s, sans commande lancee sur la cible)"; return 0; }
		else echo "/run/shirudo/runtime/usr/bin/shirudo upatch list" | T | grep -qE "^ +$1 " || { echo "(cible synchronisee en $((SECONDS - t0)) s, sans commande lancee sur la cible)"; return 0; }; fi
		sleep 3
	done
	echo "(cible toujours pas synchronisee apres $((SECONDS - t0)) s)"; return 1
}
# La pile s'arrete avec WSL (reboot, wsl --shutdown) : la relancer si besoin, comme la VM.
ensure_stack() {
	curl -s -o /dev/null --max-time 3 http://127.0.0.1:15444/v2/ \
	&& podman container inspect -f '{{.State.Running}}' shirudo-dev-clickhouse 2>/dev/null | grep -q true && return 0
	printf '\n\033[1;36m=== 0. Pile backend arretee : demarrage (registre, collecteur, ClickHouse) et enrolement de la cible ===\033[0m\n'
	bash $LAB_DIR/scripts/60-stack-up.sh || { echo "ECHEC : la pile backend n'a pas demarre"; return 1; }
	. ~/shirudo-env.sh >/dev/null; . build/test-vm/stack/env
}
