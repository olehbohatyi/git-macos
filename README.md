# git-macos

[![build](https://github.com/olehbohatyi/git-macos/actions/workflows/release.yml/badge.svg?branch=main)](https://github.com/olehbohatyi/git-macos/actions/workflows/release.yml)
[![release](https://img.shields.io/github/v/release/olehbohatyi/git-macos)](https://github.com/olehbohatyi/git-macos/releases/latest)
[![platform](https://img.shields.io/badge/platform-macOS%2013%2B%20Intel-lightgrey?logo=apple)](#install)

The latest [Git](https://git-scm.com) for macOS as a standalone program: one archive, ready to run, no Homebrew, nothing to compile.

**For now it is only for Macs with an Intel processor.** Other platforms may come later.

This is an unofficial build. It is not affiliated with or endorsed by the Git project.

I made it for myself: the Git from Apple on my Mac is old, and the Git project publishes only source code for macOS. You are welcome to use it too.

## Install

It needs macOS 13 or later and an Intel processor.

With [boy](https://github.com/olehbohatyi/boy):

```sh
boy i git
```

Without boy, with a script:

```sh
curl -fsSL https://github.com/olehbohatyi/git-macos/raw/main/install.sh | sh
```

The [script](install.sh) installs only on an Intel Mac with macOS 13 or later; on any other computer it stops and changes nothing. It asks two questions:

```
where to install Git? [~/.git-macos]
add Git to PATH in ~/.zshrc? [Y/n]
```

Press Enter to accept, or type another folder; `.` is the current one. The second question is for zsh and bash, whichever you start the script from. In any other shell it prints the line for you to add.

The download is checked against its SHA-256. Run the script again to update. To remove this Git, delete its folder and the line in your startup file.

By hand: take the link of the `macos-amd64` file from the [latest release](https://github.com/olehbohatyi/git-macos/releases/latest), then

```sh
curl -fLO <link>
tar -xzf git-*-macos-amd64.tar.gz
./git-*-macos-amd64/bin/git --version
```

Put the folder anywhere you like and add its `bin` to your `PATH`. The checksums are in `SHA256SUMS` of the release.

The files are not signed with an Apple certificate. If you download by hand, use `curl` as above: macOS may refuse to run unsigned programs that came through a browser.

The Git from Apple stays where it is, as `/usr/bin/git`.

## What is inside

- Git with HTTPS and SSH, the manual pages for `git help`, and completion for zsh and bash in `share/git-core`.
- Passwords are kept in the macOS keychain, and new repositories start with the branch `main`, as with the Git from Apple. Your own `~/.gitconfig` works as before.
- Only the libraries that are part of macOS are used.

Not inside: `git send-email`, `git svn`, `git p4`, `git subtree`, `git instaweb`, `gitk`, `git gui`, Git LFS, translations, and `git grep -P`.

## Versions

`2.98.0-1` is Git 2.98.0, first build. If something in the build itself has to be fixed, the next one is `2.98.0-2`.

GitHub looks for a new Git every day. It builds and publishes it by itself, but only if every check passes.

## Can I trust it

- The source is the official archive from kernel.org. The build stops if the signature of Git's maintainer or the checksum is wrong.
- Everything happens in the open on GitHub Actions: the [scripts](scripts), the [workflows](.github/workflows) and the logs are here.
- Git's own code has one small change, which lets Git start through a link: [patches](patches).
- Before a release Git's own tests are run, and then the [checks](scripts/check.sh) of the finished archive.

The plan and the reasons behind it are in [docs/prd.md](docs/prd.md).

## License

Git is under the [GPL-2.0](patches/COPYING), and so are the changes in `patches`. The source of Git is attached to every release. The scripts of this repository are under the [MIT license](LICENSE).

Git and the Git logo are either registered trademarks or trademarks of Software Freedom Conservancy, Inc., corporate home of the Git Project, in the United States and/or other countries.
