#!/bin/sh
# /usr/local/bin/docker du lab : Podman a la place de Docker.
# Ferme le descripteur 9 avant d'appeler podman : testing/vm/stack.sh y tient un flock, et les
# processus de conteneur de podman (conmon, slirp4netns) en heriteraient et garderaient le verrou
# indefiniment (avec Docker, c'est le demon qui lance les conteneurs, donc pas d'heritage).
exec 9>&-
exec /usr/bin/podman "$@"
