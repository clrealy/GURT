title: Pond
desc: A folder with a little Linux in it, so an app from another distro gets that distro's own libraries and still uses your files, screen and GPU.
button: get GURT | /#get
row: A Fedora app on NixOS, an Arch app on Debian: each distro's apps get that distro's own libraries in a Pond, a folder of its Linux, and use your files, screen, sound and GPU like any other app. Not a VM.
more: how a Pond works

Most apps from another distro run fine on yours: [gurt matches up the libraries](/docs/sources/#how-a-fedora-app-works-on-debian) and that's that. Some don't. Maybe your C library is older than the one the app was built with, or two apps want different versions of the same thing, or you're on NixOS, where other distros' programs don't start at all.

A Pond fixes that by not mixing anything.

## What it is

A Pond is a folder, `/var/lib/pond/dnf` for Fedora, with a small Fedora in it: just the libraries and commands your apps need, from Fedora's own servers. An app in the Pond sees Fedora's system files. Everything else it sees is yours.

| from the Pond | from your computer |
|---|---|
| the C library and every other library | your home folder and your disks |
| the shell and basic commands | your screen, sound and GPU |
| the distro's own settings files | the network, your fonts, your language |

So a Fedora app in a Pond opens your files, plays sound and draws on your screen, and shows up in your app menu like everything else.

**It isn't a VM.** There's no second kernel and nothing to boot. The app is a normal program on your computer that sees a different `/usr`. There's no service running in the background either.

## Try it

```term
$ gurt install --pond dnf/hello
==> dnf/hello goes in the Pond: its own Fedora Linux in /var/lib/pond/dnf, with everything it needs from there
==> making a Pond for Fedora apps: /var/lib/pond/dnf
  -> everything goes into the Pond (/var/lib/pond/dnf) and comes from Fedora: your system's own files stay untouched
  -> hello runs from the Pond: it's in your app menu (if it has a window), or run: hello
$ hello
Hello, world!
$ gurt pond
Fedora (dnf/): /var/lib/pond/dnf · 42 packages in it · 80M
   dnf/hello
```

The first app in a Pond brings the basics with it, about 80 MB for Fedora. The next ones share them.

On **NixOS** you don't need `--pond`. Any `dnf/`, `apt/` or `aur/` app goes in a Pond by itself, because that's the only way they run there.

## Which distros

| Pond | for |
|---|---|
| Fedora | `dnf/` and .rpm files |
| Debian | `apt/` and .deb files |
| Arch | `pacman/`, `aur/` and .pkg.tar.zst files |
| openSUSE | `zypper/` and openSUSE's .rpm files |
| Void, Alpine, Solus | `xbps/`, `apk/`, `eopkg/` |

AUR apps get built inside the Arch Pond, with Arch's compiler and libraries, so your system doesn't need any build tools.

An app file you downloaded works too, and goes in the Pond of the distro it was made for:

```sh
gurt install --pond ./some-app.rpm
gurt install --pond=opensuse ./some-app.rpm
```

## Looking inside

```sh
gurt pond                    # your Ponds, their size, the apps in them
gurt pond shell fedora       # a shell in there: Fedora's programs, your files
gurt pond run fedora <cmd>   # run one thing
gurt pond remove fedora      # delete the whole Pond
```

`gurt upgrade` updates what's in your Ponds along with everything else. `gurt remove <app>` takes an app out, plus the libraries only that app needed. An app that's in a Pond stays in it when it updates.

## Is it a sandbox?

No, and it doesn't pretend to be one. An app in a Pond can read and change your files, the same as any app you install normally. A Pond keeps the *libraries* apart, not the app away from you. If you want an app locked in, Flathub's apps run in a sandbox.

An app in a Pond doesn't get any extra rights either. It runs as you.

## If a Pond won't start

Ubuntu 24.04 and newer block the kernel feature Ponds use, unless a program has a profile that allows it. gurt offers to add that profile. If you said no and changed your mind: `gurt pond fix`.

## Everything in Ponds

If you'd like gurt to do this for every app and leave your distro's package manager alone completely, that's **standalone**:

```sh
gurt standalone on
```

From then on gurt gets every library, compiler and tool itself, and never asks apt, dnf or pacman for anything. It takes more disk space, since those libraries are a second copy.
