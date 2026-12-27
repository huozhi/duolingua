#!/bin/sh
# Exercise the installer against the actual disk image before publishing.
set -eu
image=$1
asset=$(basename "$image")
workdir=$(mktemp -d "${TMPDIR:-/tmp}/duolingua-check-XXXXXXXX")
trap 'rm -rf "$workdir"' EXIT
export HOME="$workdir"
shasum -a 256 "$image" | awk -v file="$asset" '{ print $1 "  " file }' > "$HOME/sums"

# Only replace the transport. Run the shipped script in a separate sh each time.
mkdir "$HOME/bin"
export image asset
cat > "$HOME/bin/curl" <<'STUB'
#!/bin/sh
set -eu
while [ "$1" != -o ]; do url="$1"; shift; done
case "$url" in
  */latest/download/SHA256SUMS.txt) cp "$HOME/sums" "$2" ;;
  */download/*/"$asset") cp "$image" "$2" ;;
  *) exit 2 ;;
esac
STUB
chmod +x "$HOME/bin/curl"
export PATH="$HOME/bin:$PATH"

sh install.sh
sh install.sh
echo "0000  $asset" > "$HOME/sums"
if sh install.sh; then
  echo "Installer accepted a corrupt checksum." >&2
  exit 1
fi
codesign --verify --strict "$HOME/Applications/duolingua.app"
