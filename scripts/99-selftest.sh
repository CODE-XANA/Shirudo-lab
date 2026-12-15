#!/bin/bash
# Lab Shirudo : demarre la VM si besoin, rejoue les 3 demos et verifie les resultats attendus.
#   wsl -d shirudo-lab -- bash $LAB_DIR/scripts/99-selftest.sh
LAB_DIR="${LAB_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
S=$LAB_DIR/scripts
L=~/lab-logs; mkdir -p $L
bash $S/40-vm-up.sh > $L/vm-up.log 2>&1 || { echo "ECHEC demarrage VM (voir $L/vm-up.log)"; exit 1; }
fail=0
check() { # fichier motif description
	if grep -qE -- "$2" "$L/$1.log"; then echo "  [OK]    $3"; else echo "  [ECHEC] $3"; fail=1; fi
}
for d in 51-demo-cycle-de-vie 52-demo-sandbox-apache 53-demo-limites; do
	bash $S/$d.sh 2>&1 | sed 's/\x1b\[[0-9;]*m//g' > $L/$d.log
done
echo "Demo 1 - cycle de vie / anti-tamper"
check 51-demo-cycle-de-vie '^Status: +ok' "la cible est saine (Status: ok)"
check 51-demo-cycle-de-vie 'image state: Permission denied' "binaire non fiable refuse"
check 51-demo-cycle-de-vie 'bpffs/tamper: Permission denied' "root ne lit pas les maps de shirudo"
check 51-demo-cycle-de-vie 'signature verification failed' "upatch falsifie rejete"
check 51-demo-cycle-de-vie 'PROG_LOAD\) -> -1 Permission denied' "BPF non signe refuse a root"
check 51-demo-cycle-de-vie 'basic loaded' "upatch signe charge"
check 51-demo-cycle-de-vie 'basic detached and unpinned' "upatch decharge"
echo "Demo 2 - sandbox Apache"
check 52-demo-sandbox-apache 'write shell.php: ok' "sans shield : l'attaque reussit"
check 52-demo-sandbox-apache 'write shell.php: refused' "avec shield : depot de .php bloque"
check 52-demo-sandbox-apache 'run a command: did not run' "avec shield : execution de commande bloquee"
check 52-demo-sandbox-apache '1.1.1.1 port 80: errno 13' "avec shield : sortie Internet bloquee"
echo "Demo 3 - limites"
check 53-demo-limites 'shell.PHP .*OK' "contournement par la casse (.PHP) possible"
check 53-demo-limites 'phtml.*OK' "extensions alternatives (.phtml/.phar) possibles"
check 53-demo-limites 'passwd +OK' "lectures non filtrees"
check 53-demo-limites '10.0.2.2.*autorise' "reseau prive autorise"
echo "Logs : $L"
exit $fail
