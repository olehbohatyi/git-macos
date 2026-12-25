#!/usr/bin/env bash
# Build Git and pack it.
# Usage: build.sh <version> <build number> <folder with the source> <new work folder>
# Leaves in the work folder: git-<version>/ (the build tree, for Git's own tests)
# and git-<version>-<build>-macos-amd64.tar.gz.
set -euo pipefail

version=$1
number=$2
source=$(cd "$3" && pwd)
mkdir "$4" # an old work folder is an error, so nothing old gets into the archive
work=$(cd "$4" && pwd)
root=$(cd "$(dirname "$0")/.." && pwd)
name=git-$version-$number-macos-amd64

[ "$(uname -m)" = x86_64 ] || { echo "this build is for Intel" >&2; exit 1; }
export MACOSX_DEPLOYMENT_TARGET=13.0

cd "$work"
tar -xJf "$source/git-$version.tar.xz"
cd "git-$version"
for patch in "$root"/patches/*.patch; do
    echo "patch: ${patch##*/}"
    patch -p1 --fuzz=0 <"$patch"
done

# config.mak is read after Git's own settings for macOS, so it has the last word.
cat >config.mak <<'MAK'
# Not a real folder on purpose: Git finds its own at run time.
prefix = /opt/git-macos
RUNTIME_PREFIX = YesPlease
INSTALL_SYMLINKS = YesPlease
INSTALL_STRIP = -s

# Only what is part of macOS.
NO_HOMEBREW = YesPlease
NO_FINK = YesPlease
NO_DARWIN_PORTS = YesPlease
CURL_CONFIG = /usr/bin/curl-config

NO_PERL = YesPlease
NO_PYTHON = YesPlease
NO_TCLTK = YesPlease
NO_GETTEXT = YesPlease
NO_BASH_COMPLETION = YesPlease

# A function newer than macOS 13 is an error here, not a crash there.
CFLAGS = -O2 -Wall -Werror=unguarded-availability -Werror=unguarded-availability-new
MAK

make -j"$(sysctl -n hw.ncpu)" all
make DESTDIR="$work/install" install install-git-credential-osxkeychain

dest=$work/pack/$name
mkdir "$work/pack"
mv "$work/install/opt/git-macos" "$dest"

# With NO_PERL and NO_PYTHON Git installs stubs that only say "built without".
grep -rlI 'was built without support for' "$dest/bin" "$dest/libexec" | while IFS= read -r stub; do
    echo "not included: ${stub##*/}"
    unlink "$stub"
done

mkdir -p "$dest/etc" "$dest/share/man"
cp "$root/etc/gitconfig" "$dest/etc/gitconfig"
cp COPYING "$dest/COPYING"
cp contrib/completion/git-completion.bash contrib/completion/git-completion.zsh \
    contrib/completion/git-prompt.sh "$dest/share/git-core/"
tar -xJf "$source/git-manpages-$version.tar.xz" -C "$dest/share/man"

tar -C "$work/pack" -czf "$work/$name.tar.gz" "$name"
du -sh "$dest" "$work/$name.tar.gz"
