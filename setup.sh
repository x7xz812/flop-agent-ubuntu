#!/usr/bin/env bash
set -euo pipefail

if [[ $(uname -s) != Linux || $(uname -m) != x86_64 ]]; then
  printf '%s\n' 'This installer targets Linux x86_64.' >&2
  exit 1
fi

install_dir="$HOME/.local/opt/flop-testnet-agent"
node_version=v24.22.3
node_dist="node-$node_version-linux-x64"
node_dir="$install_dir/$node_dist"
node_sha256=4f2b175a6d53a5c617a80dba2676238a0688cef28c6da4eba35c7d844e66fcfb
cli_version=0.10.4
cli_dir="$install_dir/cli-$cli_version"

mkdir -p "$install_dir"
if [[ ! -x "$node_dir/bin/node" ]]; then
  staging=$(mktemp -d "$install_dir/.node.XXXXXXXX")
  trap 'rm -rf -- "$staging"' EXIT
  archive="$staging/$node_dist.tar.xz"
  curl --proto '=https' --fail --silent --show-error --location --retry 2 \
    --connect-timeout 10 --max-time 90 "https://nodejs.org/dist/$node_version/$node_dist.tar.xz" \
    --output "$archive"
  printf '%s  %s\n' "$node_sha256" "$archive" | sha256sum --check --status
  tar -xJf "$archive" -C "$staging"
  mv -T -- "$staging/$node_dist" "$node_dir"
fi

export PATH="$node_dir/bin:$PATH"
test "$(node --version)" = "$node_version"
npm install --prefix "$cli_dir" --registry https://registry.npmjs.org \
  --ignore-scripts --no-audit --no-fund --save-exact "@flop-labs/cli@$cli_version"

cat > "$install_dir/flop" <<'LAUNCHER'
#!/bin/sh
install_dir="$HOME/.local/opt/flop-testnet-agent"
exec "$install_dir/node-v24.22.3-linux-x64/bin/node" "$install_dir/cli-0.10.4/node_modules/@flop-labs/cli/dist/cli.js" "$@"
LAUNCHER
chmod 755 "$install_dir/flop"
test "$("$install_dir/flop" --version)" = "$cli_version"
printf 'FLOP CLI %s is installed at %s\n' "$cli_version" "$install_dir/flop"
