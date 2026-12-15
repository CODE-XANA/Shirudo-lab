R=/run/shirudo/runtime/usr/bin/shirudo
n() { $R status | awk '/LoadNotLoader/ {print $2}'; }
u=$(id -u shirudo-e2e-guard)
for i in 1 2; do a=$(n); systemctl restart user@$u.service; sleep 1; b=$(n); echo "redemarrage user@$u (gestionnaire systemd utilisateur) : LoadNotLoader $a -> $b"; done
a=$(n); sleep 15; b=$(n); echo "15 s sans rien faire : $a -> $b"
