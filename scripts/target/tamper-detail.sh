R=/run/shirudo/runtime/usr/bin/shirudo
$R status --json | python3 -c 'import json,sys; d=json.load(sys.stdin); print(json.dumps({k:v for k,v in d.items() if "tamper" in k.lower() or "attempt" in k.lower()}, indent=1)[:1500])'
$R status --help 2>&1 | grep -i -E "tamper|event|comm|verbose" | head
ls /run/shirudo/ 2>&1 | head; journalctl --since "-2min" --no-pager -o short-unix | grep -v -E "sshd|pam_unix|session|Started|Finished|Deactivated" | tail -15 | cut -c1-160
