#!/usr/bin/env bash
# Download the official source of a Git version and check that it is genuine.
# Usage: source.sh <version> <folder>      Needs: curl, gpg, xz, sha256sum (Linux)
set -euo pipefail

version=$1
out=$2
site=https://mirrors.edge.kernel.org/pub/software/scm/git
root=$(cd "$(dirname "$0")/.." && pwd)

# The key of Git's maintainer. Compared on 2026-12-25 in three places: the tag
# junio-gpg-pub of git/git, kernel.org's pgpkeys repository, keyserver.ubuntu.com.
fingerprint=96E07AF25771955980DAD10020D04E5A713660A7

mkdir -p "$out"
cd "$out"
GNUPGHOME=$(mktemp -d)
export GNUPGHOME
gpg --batch --quiet --import "$root/keys/git-maintainer.asc"

curl -fsSL --retry 3 -o "$GNUPGHOME/sums" "$site/sha256sums.asc"
for name in "git-$version" "git-manpages-$version"; do
    curl -fsSL --retry 3 -o "$name.tar.xz" "$site/$name.tar.xz"
    curl -fsSL --retry 3 -o "$GNUPGHOME/$name.sign" "$site/$name.tar.sign"

    # A missing line must not pass.
    line=$(grep -E "^[0-9a-f]{64}  $name\.tar\.xz$" "$GNUPGHOME/sums")
    echo "$line" | sha256sum --check --strict

    # The signature is of the unpacked .tar. The last field of VALIDSIG is the
    # fingerprint of the primary key.
    status=$(xz -dc "$name.tar.xz" | gpg --batch --status-fd 1 --verify "$GNUPGHOME/$name.sign" -)
    grep -q '^\[GNUPG:\] GOODSIG ' <<<"$status"
    grep -Eq "^\[GNUPG:\] VALIDSIG .* $fingerprint$" <<<"$status"
    echo "$name: the signature is good"
done
