/run/shirudo/runtime/usr/bin/shirudo status | sed -n '/Tamper attempts/,/Loaded upatches/p'
journalctl -k --no-pager 2>/dev/null | grep -i -E 'shirudo.*(refus|deny|tamper)' | awk '{$1=$2=$3=$4=""; print}' | sort | uniq -c | sort -rn | head -8
