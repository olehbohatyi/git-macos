#!/usr/bin/env bash
# Check a finished archive, on GitHub and by hand on a Mac.
# Usage: check.sh <git-...-macos-amd64.tar.gz> [ssh address of a repository to clone]
# Works in a new temporary folder, which macOS clears by itself, and does not touch
# your settings or repositories.
# WT=<path> names the worktrunk to try; without it the one in PATH is used.
set -euo pipefail

archive=$1
address=${2:-}
name=$(basename "$archive" .tar.gz)
version=${name#git-}
version=${version%%-*}

tmp=$(cd "$(mktemp -d)" && pwd -P)
sshd_pid=
old_keychain=
step=start
finish() {
    code=$?
    [ -z "$sshd_pid" ] || kill "$sshd_pid" 2>/dev/null || true
    [ -z "$old_keychain" ] || security default-keychain -s "$old_keychain"
    if [ $code = 0 ]; then echo "ALL CHECKS PASSED"; else echo "FAILED: $step" >&2; fi
    exit $code
}
trap finish EXIT
begin() { step=$1; echo "== $1"; }
fail() { echo "$*" >&2; exit 1; }
same() { [ "$1" = "$2" ] || fail "expected '$2', got '$1'"; }

for variable in $(env | sed -n 's/^\(GIT_[A-Z_]*\)=.*/\1/p'); do unset "$variable"; done
export GIT_CONFIG_GLOBAL=/dev/null GIT_TERMINAL_PROMPT=0
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com

begin "unpack, move, and start through a link as boy does"
mkdir -p "$tmp/first" "$tmp/moved here/pkgs/git" "$tmp/moved here/bins"
tar -xzf "$archive" -C "$tmp/first"
home="$tmp/moved here/pkgs/git/$version"
mv "$tmp/first/$name" "$home"
ln -s "../pkgs/git/$version/bin/git" "$tmp/moved here/bins/git"
export PATH="$tmp/moved here/bins:$PATH"
same "$(command -v git)" "$tmp/moved here/bins/git"
same "$(git --version)" "git version $version"
same "$(git --exec-path)" "$home/libexec/git-core"
same "$("$home/bin/git" --exec-path)" "$home/libexec/git-core"

begin "programs: only macOS libraries, made for macOS 13.0, no Perl or Python"
count=0
while IFS= read -r file; do
    case $(file -b "$file") in
    Mach-O*)
        count=$((count + 1))
        foreign=$(otool -L "$file" | tail -n +2 | awk '{print $1}' |
            grep -Ev '^(/usr/lib/|/System/Library/)' || true)
        [ -z "$foreign" ] || fail "$file uses $foreign"
        build=$(vtool -show-build "$file")
        grep -Eq '(minos|version) 13\.0$' <<<"$build" || fail "$file is not made for macOS 13.0"
        ;;
    *)
        first=$(head -1 "$file" | tr -d '\0')
        case $first in
        '#!'*perl* | '#!'*python*)
            # The sample hooks in new repositories are off.
            case $file in *.sample) ;; *) fail "$file needs Perl or Python" ;; esac
            ;;
        esac
        ;;
    esac
done < <(find "$home" -type f)
[ "$count" -ge 5 ] || fail "only $count programs found"
echo "$count programs"

begin "settings"
same "$(git config --system credential.helper)" osxkeychain
same "$(git config --system init.defaultBranch)" main
git init -q "$tmp/work"
same "$(git -C "$tmp/work" symbolic-ref --short HEAD)" main

begin "everyday work"
cd "$tmp/work"
echo one >file
git add file
git commit -qm one
echo two >>file
echo y | git add -p >/dev/null
git commit -qm two
git worktree add -q ../tree
same "$(git log --format=%s | tr '\n' ' ')" "two one "
[ -x .git/hooks/pre-commit.sample ] || fail "no templates"

begin "help"
page=$(MANPAGER=cat PAGER=cat git help status | col -b)
case $page in *"git-status - "*) ;; *) fail "no manual page" ;; esac

begin "HTTPS"
git clone -q --depth 1 https://github.com/octocat/Hello-World.git "$tmp/https"
git -C "$tmp/https" fetch -q --unshallow

begin "SSH: clone, fetch and push on this machine"
git init -q --bare "$tmp/server.git"
git push -q "$tmp/server.git" main
ssh-keygen -q -t ed25519 -N '' -f "$tmp/host_key"
ssh-keygen -q -t ed25519 -N '' -f "$tmp/user_key"
port=$((20000 + RANDOM % 20000))
cat >"$tmp/sshd_config" <<CONFIG
Port $port
ListenAddress 127.0.0.1
HostKey $tmp/host_key
AuthorizedKeysFile $tmp/user_key.pub
PidFile none
StrictModes no
UsePAM no
PasswordAuthentication no
CONFIG
/usr/sbin/sshd -D -e -f "$tmp/sshd_config" 2>"$tmp/sshd.log" &
sshd_pid=$!
sleep 2
export GIT_SSH_COMMAND="ssh -F /dev/null -i $tmp/user_key -o IdentitiesOnly=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR"
url="ssh://$(id -un)@127.0.0.1:$port$tmp/server.git"
git clone -q "$url" "$tmp/ssh" || { cat "$tmp/sshd.log" >&2; fail "cannot clone"; }
cd "$tmp/ssh"
echo three >>file
git commit -qam three
git push -q
git fetch -q
same "$(git -C "$tmp/server.git" log -1 --format=%s main)" three
unset GIT_SSH_COMMAND

begin "keychain"
if [ -n "${GITHUB_ACTIONS:-}" ]; then
    # On GitHub a keychain of its own. By hand the usual one, with a made-up
    # address, so that the default keychain of a real Mac is never switched.
    old_keychain=$(security default-keychain | tr -d '"' | sed 's/^ *//')
    security create-keychain -p test "$tmp/test.keychain-db"
    security unlock-keychain -p test "$tmp/test.keychain-db"
    security list-keychains -d user -s "$tmp/test.keychain-db" "$old_keychain"
    security default-keychain -s "$tmp/test.keychain-db"
fi
who=$'protocol=https\nhost=git-macos-check.invalid\nusername=test'
printf '%s\npassword=secret\n\n' "$who" | git credential approve
answer=$(printf '%s\n\n' "$who" | git credential fill)
printf '%s\npassword=secret\n\n' "$who" | git credential reject
case $answer in *"password=secret"*) ;; *) fail "the password was not kept" ;; esac
if printf '%s\n\n' "$who" | GIT_ASKPASS=/usr/bin/false git credential fill >/dev/null 2>&1; then
    fail "the password was not removed"
fi

begin "worktrunk"
wt=${WT:-$(command -v wt || true)}
if [ -n "$wt" ]; then
    "$wt" --version
    (cd "$tmp/work" && "$wt" list)
else
    [ -z "${GITHUB_ACTIONS:-}" ] || fail "worktrunk is missing"
    echo "skipped: not installed here"
fi

if [ -n "$address" ]; then
    begin "SSH with your own key"
    git clone -q "$address" "$tmp/own"
    git -C "$tmp/own" fetch -q
fi
