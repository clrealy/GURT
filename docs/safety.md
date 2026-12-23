title: Safe by default
desc: What gurt checks before something lands on your computer, what it refuses, and what it can't promise.
button: get GURT | /#get
row: Signatures get checked, build scripts get a sus check before anything runs, btrfs systems get a snapshot before big upgrades.
more: trust and safety

gurt installs software from a lot of places, and not all of them deserve the same trust. This is what it checks by itself, without you turning anything on.

## Before it installs

- **Checksums.** Every package from a repo is checked against that repo's list. A download that doesn't match is thrown away.
- **Signatures.** A package that was changed after it was signed won't install. One signed by a key you don't know gets a warning.
- **Your files.** gurt refuses to write over any file it didn't put there itself, so a package can't replace part of your distro.
- **Your system.** Kernels, bootloaders, the C library and other core parts are never taken from another distro.

Every file gurt installs is written down, so `gurt remove` takes out exactly what went in.

## The sus check

Anyone can upload to the AUR, and a build script can do anything you can. So before gurt builds one, it reads the script and looks for things that shouldn't be in there:

```term
$ gurt sus ./evil
==> sus check on ./evil: 1 red flag(s), 2 yellow flag(s)
   red     downloads a script and runs it right away (curl | sh)  (PKGBUILD:8)
   yellow  makes files writable by everyone (chmod 777)  (PKGBUILD:11)
   yellow  downloads over plain http (anyone in between could swap the file)  (PKGBUILD:5)
  -> gurt won't build it without asking you first (or --force with -y)
```

**Red flags** are things like running code it just downloaded, hidden base64 code, deleting your home folder, opening a remote shell, or touching sudo, SSH or scheduled tasks. gurt stops and asks you again, and if you ran it with `-y` it doesn't build at all.

**Yellow flags** are bad habits: sudo in a build, `chmod 777`, plain http, downloads without a checksum. You see them, and it carries on.

It runs by itself for the AUR and for any git repo. To look without installing: `gurt sus aur/some-package`.

You also get to read the script itself before it's built, and the build never runs as root.

## Snapshots

If your system is on btrfs, gurt takes a snapshot before a system upgrade, with snapper or timeshift if you use one of those, by itself if you don't. If the upgrade goes wrong, you have a way back. `gurt snapshots` lists them.

For a single app that broke, there's [undo and rollback](/docs/oops/).

## How far to trust a source

Every package in the app has a label with its source, colored by how much there is to go on. Hover it for the reason.

| how much | what that means | for example |
|---|---|---|
| plenty | signed, or somebody reviewed it | your distro, Flathub, a maker's own repo |
| enough | the download is pinned to a checksum, or built from the project's source | most of Main GURT |
| not much | anyone can upload | the AUR, a random git repo |

## Check something yourself

```sh
gurt verify app.rpm          # who signed it, and do you trust them?
gurt key import friend.asc   # trust somebody's key
gurt info aur/yay            # what it is and where it comes from
```

## What it can't do

The sus check looks for known tricks. It can't tell you a program is good, only that its build script isn't obviously bad. And once an app is installed it can do what any app can, so the AUR's oldest advice still counts: read it before you build it.
