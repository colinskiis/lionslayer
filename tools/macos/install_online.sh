#!/bin/sh
# Assemble an offline-capable universal runtime. Fetch pinned upstream archives
# only at build time. No npm, Node or Cloudflare installation on players' Macs.
set -eu
cd "$(dirname "$0")/../.."
app=${1:?Specify the staged Lion Slayer.app}
bin="$app/Contents/MacOS"
dest="$app/Contents/Resources/Online"
cache="$PWD/build/online-tools"
mkdir -p "$bin" "$dest" "$cache"
temp=$(mktemp -d)
trap 'rm -r "$temp"' EXIT

fetch() {
    if [ ! -f "$cache/$1" ]; then
        curl --proto '=https' --proto-redir '=https' -fsSL --retry 3 "$3" -o "$temp/download"
        mv "$temp/download" "$cache/$1"
    fi
    echo "$2  $1" | (cd "$cache" && shasum -a 256 -c -)
}
node=https://nodejs.org/dist/v22.24.0
cloud=https://github.com/cloudflare/cloudflared/releases/download/2026.12.2
fetch node-v22.24.0-darwin-arm64.tar.gz 3c50870c74752340f1413be9b5005f1b1d71dbbe8e1a890a9425568614a75b5b "$node/node-v22.24.0-darwin-arm64.tar.gz"
fetch node-v22.24.0-darwin-x64.tar.gz c31d8e8e0312aa534472f9bbc08745cc00df11ec32038a29a52c34a486478741 "$node/node-v22.24.0-darwin-x64.tar.gz"
fetch cloudflared-darwin-arm64.tgz 9a01239dc2fbdb1af4b7ea7230db612069ae2e6a2ca4466ee70e18b04b7156e3 "$cloud/cloudflared-darwin-arm64.tgz"
fetch cloudflared-darwin-amd64.tgz f64432dc7b116f78f70853900cc2bb2fd8bc2d9b38acd704b23dcdce2cacfa97 "$cloud/cloudflared-darwin-amd64.tgz"
fetch cloudflared-LICENSE 58d1e17ffe5109a7ae296caafcadfdbe6a7d176f0bc4ab01e12a689b0499d8bd https://raw.githubusercontent.com/cloudflare/cloudflared/2026.12.2/LICENSE
cp "$cache/cloudflared-LICENSE" "$dest/"
for cpu in arm64 x64; do
    name=node-v22.24.0-darwin-$cpu
    tar -xzf "$cache/$name.tar.gz" -C "$temp" "$name/bin/node" "$name/LICENSE"
    cp "$temp/$name/bin/node" "$temp/node-$cpu"
    cp "$temp/$name/LICENSE" "$dest/node-LICENSE"
    arch=$cpu
    if [ "$arch" = x64 ]; then arch=amd64; fi
    tar -xzf "$cache/cloudflared-darwin-$arch.tgz" -C "$temp" cloudflared
    mv "$temp/cloudflared" "$temp/tunnel-$cpu"
done
for tool in node tunnel; do
    out="$bin/Lion-$tool"
    lipo -create "$temp/$tool-arm64" "$temp/$tool-x64" -output "$out"
    chmod 755 "$out"
    codesign --force --sign - --timestamp=none "$out"
    for arch in arm64 x86_64; do lipo -archs "$out" | grep -qw "$arch"; done
done
cp relay/package*.json relay/server.mjs relay/host.mjs "$dest/"
(cd "$dest" && npm ci --omit=dev --ignore-scripts --no-audit --no-fund)
"$bin/Lion-node" --version
"$bin/Lion-tunnel" version
