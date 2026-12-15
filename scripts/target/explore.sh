cd /workspace/shirudo/build/lab
file app-sandbox-1.0.0.bee
mkdir -p /tmp/bee && cd /tmp/bee && (tar -xf /workspace/shirudo/build/lab/app-sandbox-1.0.0.bee 2>&1 || true); find /tmp/bee -type f | head -20
