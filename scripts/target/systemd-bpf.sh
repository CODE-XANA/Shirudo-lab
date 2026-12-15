R=/run/shirudo/runtime/usr/bin/shirudo
n() { $R status | awk '/LoadNotLoader/ {print $2}'; }
a=$(n); systemd-run --wait -q -p IPAddressDeny=any /bin/true; echo "systemd-run IPAddressDeny=any -> exit $?"; b=$(n)
echo "LoadNotLoader : $a -> $b"
a=$(n); systemd-run --wait -q /bin/true; b=$(n); echo "service systemd sans option BPF : $a -> $b"
