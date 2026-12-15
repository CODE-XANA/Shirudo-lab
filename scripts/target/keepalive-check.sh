systemctl list-timers --all --no-pager | grep -i shirudo
journalctl -u 'shirudo-keepalive*' -u 'shirudo-*keepalive*' --no-pager -n 8 2>/dev/null | cut -c1-200
