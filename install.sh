#!/bin/sh
# Install Git: curl -fsSL https://github.com/olehbohatyi/git-macos/raw/main/install.sh | sh
#
# For now only for Macs with an Intel processor, macOS 13 or later. On any other computer
# it stops before it downloads or changes anything.
#
# Asks where to install, ~/.git-macos if you just press Enter, downloads the latest release
# by direct link, checks it against SHA256SUMS and unpacks it there. Then it offers to add
# one line to the startup file of zsh or bash; the file is changed only when you answer yes.
# Run it again to update. $GIT_MACOS_HOME names the folder without a question.

set -eu

repo="olehbohatyi/git-macos"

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

# Print a question and the answer to it. The script itself is usually on stdin (curl | sh),
# so ask on the terminal. Fails when there is no terminal or no answer.
# Both redirects run in subshells: a failed redirect on a builtin would end this shell.
ask() {
    (: </dev/tty) 2>/dev/null || return 1
    printf '%s ' "$1" >&2
    (IFS= read -r reply </dev/tty && printf '%s' "$reply") 2>/dev/null
}

# Is this the link to a version that this script made?
our_link() {
    [ -L "$1" ] || return 1
    case "$(readlink "$1")" in git-*-macos-amd64) ;; *) return 1 ;; esac
}

# Set `home`: where to install.
choose_home() {
    if [ -n "${GIT_MACOS_HOME:-}" ]; then
        home=$GIT_MACOS_HOME
    else
        home="$HOME/.git-macos"
        # An update: offer the folder of the Git that is in use.
        used=$(command -v git || true)
        case "$used" in
            /*/git/bin/git) if our_link "${used%/bin/git}"; then home=${used%/git/bin/git}; fi ;;
        esac
        if answer=$(ask "where to install Git? [$(short "$home")]") && [ -n "$answer" ]; then
            home=$answer
        fi
    fi

    # The shell does not expand an answer, so do it here.
    # shellcheck disable=SC2088
    case "$home" in
        "~") home=$HOME ;;
        "~/"*) home="$HOME/${home#"~/"}" ;;
        .) home=$PWD ;;
        ./*) home="$PWD/${home#./}" ;;
        /*) ;;
        *) home="$PWD/$home" ;;
    esac
    while [ "$home" != "${home%/}" ]; do home=${home%/}; done

    # These would break PATH or the line in the startup file.
    case "$home" in
        "") fail "cannot install into /; choose another folder" ;;
        *[:\"\$\`\\]*) fail "the folder name must not have : \" \$ \` or \\ in it: $home" ;;
    esac
    [ ! -e "$home" ] || [ -d "$home" ] || fail "$home is not a folder"
    if [ -e "$home/git" ] || [ -L "$home/git" ]; then
        our_link "$home/git" || fail "$home already has something else named git; choose another folder"
    fi
}

# A path in the home folder, short for reading.
short() {
    # shellcheck disable=SC2088 # the tilde is only shown
    case "$1" in
        "$HOME"/*) printf '~/%s' "${1#"$HOME"/}" ;;
        *) printf '%s' "$1" ;;
    esac
}

# Offer to add Git to PATH in the startup file of the shell this script was started from.
# Only zsh and bash; for any other shell the line is printed.
offer_path() {
    case ":$PATH:" in
        *":$home/git/bin:"*) return ;;
    esac
    case "$home" in
        "$HOME"/*) line="export PATH=\"\$HOME/${home#"$HOME"/}/git/bin:\$PATH\"" ;;
        *) line="export PATH=\"$home/git/bin:\$PATH\"" ;;
    esac

    shell=$(ps -o comm= -p "$PPID" 2>/dev/null || true)
    shell=${shell##*/}
    rc=""
    case "${shell#-}" in
        zsh) rc="${ZDOTDIR:-$HOME}/.zshrc" ;;
        bash)
            # bash reads only the first of these, so a new one could hide an old one.
            for rc in "$HOME/.bash_profile" "$HOME/.bash_login" "$HOME/.profile" ""; do
                [ -z "$rc" ] || [ ! -f "$rc" ] || break
            done
            rc=${rc:-$HOME/.bash_profile}
            ;;
    esac

    if [ -n "$rc" ]; then
        if [ -f "$rc" ] && grep -qxF "$line" "$rc"; then
            say "$(short "$rc") already has it in PATH; open a new terminal to use it"
            return
        fi
        if answer=$(ask "add Git to PATH in $(short "$rc")? [Y/n]"); then
            case "$answer" in
                "" | y | Y | yes | Yes | YES)
                    printf '\n# git-macos\n%s\n' "$line" >>"$rc" || fail "cannot write to $rc"
                    say "added to $(short "$rc"); open a new terminal to use it"
                    return
                    ;;
            esac
        fi
    fi
    say "to use it, add this line to the startup file of your shell:"
    say "  $line"
}

# Everything is in functions, so that a script cut off while downloading does nothing.
main() {
    for tool in curl tar shasum awk; do
        command -v "$tool" >/dev/null 2>&1 || fail "\`$tool\` is needed but not found"
    done
    check_computer
    choose_home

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

    mkdir -p "$home" || fail "cannot make the folder $home"
    tar -xzf "$tmp/$file" -C "$home" || fail "cannot unpack $file into $home"
    rm -f "$tmp/$file" "$tmp/SHA256SUMS"

    # Switch to the new version only after it has started once.
    "$home/$name/bin/git" --version >/dev/null 2>&1 || fail "$home/$name/bin/git does not run"
    ln -sfn "$name" "$home/git" || fail "cannot make the link $home/git"
    say "installed Git $version in $(short "$home")"

    offer_path
}

main "$@"
