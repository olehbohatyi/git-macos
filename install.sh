#!/bin/sh
# Install Git: curl -fsSL https://github.com/olehbohatyi/git-macos/raw/main/install.sh | sh
#
# For now only for Macs with an Intel processor, macOS 13 or later. On any other computer
# it stops before it downloads or changes anything.
#
# Downloads the latest release by direct link, checks it against SHA256SUMS and unpacks it
# into ~/.git-macos, or $GIT_MACOS_HOME. Run it again to update. It changes nothing else:
# the line for your shell startup file is only printed. To remove Git, delete that folder.

set -eu

repo="olehbohatyi/git-macos"
home="${GIT_MACOS_HOME:-$HOME/.git-macos}"

say() { printf '%s\n' "$*" >&2; }
fail() {
    say "git-macos install: $*"
    exit 1
}

# There is one build, so the only question is whether this computer can run it.
check_computer() {
    [ "$(uname -s)" = Darwin ] || fail "this is $(uname -s); for now there is a build only for Intel Macs"
    # A shell running under Rosetta reports x86_64 on Apple Silicon.
    if [ "$(uname -m)" != x86_64 ] || [ "$(sysctl -n sysctl.proc_translated 2>/dev/null || echo 0)" = 1 ]; then
        fail "this is not an Intel Mac; for now there is a build only for Intel Macs"
    fi
    macos=$(sw_vers -productVersion)
    [ "${macos%%.*}" -ge 13 ] || fail "this is macOS $macos; macOS 13 or later is needed"
}

# Everything is in a function, so that a script cut off while downloading does nothing.
main() {
    for tool in curl tar shasum awk; do
        command -v "$tool" >/dev/null 2>&1 || fail "\`$tool\` is needed but not found"
    done

    check_computer

    # The latest tag, from the redirect of releases/latest.
    url=$(curl -fsS -o /dev/null -w '%{redirect_url}' "https://github.com/$repo/releases/latest") ||
        fail "cannot reach github.com; check the network"
    tag=${url##*/tag/}
    [ -n "$url" ] && [ "$tag" != "$url" ] || fail "no release found at github.com/$repo/releases"
    version=${tag#v}
    name="git-$version-macos-amd64"
    file="$name.tar.gz"
    base="https://github.com/$repo/releases/download/$tag"

    tmp=$(mktemp -d) || fail "cannot make a temporary folder"
    say "downloading Git $version"
    curl -fsSL -o "$tmp/$file" "$base/$file" || fail "cannot download $base/$file"
    curl -fsSL -o "$tmp/SHA256SUMS" "$base/SHA256SUMS" || fail "cannot download $base/SHA256SUMS"
    (cd "$tmp" && awk -v f="$file" '$2 == f' SHA256SUMS | grep . | shasum -a 256 -c -s) ||
        fail "checksum of $file does not match SHA256SUMS; try again later"

    mkdir -p "$home"
    tar -xzf "$tmp/$file" -C "$home" || fail "cannot unpack $file"
    rm -f "$tmp/$file" "$tmp/SHA256SUMS"

    # Switch to the new version only after it has started once.
    "$home/$name/bin/git" --version >/dev/null 2>&1 ||
        fail "$home/$name/bin/git does not run"
    ln -sfn "$name" "$home/git" || fail "cannot make the link $home/git"
    say "installed Git $version in $home"

    case ":$PATH:" in
        *":$home/git/bin:"*) ;;
        *)
            case "$home" in
                "$HOME"/*) where="\$HOME/${home#"$HOME"/}" ;;
                *) where="$home" ;;
            esac
            say "to use it, add this line to your shell startup file (~/.zshrc for zsh):"
            say "  export PATH=\"$where/git/bin:\$PATH\""
            ;;
    esac
}

main "$@"
