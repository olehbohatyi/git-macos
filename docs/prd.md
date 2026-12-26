# git-macos: Product Requirements Document

An unofficial build of Git for Intel Macs. Not affiliated with or endorsed by the Git project.

## 1. Problem

The Git that Apple ships for my Mac (macOS 13.7, Intel) is 2.39.2, and new tools need a newer one: worktrunk needs 2.43 from version 0.75.0 on. The Git project publishes only source code for macOS and sends people to Homebrew, MacPorts or Apple's tools. Homebrew has no ready-made Git 2.98.0 for Intel Macs. The other builds I looked at (2026-12-25) do not fit either:

| Build | Why not |
|---|---|
| `desktop/dugite-native` | Does not find its own parts without two environment variables, which would also affect Apple's Git; carries Git LFS and a credential manager; no keychain helper |
| `amadigan/git` | Built for macOS 14 and later; needs `GIT_EXEC_PATH`; released by hand, last in July 2026 (2.55.0) |

## 2. Goal

The latest Git as one archive that boy can install with `boy i git`. It is built on GitHub, not on my Mac. The primary user is me; anyone else is welcome to use it, without a promise of support.

## 3. Principles

- Only Git: no Perl, no Python, no programs or libraries of others inside.
- Works from any folder, with nothing to set up.
- Git's own code stays as it is, except for small patches kept as files in this repository, each with its reason. One is planned (section 7).
- No release unless every check passes.
- Apple's Git stays where it is. After `boy r git` it is used again.

## 4. Platforms

| Version | OS | Target | File name |
|---|---|---|---|
| v1 | macOS 13+ Intel | `x86_64-apple-darwin` | `macos-amd64` |
| maybe later | macOS Apple Silicon | `aarch64-apple-darwin` | `macos-arm64` |
| maybe later | others with no good ready-made Git | to be decided | |

- The workflow has a list of platforms, with one entry in v1. A platform is added only when there is a machine to test it on.
- `MACOSX_DEPLOYMENT_TARGET` is `13.0`, for the C and the Rust parts.
- The build runs on `macos-15-intel`.

## 5. Source and Authenticity

- The source is the official archive on kernel.org: `https://mirrors.edge.kernel.org/pub/software/scm/git/git-<version>.tar.xz`.
- Two checks, and either one stops the build:
  1. **Signature:** `git-<version>.tar.sign`, which signs the unpacked `.tar`, against the public key of Git's maintainer. The key is kept in this repository, after its fingerprint has been compared with an independent source.
  2. **Checksum:** the SHA-256 in `sha256sums.asc` from the same site.
- The workflow never changes the key. If the maintainer changes it, the build stops, and a new key comes in through a reviewed PR.
- The manual pages are the ready-made `git-manpages-<version>.tar.xz` from the same place, checked in the same way. Building them would need several more tools.
- GitHub tags of `git/git` only tell that a new version exists. If the archive is not on kernel.org yet, the workflow waits for the next run.

## 6. Contents

| Included | Not included |
|---|---|
| Git's own commands, `git add -p` too | Perl commands: `git send-email`, `git svn`, CVS import |
| HTTPS and SSH | `git p4` (Python) |
| `git-credential-osxkeychain` | `git subtree`, `git instaweb`, `gitweb` |
| Manual pages, for `git help <command>` | `gitk`, `git gui` |
| Completion for zsh and bash | Git LFS, a separate program |
| `etc/gitconfig` (section 8) | Translations: messages are in English |

**Libraries:** only those that are part of macOS: curl, expat, zlib, iconv and Apple's cryptography. Apple updates them, and the archive stays small. The price is no `git grep -P`, which needs PCRE2. If the system curl becomes too old for Git (2.98 needs 7.61, macOS 13.7 has 8.7.1), this decision is reopened.

**Traps on the build machine:** Git's build picks up Homebrew's libraries when it finds them, and on macOS 15 and later it looks for Homebrew's iconv by default. The build must point at the system versions, for example `CURL_CONFIG=/usr/bin/curl-config`. A check guards the result (section 11).

**Rust:** Git is built with its Rust parts, the default since 2.55. Rust can still be turned off, but Git 3.0 plans to require it. It is needed only on the build machine.

## 7. Works from Any Folder

Git is built with `RUNTIME_PREFIX`, so it finds its parts relative to its own location.

**A patch is needed for boy.** boy starts programs through a link, `~/.boy/bins/git`. On macOS Git asks the system for its path (`_NSGetExecutablePath`), and the system gives the path of the link, not of the real file. Git 2.98.0 does not follow the link (`exec-cmd.c`), so it would look for its parts in the wrong place. A small patch makes it resolve the link first, as Git already does on Linux.

- The other ways are worse: environment variables would also change Apple's Git, and a wrapper script would add one more process to every call.
- If the patch no longer applies to a new version, the build stops.

## 8. Settings

Apple's Git reads a settings file of its own, which this build does not see. The archive has a file with the same two settings, `etc/gitconfig`:

```
[credential]
	helper = osxkeychain
[init]
	defaultBranch = main
```

The user's own `~/.gitconfig` is read as usual. A change made with `git config --system` is lost with the next version; personal settings belong in `~/.gitconfig`.

## 9. Versions and Files

