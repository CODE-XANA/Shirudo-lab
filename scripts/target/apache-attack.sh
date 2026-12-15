# Execute en root SUR LA CIBLE (via on-target.sh). DEMO 2 : sandbox Apache/PHP face a php2shell.
R=/run/shirudo/runtime/usr/bin/shirudo
cd /workspace/shirudo
P=/workspace/shirudo/build/lab/app-sandbox-1.0.0/upatches
APACHE="sh upatches/app-sandbox/demo/apache.sh"
h() { printf '\n--- %s\n' "$*"; }
attack() { curl --silent --insecure --max-time 10 https://127.0.0.1:8443/attack.php; }

$APACHE stop >/dev/null 2>&1 || true
$R upatch unload $P/app-sandbox.unload.upatch >/dev/null 2>&1 || true
[ -d /var/lib/app-sandbox-demo ] || $APACHE install /workspace/shirudo/build/tutorial/apache-php.tar

h "A. SANS protection : l'attaquant (attack.php = RCE PHP simulee) fait ce qu'il veut"
$APACHE start >/dev/null 2>&1; sleep 2
curl --silent --insecure https://127.0.0.1:8443/index.php; echo
attack
$APACHE stop >/dev/null 2>&1
# (attack.php efface lui-meme ce qu'avait laisse la requete precedente)

h "B. Chargement du shield app-sandbox (signe), sans toucher Apache ni PHP"
$R upatch load $P/app-sandbox.upatch 2>&1 | tail -3
$R upatch list
python3 -c 'import os; print("label xattr /usr/sbin/apache2 =", os.getxattr("/usr/sbin/apache2", "security.bpf.shirudo.policy").hex())'

h "C. AVEC protection : meme attaque"
$APACHE start >/dev/null 2>&1; sleep 2
curl --silent --insecure https://127.0.0.1:8443/index.php; echo
attack
ls /var/lib/app-sandbox-demo/var/www/html/uploads

h "D. Limite : root HORS sandbox n'est pas concerne (le sandbox suit l'executable, pas l'utilisateur)"
touch /var/lib/app-sandbox-demo/var/www/html/uploads/root-was-here.php && echo "root a cree un .php : OK (attendu)"
rm -f /var/lib/app-sandbox-demo/var/www/html/uploads/root-was-here.php

h "E. Limite : root ne peut pas retirer le label pour liberer Apache"
python3 -c 'import os; os.removexattr("/usr/sbin/apache2","security.bpf.shirudo.policy")' 2>&1 | tail -1

h "F. Retrait du shield (unload signe) et nettoyage"
$APACHE stop >/dev/null 2>&1
$R upatch unload $P/app-sandbox.unload.upatch 2>&1 | tail -1
$R upatch list
