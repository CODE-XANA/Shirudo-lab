for c in uname cat ls id head env; do printf '%-6s -> %s\n' $c "$(readlink -f $(command -v $c))"; done