- Only the latest stable Git is built, starting with 2.98.0. No release candidates and no older series. Published releases are not deleted, so going back is possible.
- The version is Git's version and a build number: `2.98.0-1`. The number grows when the same Git is built again with a fix (`2.98.0-2`) and starts at 1 for each new Git.
- The tag is `v2.98.0-1`. boy updates when the version differs from the installed one, so a new build number is enough.
- A published release is never changed; a fix is a new build number.

Files of a release:

| File | What it is |
|---|---|
| `git-2.98.0-1-macos-amd64.tar.gz` | The build, in one folder of the same name |
| `git-2.98.0.tar.xz` | The source it was built from |
| `SHA256SUMS` | Checksums of all files |

In the archive: `bin/`, `libexec/`, `share/`, `etc/gitconfig` and Git's license.

## 10. Automation

1. Once a day a short job on Linux looks for a new stable tag of `git/git`.
2. If there is a release for it, the job ends.
3. If not, the build job downloads, checks, patches, builds and tests.
4. When every check has passed, it publishes the release, without a manual step. The user still decides when to update, with `boy u`.
5. If anything fails, nothing is published and GitHub sends an email. The next day it tries again.

- A build can also be started by hand, to publish the next build number.
- A security release takes the same path; the daily check is there for it.
- A change to the build in a PR runs the build and the tests, without a release.
- GitHub turns off scheduled workflows in a public repository after 60 days without activity, and does not say what counts as activity. So the daily job turns its own workflow on again. Whether that is enough is seen only after 60 quiet days.

## 11. Tests

**Git's own test suite**, in full. In one piece it took 47 minutes, so five machines share it. Tests for parts that are not included skip themselves.

**Our checks**, on the finished archive, unpacked:

- It works after the folder is moved, and through a relative link in a folder named `bins`, as boy starts it.
- HTTPS: clone and fetch a public repository from GitHub.
- SSH: clone, fetch and push with a temporary repository and a temporary key on the build machine.
- Keychain: store a password in a temporary keychain and read it back.
- Both settings of `etc/gitconfig` are in effect.
- `git help` finds the manual pages.
- Every program inside uses only libraries from `/usr/lib` and `/System`.
- Every program inside is marked for macOS 13.0.
- worktrunk works with it.

**On my Mac:** GitHub has no Intel machine with macOS 13; the oldest is macOS 15. So the first build is tried by hand on macOS 13.7 with one script, which runs the same checks, and SSH with my own key. Later versions rely on the checks above. The remaining risk is a version that passes on GitHub and fails on macOS 13; then the previous release and Apple's Git are still there.

**Signing:** the files are not signed with an Apple Developer ID and not notarized. boy downloads without the quarantine flag, and an unsigned program built on this Mac runs. That a downloaded build runs too is part of the first check on my Mac.

## 12. Repository and Privacy

- The repository is `olehbohatyi/git-macos`, private for now.
- It becomes public after the first build has passed on GitHub and on my Mac, and only with my yes. boy cannot install from a private repository: it downloads by direct link, without a token.
- Before that:
  - no personal data or secrets in the files, the history and the workflow logs;
  - Git's license, GPL-2.0, in the repository (`patches/COPYING`) and in the archive, and the source in every release; the patches are under it too;
  - the build scripts under the MIT license, as in boy;
  - the README says that the build is unofficial, as Git's trademark policy requires no confusion with the Git project.
- **Cost while private:** a macOS minute costs $0.062, taken from the monthly allowance of the account: $12 on GitHub Free (about 190 macOS minutes), $18 on Pro. Standard machines are free for public repositories. So builds are started by hand while the repository is private, and the daily check is turned on when it becomes public.

## 13. boy

A separate piece of work in the boy repository, after the first public release: `defs/git.toml`, with the repository, the file name and `SHA256SUMS`. It also decides which commands to link and how to connect the completion files.

**Without boy:** `install.sh` in this repository asks where to install (`~/.git-macos` by default, the folder in use on an update, `$GIT_MACOS_HOME` without a question), downloads the latest release by direct link, checks its SHA-256, unpacks it there and makes the link `git` to it. Then it offers to add Git to `PATH` in the startup file of the shell it was started from, zsh or bash; for any other shell, or without a yes, it only prints the line. It first checks that this is an Intel Mac with macOS 13 or later, and otherwise stops before it downloads or changes anything.

## 14. Risks

- **Intel machines on GitHub:** GitHub promised them until August 2027 in one place and until fall 2027 in another. A newer `macos-26-intel` is listed too, without an end date. After that, the Intel build may have to be made on an Apple Silicon machine, which `amadigan/git` already does, but how to run the tests there would have to be solved.
- **macOS 13** may stop getting updates, and its curl with it.
- **Git 3.0** requires Rust and changes defaults. 2.98 is described as one of the last releases before it.

## 15. Out of Scope for Version 1

Apple Silicon, Linux, a `.pkg` installer, an Apple signature and notarization, everything in the right column of section 6, older Git series, changes to Git itself beyond section 7.

## 16. Definition of Done for Version 1

- `v2.98.0-1`, or the latest Git at that time, is published by the workflow with every check passed.
- The script on my Mac has passed.
- The repository is public and meets section 12.
- The daily check is on.

`boy i git` comes right after, as section 13 says.

## 17. Open Questions

None.

## 18. Workflow

Conventional Commits. Changes go through a branch and a PR; I merge.
