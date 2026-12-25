#!/usr/bin/env bash
# Choose what to build. Prints `version=`, `number=` and `needed=` for GITHUB_OUTPUT.
# Usage: version.sh <schedule|manual> [version]    Needs: git, curl, gh (GH_REPO, GH_TOKEN)
# On schedule only a Git without a release is needed. By hand the next build number
# of the version is made, for a fix of the build itself.
set -euo pipefail

how=$1
version=${2:-}
if [ -z "$version" ]; then
    version=$(git ls-remote --tags --refs https://github.com/git/git 'v*' |
        sed -nE 's#.*refs/tags/v([0-9]+(\.[0-9]+)+)$#\1#p' | sort -V | tail -1)
fi
[[ $version =~ ^[0-9]+(\.[0-9]+)+$ ]] || { echo "bad version: '$version'" >&2; exit 1; }

tags=$(gh api --paginate "repos/$GH_REPO/releases" --jq '.[].tag_name')
last=$(sed -nE "s/^v${version//./\\.}-([0-9]+)$/\1/p" <<<"$tags" | sort -n | tail -1)
needed=true
if [ "$how" = schedule ]; then
    if [ -n "$last" ]; then
        echo "v$version-$last is already released" >&2
        needed=false
    elif ! curl -fsSI --retry 3 -o /dev/null \
        "https://mirrors.edge.kernel.org/pub/software/scm/git/git-$version.tar.xz"; then
        echo "::warning::Git $version is not on kernel.org yet, trying again tomorrow" >&2
        needed=false
    fi
fi
echo "version=$version"
echo "number=$((${last:-0} + 1))"
echo "needed=$needed"
