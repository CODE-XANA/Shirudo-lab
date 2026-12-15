# Execute en root SUR LA CIBLE (via on-target.sh). DEMO 3 : limites du shield app-sandbox.
R=/run/shirudo/runtime/usr/bin/shirudo
cd /workspace/shirudo
P=/workspace/shirudo/build/lab/app-sandbox-1.0.0/upatches
APACHE="sh upatches/app-sandbox/demo/apache.sh"
WWW=/var/lib/app-sandbox-demo/var/www/html
h() { printf '\n=== %s\n' "$*"; }
attack() { curl --silent --insecure --max-time 15 "https://127.0.0.1:8443/$1"; }

$APACHE stop >/dev/null 2>&1 || true
$R upatch unload $P/app-sandbox.unload.upatch >/dev/null 2>&1 || true
[ -d /var/lib/app-sandbox-demo ] || $APACHE install /workspace/shirudo/build/tutorial/apache-php.tar
cp /workspace/shirudo/build/lab/limits.php "$WWW/limits.php"   # copie par 53-demo-limites.sh

h "TEST 1 : Apache deja lance AVANT le chargement du shield est-il confine ? (resultat : oui)"
$APACHE start >/dev/null 2>&1; sleep 2
$R upatch load $P/app-sandbox.upatch 2>&1 | grep -v php-fpm | tail -1
attack attack.php

h "LIMITES 2-5 : ce que l'attaquant peut encore faire DANS le sandbox"
attack limits.php

h "LIMITE 6 : un binaire copie n'a pas le label (le label suit le fichier, pas le chemin d'origine)"
cp /usr/sbin/apache2 /tmp/apache2-copy
python3 - <<'PY'
import os
for f in ("/usr/sbin/apache2", "/tmp/apache2-copy"):
    try: v = os.getxattr(f, "security.bpf.shirudo.policy").hex()
    except OSError as e: v = "aucun label (%s)" % e.strerror
    print(f"   {f:22} -> {v}")
PY
echo "   (seul root hors sandbox peut faire cette copie : le sandbox d'Apache, lui, ne peut pas l'executer)"
rm -f /tmp/apache2-copy

h "Nettoyage"
$APACHE stop >/dev/null 2>&1
rm -f "$WWW/limits.php"
$R upatch unload $P/app-sandbox.unload.upatch 2>&1 | tail -1
