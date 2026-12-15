#!/bin/bash
# Lab Shirudo : xtop, console terminal du backend (noeuds, shields, SBOM). q pour quitter.
. ~/shirudo-env.sh >/dev/null
exec make -s xtop
