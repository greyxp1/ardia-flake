#!/usr/bin/env bash
# Usage: ./update.sh stable|nightly [version]
set -euo pipefail
cd "$(dirname "$0")"

if [[ $# -lt 1 || $# -gt 2 || ($1 != stable && $1 != nightly) ]]; then
  echo "Usage: $0 stable|nightly [version]" >&2
  exit 1
fi

repo=repos/ardia-browser/ardia

latest() {
  local tag page
  case $1 in
    stable) tag=$(gh api "$repo/releases/latest" --jq '.tag_name // empty') || return ;;
    nightly)
      # Engine builds fill the release list, so search past the first page.
      for page in {1..10}; do
        tag=$(gh api "$repo/releases?per_page=100&page=$page" --jq '[.[] | select(.tag_name | test("^v[0-9.]+-nightly\\.[0-9]+$"))][0].tag_name // empty') || return
        [[ -n $tag ]] && break
      done
      ;;
  esac
  [[ -n $tag ]] || { echo "Could not resolve the $1 version" >&2; exit 1; }
  echo "${tag#v}"
}

channel=$1
file=sources/$channel.nix
version=${2:-$(latest "$channel")}
version=${version#v}
[[ $version =~ ^[0-9][A-Za-z0-9.+-]*$ ]] || { echo "Invalid version: $version" >&2; exit 1; }
if [[ $version == "$(sed -n 's/^  version = "\(.*\)";/\1/p' "$file")" ]]; then
  echo "$channel is already $version"
  exit 0
fi

release=$(gh api "$repo/releases/tags/v$version")
hashes=
for arch in x64 arm64; do
  # Not every release has every architecture, so the flake only packages the ones listed here.
  asset=$(jq -c --arg name "Ardia-$version-linux-$arch.tar.xz" '.assets[] | select(.name == $name)' <<< "$release")
  [[ -n $asset ]] || continue
  digest=$(jq -r '.digest // ""' <<< "$asset")
  if [[ $digest == sha256:* ]]; then
    hash=$(nix hash convert --hash-algo sha256 --to sri "${digest#sha256:}")
  else
    hash=$(nix store prefetch-file --json "$(jq -r .browser_download_url <<< "$asset")" | jq -er .hash)
  fi
  hashes+="    $arch = \"$hash\";"$'\n'
done
[[ -n $hashes ]] || { echo "$version has no Linux tarballs" >&2; exit 1; }

printf '{\n  version = "%s";\n  hashes = {\n%s  };\n}\n' "$version" "$hashes" > "$file"
echo "Updated $channel to $version"
